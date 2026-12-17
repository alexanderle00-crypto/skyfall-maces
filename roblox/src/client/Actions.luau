--!strict
-- What the local player can do. Every device (mouse, touch, gamepad, VR) calls
-- these. Movement is applied here at once so it feels instant; the server
-- checks the request and decides the damage.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local player = Players.LocalPlayer

local Actions = {}

Actions.lastSwing = 0
Actions.lastDash = 0
Actions.lastUpdraft = 0
Actions.blocking = false
Actions.peakY = 0
Actions.airborne = false

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

export type Body = { model: Model, humanoid: Humanoid, root: BasePart }

function Actions.body(): Body?
	local model = player.Character
	if not model then
		return nil
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
		return nil
	end
	return { model = model, humanoid = humanoid, root = root }
end

local function excludeList(): { Instance }
	local list: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	local bots = Workspace:FindFirstChild("Bots")
	if bots then
		table.insert(list, bots)
	end
	return list
end

-- Studs from your feet to the ground (math.huge over the void).
function Actions.height(): number
	local b = Actions.body()
	if not b then
		return 0
	end
	rayParams.FilterDescendantsInstances = excludeList()
	local origin = b.root.Position
	local hit = Workspace:Raycast(origin, Vector3.new(0, -200, 0), rayParams)
	if not hit then
		return math.huge
	end
	return math.max(0, origin.Y - hit.Position.Y - (b.humanoid.HipHeight + b.root.Size.Y / 2))
end

-- How far you would fall if you slammed now.
function Actions.fall(): number
	local b = Actions.body()
	if not b or not Actions.airborne then
		return 0
	end
	local h = Actions.height()
	if h == math.huge then
		return 0
	end
	return math.max(0, Actions.peakY - b.root.Position.Y) + h
end

function Actions.canSlam(): boolean
	local h = Actions.height()
	return h >= Config.SLAM_MIN_HEIGHT and h ~= math.huge
end

function Actions.shieldBroken(): boolean
	local b = Actions.body()
	local shield = b and b.model:FindFirstChild("Shield")
	return shield ~= nil and shield:IsA("BasePart") and shield.Transparency >= 1
end

function Actions.attack()
	local b = Actions.body()
	if not b or Actions.blocking then
		return
	end
	if Actions.canSlam() then
		local v = b.root.AssemblyLinearVelocity
		b.root.AssemblyLinearVelocity = Vector3.new(v.X * 0.4, -Config.SLAM_DIVE_SPEED, v.Z * 0.4)
		Remotes.get("Slam"):FireServer()
		return
	end
	local now = os.clock()
	if now - Actions.lastSwing < Config.SWING_COOLDOWN then
		return
	end
	Actions.lastSwing = now
	Remotes.get("Swing"):FireServer()
end

function Actions.dash()
	local b = Actions.body()
	local now = os.clock()
	if not b or now - Actions.lastDash < Config.DASH_COOLDOWN then
		return
	end
	Actions.lastDash = now
	local dir = b.humanoid.MoveDirection
	if dir.Magnitude < 0.1 then
		dir = b.root.CFrame.LookVector
	end
	dir = Vector3.new(dir.X, 0, dir.Z)
	if dir.Magnitude < 0.01 then
		return
	end
	b.root.AssemblyLinearVelocity = dir.Unit * Config.DASH_SPEED + Vector3.new(0, 18, 0)
	Remotes.get("Dash"):FireServer()
end

function Actions.updraft()
	local b = Actions.body()
	local now = os.clock()
	if not b or now - Actions.lastUpdraft < Config.UPDRAFT_COOLDOWN then
		return
	end
	Actions.lastUpdraft = now
	local v = b.root.AssemblyLinearVelocity
	b.root.AssemblyLinearVelocity = Vector3.new(v.X, Config.UPDRAFT_SPEED, v.Z)
	Remotes.get("Updraft"):FireServer()
end

function Actions.setBlock(on: boolean)
	if on and Actions.shieldBroken() then
		on = false
	end
	if Actions.blocking == on then
		return
	end
	Actions.blocking = on
	Remotes.get("Block"):FireServer(on)
end

-- Seconds left on a cooldown, and the fraction that is ready (0..1).
function Actions.cooldown(last: number, length: number): (number, number)
	local left = math.max(0, length - (os.clock() - last))
	return left, 1 - left / length
end

-- Track the top of each jump, for the slam banner.
function Actions.track()
	local b = Actions.body()
	if not b then
		Actions.airborne = false
		return
	end
	local y = b.root.Position.Y
	local grounded = Actions.height() < 1.2
	if grounded then
		Actions.airborne = false
		Actions.peakY = y
	else
		if not Actions.airborne then
			Actions.airborne = true
			Actions.peakY = y
		end
		Actions.peakY = math.max(Actions.peakY, y)
	end
end

-- The server sends knockback, launch pads and wind burst this way, because
-- your own client moves your character.
Remotes.get("Launch").OnClientEvent:Connect(function(velocity: unknown)
	if typeof(velocity) ~= "Vector3" then
		return
	end
	local b = Actions.body()
	if b then
		b.root.AssemblyLinearVelocity = velocity
	end
end)

player.CharacterAdded:Connect(function()
	Actions.blocking = false
	Actions.airborne = false
end)

return Actions
