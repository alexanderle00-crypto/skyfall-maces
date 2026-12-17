--!strict
-- Server-authoritative combat. Clients only ask ("I swing", "I slam"); the
-- server checks cooldowns, range and height itself, then deals damage.
-- Bots call the same functions directly.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SlamMath = require(ReplicatedStorage.Shared.Util.SlamMath)
local Equipment = require(script.Parent.Parent.Equipment)
local Fighters = require(script.Parent.Parent.Fighters)

type Fighter = Fighters.Fighter

local Combat = {}

local SLASH_ANIM = "rbxassetid://522635514"
-- Server and client clocks differ a little; accept actions slightly early.
local LATENCY_SLACK = 0.85

local hitFx: RemoteEvent
local slamFx: RemoteEvent
local deathFx: RemoteEvent

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true

local function refreshRayFilter()
	local list = {}
	for _, f in Fighters.all() do
		table.insert(list, f.model)
	end
	rayParams.FilterDescendantsInstances = list
end

-- Studs between a fighter's feet and the ground below (math.huge over the void).
function Combat.heightAboveGround(f: Fighter): number
	local origin = f.root.Position
	local result = Workspace:Raycast(origin, Vector3.new(0, -200, 0), rayParams)
	if not result then
		return math.huge
	end
	local legs = f.humanoid.HipHeight + f.root.Size.Y / 2
	return math.max(0, (origin.Y - result.Position.Y) - legs)
end

local function flat(v: Vector3): Vector3
	local u = Vector3.new(v.X, 0, v.Z)
	if u.Magnitude < 1e-3 then
		return Vector3.zero
	end
	return u.Unit
end

local function shieldBroken(f: Fighter): boolean
	return os.clock() < f.shieldBrokenUntil
end

-- Is `f` blocking toward a point? Shields only cover the front.
local function facesShield(f: Fighter, from: Vector3): boolean
	if not f.blocking or shieldBroken(f) then
		return false
	end
	local toward = flat(from - f.root.Position)
	local look = flat(f.root.CFrame.LookVector)
	if toward == Vector3.zero or look == Vector3.zero then
		return true
	end
	return look:Dot(toward) >= math.cos(Config.BLOCK_ARC)
end

local function popup(pos: Vector3, text: string, kind: string)
	hitFx:FireAllClients(pos, text, kind)
end

local function breakShield(f: Fighter, seconds: number)
	f.shieldBrokenUntil = os.clock() + seconds
	f.blocking = false
	f.humanoid.WalkSpeed = Config.WALK_SPEED
	Equipment.paintShield(f.model, false, true)
	popup(f.root.Position + Vector3.new(0, 3, 0), "Shield broken", "break")
	task.delay(seconds, function()
		if f.model.Parent and not shieldBroken(f) then
			Equipment.paintShield(f.model, f.blocking, false)
		end
	end)
end

local function hurt(target: Fighter, amount: number, from: Fighter, kind: string, knock: Vector3)
	if not Fighters.alive(target) then
		return
	end
	target.lastHitBy = from
	target.lastHitAt = os.clock()
	if amount > 0 then
		target.humanoid:TakeDamage(amount)
		popup(target.root.Position + Vector3.new(0, 3, 0), tostring(math.floor(amount + 0.5)), kind)
	end
	if knock.Magnitude > 0 and Fighters.alive(target) then
		Fighters.push(target, knock)
	end
end

local function playSlash(f: Fighter)
	local tool = f.model:FindFirstChildOfClass("Tool")
	if f.player and tool then
		-- The default Animate script plays its slash when it sees this value.
		local tag = Instance.new("StringValue")
		tag.Name = "toolanim"
		tag.Value = "Slash"
		tag.Parent = tool
		task.delay(1, function()
			tag:Destroy()
		end)
		return
	end
	local animator = f.humanoid:FindFirstChildOfClass("Animator")
	if animator then
		local anim = Instance.new("Animation")
		anim.AnimationId = SLASH_ANIM
		local ok, track = pcall(function()
			return animator:LoadAnimation(anim)
		end)
		if ok and track then
			track:Play(0.05)
		end
	end
end

---------------------------------------------------------------------------
-- Actions (called by remotes for people, directly for bots)
---------------------------------------------------------------------------

function Combat.swing(f: Fighter): boolean
	local now = os.clock()
	if not Fighters.alive(f) or now - f.lastSwing < Config.SWING_COOLDOWN * LATENCY_SLACK then
		return false
	end
	if f.blocking then
		return false
	end
	f.lastSwing = now
	playSlash(f)

	task.delay(Config.SWING_WINDUP, function()
		if not Fighters.alive(f) then
			return
		end
		local pos = f.root.Position
		local look = flat(f.root.CFrame.LookVector)
		local best: Fighter? = nil
		local bestDist = math.huge
		for _, o in Fighters.all() do
			if o ~= f and Fighters.alive(o) then
				local offset = o.root.Position - pos
				local dist = offset.Magnitude
				local dir = flat(offset)
				local inArc = dir == Vector3.zero or look:Dot(dir) >= math.cos(Config.SWING_ARC)
				if dist <= Config.SWING_RANGE and inArc and dist < bestDist then
					best, bestDist = o, dist
				end
			end
		end
		local target = best
		if not target then
			return
		end

		local away = flat(target.root.Position - pos)
		if away == Vector3.zero then
			away = look
		end
		if os.clock() < target.iframesUntil then
			popup(target.root.Position + Vector3.new(0, 3, 0), "Dodged", "dodge")
			return
		end

		if facesShield(target, pos) then
			if f.gear.breach then
				breakShield(target, Config.SHIELD_BREAK_BREACH)
				hurt(
					target,
					Config.BREACH_THROUGH_DAMAGE,
					f,
					"breach",
					away * 30 + Vector3.new(0, 12, 0)
				)
			else
				popup(target.root.Position + Vector3.new(0, 3, 0), "Blocked", "block")
				Fighters.push(f, -away * 22)
			end
			return
		end

		-- Hitting while falling is a critical hit.
		local falling = f.root.AssemblyLinearVelocity.Y < -4 and Combat.heightAboveGround(f) > 1.5
		local damage = if falling then Config.SWING_CRIT else Config.SWING_DAMAGE
		hurt(
			target,
			damage,
			f,
			if falling then "crit" else "hit",
			away * Config.SWING_KNOCKBACK + Vector3.new(0, Config.SWING_LIFT, 0)
		)
	end)
	return true
end

function Combat.slam(f: Fighter): boolean
	if not Fighters.alive(f) or f.slamming then
		return false
	end
	if Combat.heightAboveGround(f) < Config.SLAM_MIN_HEIGHT then
		return false
	end
	f.slamming = true
	f.slamStart = os.clock()
	f.airborne = true
	playSlash(f)
	if f.isBot then
		f.root.AssemblyLinearVelocity = Vector3.new(0, -Config.SLAM_DIVE_SPEED, 0)
	end
	-- People dive on their own screen at once (the client predicts it).
	return true
end

function Combat.setBlock(f: Fighter, on: boolean)
	if not Fighters.alive(f) then
		return
	end
	on = on and not shieldBroken(f)
	if f.blocking == on then
		return
	end
	f.blocking = on
	f.humanoid.WalkSpeed = if on then Config.BLOCK_WALK_SPEED else Config.WALK_SPEED
	Equipment.paintShield(f.model, on, shieldBroken(f))
end

function Combat.dash(f: Fighter, dir: Vector3?): boolean
	local now = os.clock()
	if not Fighters.alive(f) or now - f.lastDash < Config.DASH_COOLDOWN * LATENCY_SLACK then
		return false
	end
	f.lastDash = now
	f.iframesUntil = now + Config.DASH_IFRAMES
	if f.isBot then
		local d = flat(dir or f.root.CFrame.LookVector)
		f.root.AssemblyLinearVelocity = d * Config.DASH_SPEED + Vector3.new(0, 18, 0)
	end
	return true
end

function Combat.updraft(f: Fighter): boolean
	local now = os.clock()
	if not Fighters.alive(f) or now - f.lastUpdraft < Config.UPDRAFT_COOLDOWN * LATENCY_SLACK then
		return false
	end
	f.lastUpdraft = now
	f.airborne = true
	if f.isBot then
		local v = f.root.AssemblyLinearVelocity
		f.root.AssemblyLinearVelocity = Vector3.new(v.X, Config.UPDRAFT_SPEED, v.Z)
	end
	slamFx:FireAllClients(f.root.Position - Vector3.new(0, 3, 0), 5, "updraft")
	return true
end

---------------------------------------------------------------------------
-- Landing a slam
---------------------------------------------------------------------------

local function slamImpact(f: Fighter, fall: number)
	f.slamming = false
	local pos = f.root.Position
	local radius = SlamMath.radius(fall)
	local landed = false
	for _, o in Fighters.all() do
		if o ~= f and Fighters.alive(o) then
			local offset = o.root.Position - pos
			local dist = Vector3.new(offset.X, 0, offset.Z).Magnitude
			if dist <= radius and math.abs(offset.Y) < 10 then
				if os.clock() < o.iframesUntil then
					popup(o.root.Position + Vector3.new(0, 3, 0), "Dodged", "dodge")
				else
					local damage = SlamMath.damage(fall, dist, radius)
					local away = flat(offset)
					if away == Vector3.zero then
						away = flat(f.root.CFrame.LookVector)
					end
					if facesShield(o, pos) then
						if f.gear.breach then
							breakShield(o, Config.SHIELD_BREAK_BREACH)
						else
							damage = math.floor(damage / 2)
							breakShield(o, Config.SHIELD_BREAK)
						end
					end
					local kb = SlamMath.knockback(fall) * (1 - 0.4 * dist / radius)
					hurt(
						o,
						damage,
						f,
						if fall >= 25 then "mega" else "slam",
						away * kb + Vector3.new(0, 30, 0)
					)
					landed = true
				end
			end
		end
	end
	slamFx:FireAllClients(pos - Vector3.new(0, 2.5, 0), radius, if landed then "hit" else "miss")
	popup(pos + Vector3.new(0, 5, 0), string.format("%d stud slam", math.floor(fall)), "info")

	-- Wind burst: a slam that hits throws you straight back up for another.
	if landed and f.gear.wind and Fighters.alive(f) then
		local v = f.root.AssemblyLinearVelocity
		task.defer(function()
			if Fighters.alive(f) then
				Fighters.push(f, Vector3.new(v.X * 0.3, Config.WIND_BURST_UP, v.Z * 0.3))
				popup(f.root.Position + Vector3.new(0, 4, 0), "Wind burst", "wind")
			end
		end)
	end
end

local function step()
	refreshRayFilter()
	local now = os.clock()
	for _, f in Fighters.all() do
		if Fighters.alive(f) then
			local y = f.root.Position.Y
			if y < Config.KILL_Y then
				f.humanoid.Health = 0
				continue
			end
			local height = Combat.heightAboveGround(f)
			local grounded = height < 1.2
			if not grounded then
				if not f.airborne then
					f.airborne = true
					f.peakY = y
				end
				f.peakY = math.max(f.peakY, y)
			end

			if f.slamming then
				-- Landing on someone mid-air counts as landing.
				local hitBody = false
				for _, o in Fighters.all() do
					if o ~= f and Fighters.alive(o) then
						local d = o.root.Position - f.root.Position
						if d.Y < 0 and d.Y > -6 and Vector3.new(d.X, 0, d.Z).Magnitude < 3.5 then
							hitBody = true
							break
						end
					end
				end
				if grounded or hitBody then
					slamImpact(f, math.max(0, f.peakY - y))
				elseif now - f.slamStart > Config.SLAM_TIMEOUT then
					f.slamming = false
				end
			end

			if grounded and f.airborne then
				f.airborne = false
				f.peakY = y
			end
		end
	end
end

---------------------------------------------------------------------------
-- Deaths
---------------------------------------------------------------------------

local function bump(player: Player?, stat: string)
	if not player then
		return
	end
	local stats = player:FindFirstChild("leaderstats")
	local value = stats and stats:FindFirstChild(stat)
	if value and value:IsA("IntValue") then
		value.Value += 1
	end
end

function Combat.watch(f: Fighter)
	f.humanoid.Died:Connect(function()
		if f.dead then
			return
		end
		f.dead = true
		f.slamming = false
		local killer = f.lastHitBy
		if killer and os.clock() - f.lastHitAt > Config.KILL_CREDIT_TIME then
			killer = nil
		end
		if killer and killer ~= f then
			bump(killer.player, "Kills")
		end
		bump(f.player, "Deaths")
		local finisher = if killer then killer.finisher else f.finisher
		deathFx:FireAllClients(f.model, finisher, if killer then killer.model.Name else "")
	end)
	f.model.AncestryChanged:Connect(function(_, parent)
		if parent == nil then
			Fighters.remove(f.model)
		end
	end)
end

---------------------------------------------------------------------------
-- Remotes
---------------------------------------------------------------------------

-- Each player may call each remote a limited number of times per second.
local buckets: { [Player]: { [string]: { tokens: number, at: number } } } = {}

local function allow(player: Player, name: string, perSecond: number): boolean
	local mine = buckets[player]
	if not mine then
		mine = {}
		buckets[player] = mine
	end
	local now = os.clock()
	local b = mine[name]
	if not b then
		b = { tokens = perSecond, at = now }
		mine[name] = b
	end
	b.tokens = math.min(perSecond, b.tokens + (now - b.at) * perSecond)
	b.at = now
	if b.tokens < 1 then
		return false
	end
	b.tokens -= 1
	return true
end

local function on(name: string, perSecond: number, handler: (Player, Fighter, ...any) -> ())
	Remotes.get(name).OnServerEvent:Connect(function(player: Player, ...: any)
		if not allow(player, name, perSecond) then
			return
		end
		local f = Fighters.fromPlayer(player)
		if not f or not Fighters.alive(f) then
			return
		end
		handler(player, f, ...)
	end)
end

function Combat.init()
	hitFx = Remotes.get("HitFx")
	slamFx = Remotes.get("SlamFx")
	deathFx = Remotes.get("DeathFx")
end

function Combat.start()
	on("Swing", 6, function(_, f)
		Combat.swing(f)
	end)
	on("Slam", 4, function(_, f)
		Combat.slam(f)
	end)
	on("Block", 10, function(_, f, value: unknown)
		if typeof(value) ~= "boolean" then
			return
		end
		Combat.setBlock(f, value)
	end)
	on("Dash", 4, function(_, f)
		Combat.dash(f, nil)
	end)
	on("Updraft", 4, function(_, f)
		Combat.updraft(f)
	end)
	on("SetGear", 4, function(player, f, wind: unknown, breach: unknown, finisher: unknown)
		if
			typeof(wind) ~= "boolean"
			or typeof(breach) ~= "boolean"
			or typeof(finisher) ~= "string"
		then
			return
		end
		if not table.find(Config.FINISHERS, finisher) then
			return
		end
		local s = Fighters.settingsFor(player)
		s.gear = { wind = wind, breach = breach }
		s.finisher = finisher
		f.gear = { wind = wind, breach = breach }
		f.finisher = finisher
		local tool = f.model:FindFirstChild("Mace") or player.Backpack:FindFirstChild("Mace")
		if tool and tool:IsA("Tool") then
			Equipment.paintMace(tool, f.gear)
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		buckets[player] = nil
	end)
	RunService.Heartbeat:Connect(step)
end

return Combat
