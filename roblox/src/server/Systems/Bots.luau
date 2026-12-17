--!strict
-- Knight bots fill the arena so a lone player always has someone to fight.
-- They use the same combat functions as people, so they follow the same rules.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Equipment = require(script.Parent.Parent.Equipment)
local Fighters = require(script.Parent.Parent.Fighters)
local Combat = require(script.Parent.Combat)

type Fighter = Fighters.Fighter

local Bots = {}

local THINK = 0.15
local RED = Color3.fromRGB(190, 56, 60)
local DARK_RED = Color3.fromRGB(110, 30, 40)
local RUN_ANIM = "rbxassetid://913376220"
local IDLE_ANIM = "rbxassetid://507766666"

type Bot = {
	f: Fighter,
	blockUntil: number,
	plan: string, -- "chase" | "rise" | "dive"
	strafe: number,
	run: AnimationTrack?,
	idle: AnimationTrack?,
}

local bots: { Bot } = {}
local folder: Folder
local rng = Random.new()
local serial = 0

local function track(animator: Animator, id: string): AnimationTrack?
	local anim = Instance.new("Animation")
	anim.AnimationId = id
	local ok, result = pcall(function()
		return animator:LoadAnimation(anim)
	end)
	if ok then
		return result
	end
	return nil
end

local function spawnPoint(): Vector3
	local a = rng:NextNumber(0, math.pi * 2)
	local d = rng:NextNumber(15, 40)
	return Vector3.new(math.cos(a) * d, Config.ARENA_Y + 5, math.sin(a) * d)
end

local function makeBot(): Bot?
	local desc = Instance.new("HumanoidDescription")
	desc.HeadColor = Color3.fromRGB(234, 200, 170)
	desc.TorsoColor = RED
	desc.LeftArmColor = RED
	desc.RightArmColor = RED
	desc.LeftLegColor = DARK_RED
	desc.RightLegColor = DARK_RED

	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescriptionAsync(desc, Enum.HumanoidRigType.R15)
	end)
	if not ok or not model then
		warn("[SkyfallMaces] could not build a bot:", model)
		return nil
	end
	serial += 1
	model.Name = "Knight Bot " .. serial

	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or not root:IsA("BasePart") then
		model:Destroy()
		return nil
	end
	-- The client-side Animate script cannot run on a server-owned model.
	local animate = model:FindFirstChild("Animate")
	if animate then
		animate:Destroy()
	end
	humanoid.BreakJointsOnDeath = false
	humanoid.WalkSpeed = Config.WALK_SPEED * 0.9
	humanoid.UseJumpPower = true
	humanoid.JumpPower = Config.JUMP_POWER
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer

	model:PivotTo(CFrame.lookAt(spawnPoint(), Vector3.new(0, Config.ARENA_Y + 5, 0)))
	model.Parent = folder
	pcall(function()
		root:SetNetworkOwner(nil)
	end)

	local f = Fighters.add(model, humanoid, root, nil)
	f.gear = { wind = rng:NextNumber() < 0.6, breach = rng:NextNumber() < 0.5 }
	f.finisher = Config.FINISHERS[rng:NextInteger(1, #Config.FINISHERS)]
	Combat.watch(f)

	local tool = Equipment.mace(f.gear)
	tool.Parent = model
	Equipment.shield(model, Color3.fromRGB(150, 40, 50))

	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		local a = Instance.new("Animator")
		a.Parent = humanoid
		animator = a
	end
	local bot: Bot = {
		f = f,
		blockUntil = 0,
		plan = "chase",
		strafe = if rng:NextNumber() < 0.5 then -1 else 1,
		run = nil,
		idle = nil,
	}
	if animator then
		bot.run = track(animator, RUN_ANIM)
		bot.idle = track(animator, IDLE_ANIM)
		if bot.idle then
			bot.idle.Looped = true
			bot.idle:Play()
		end
		if bot.run then
			bot.run.Looped = true
		end
	end
	return bot
end

local function nearestEnemy(f: Fighter): Fighter?
	local best: Fighter? = nil
	local bestScore = math.huge
	for _, o in Fighters.all() do
		if o ~= f and Fighters.alive(o) then
			local score = (o.root.Position - f.root.Position).Magnitude
			if o.isBot then
				score += 25 -- bots prefer people, but will fight each other
			end
			if score < bestScore then
				best, bestScore = o, score
			end
		end
	end
	return best
end

local function face(f: Fighter, at: Vector3)
	local p = f.root.Position
	local look = Vector3.new(at.X, p.Y, at.Z)
	if (look - p).Magnitude > 0.1 then
		f.root.CFrame = CFrame.lookAt(p, look)
	end
end

local function think(bot: Bot)
	local f = bot.f
	if not Fighters.alive(f) then
		return
	end
	local now = os.clock()
	local pos = f.root.Position
	local h = f.humanoid

	-- Animation: run while moving
	local moving = Vector3.new(f.root.AssemblyLinearVelocity.X, 0, f.root.AssemblyLinearVelocity.Z).Magnitude
		> 2
	if bot.run then
		if moving and not bot.run.IsPlaying then
			bot.run:Play(0.2)
		elseif not moving and bot.run.IsPlaying then
			bot.run:Stop(0.2)
		end
	end

	-- Stay on the island
	local flatPos = Vector3.new(pos.X, 0, pos.Z)
	if flatPos.Magnitude > Config.ARENA_RADIUS - 9 then
		Combat.setBlock(f, false)
		h:MoveTo(Vector3.new(0, Config.ARENA_Y, 0))
		return
	end

	local target = nearestEnemy(f)
	if not target then
		Combat.setBlock(f, false)
		h:MoveTo(Vector3.new(0, Config.ARENA_Y, 0))
		return
	end
	local tpos = target.root.Position
	local offset = tpos - pos
	local dist = Vector3.new(offset.X, 0, offset.Z).Magnitude
	local height = Combat.heightAboveGround(f)

	-- Raise the shield when the enemy starts a swing close by
	if
		now - target.lastSwing < THINK
		and dist < Config.SWING_RANGE + 3
		and rng:NextNumber() < 0.45
	then
		bot.blockUntil = now + 0.6
	end
	local wantBlock = now < bot.blockUntil
	Combat.setBlock(f, wantBlock)

	-- Airborne: steer over the target, then slam
	if height > 2 then
		h:MoveTo(Vector3.new(tpos.X, pos.Y, tpos.Z))
		if
			not f.slamming
			and height >= Config.SLAM_MIN_HEIGHT
			and dist < 9
			and f.root.AssemblyLinearVelocity.Y < 15
		then
			Combat.slam(f)
		end
		if dist < Config.SWING_RANGE then
			face(f, tpos)
			Combat.swing(f)
		end
		return
	end

	if wantBlock then
		face(f, tpos)
		return
	end

	-- Sometimes leap into the air for a slam
	if dist < 16 and dist > 5 and rng:NextNumber() < 0.06 then
		if Combat.updraft(f) then
			return
		end
	end

	if dist <= Config.SWING_RANGE - 1 then
		face(f, tpos)
		-- Circle a little so fights do not look static
		local side = Vector3.new(-offset.Z, 0, offset.X).Unit * bot.strafe * 4
		h:MoveTo(pos + side)
		Combat.swing(f)
		if rng:NextNumber() < 0.04 then
			bot.strafe = -bot.strafe
		end
	else
		h:MoveTo(tpos)
		if dist > 20 and rng:NextNumber() < 0.05 then
			Combat.dash(f, offset)
		elseif rng:NextNumber() < 0.03 then
			h.Jump = true
		end
	end
end

local function wanted(): number
	return math.clamp(Config.BOT_FILL - #Players:GetPlayers(), 0, Config.BOT_FILL)
end

local function maintain()
	-- Clear out bots that died or fell
	for i = #bots, 1, -1 do
		local bot = bots[i]
		if bot.f.dead or bot.f.model.Parent == nil then
			table.remove(bots, i)
			local model = bot.f.model
			task.delay(Config.RESPAWN_TIME, function()
				model:Destroy()
			end)
		end
	end
	-- Remove extra bots when people join
	while #bots > wanted() do
		local bot = table.remove(bots) :: Bot
		bot.f.model:Destroy()
	end
end

local respawnAt = 0

function Bots.init()
	folder = Instance.new("Folder")
	folder.Name = "Bots"
	folder.Parent = Workspace
end

function Bots.start()
	while true do
		maintain()
		local now = os.clock()
		if #bots < wanted() and now >= respawnAt then
			local bot = makeBot()
			if bot then
				table.insert(bots, bot)
			end
			respawnAt = now + Config.RESPAWN_TIME
		end
		for _, bot in bots do
			local ok, err = pcall(think, bot)
			if not ok then
				warn("[SkyfallMaces] bot error:", err)
			end
		end
		task.wait(THINK)
	end
end

return Bots
