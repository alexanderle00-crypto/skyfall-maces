--!strict
-- Gives every person a scoreboard, a mace and a shield, and registers their
-- character as a fighter each time it spawns.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Config = require(ReplicatedStorage.Shared.Config)
local Equipment = require(script.Parent.Parent.Equipment)
local Fighters = require(script.Parent.Parent.Fighters)
local Combat = require(script.Parent.Combat)

local PlayerSetup = {}

local SHIELD_COLOR = Color3.fromRGB(70, 120, 220)

local function leaderstats(player: Player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	for _, name in { "Kills", "Deaths" } do
		local v = Instance.new("IntValue")
		v.Name = name
		v.Parent = stats
	end
	stats.Parent = player
end

local function onCharacter(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not humanoid or not humanoid:IsA("Humanoid") or not root or not root:IsA("BasePart") then
		return
	end
	humanoid.BreakJointsOnDeath = false
	humanoid.WalkSpeed = Config.WALK_SPEED
	humanoid.UseJumpPower = true
	humanoid.JumpPower = Config.JUMP_POWER

	local f = Fighters.add(character, humanoid, root, player)
	Combat.watch(f)

	local tool = Equipment.mace(f.gear)
	tool.Parent = character -- equipped straight away
	Equipment.shield(character, SHIELD_COLOR)
end

local function onPlayer(player: Player)
	leaderstats(player)
	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)
	if player.Character then
		task.spawn(onCharacter, player, player.Character)
	end
end

function PlayerSetup.init()
	Players.RespawnTime = Config.RESPAWN_TIME
	Players.CharacterAutoLoads = true
	StarterPlayer.CharacterWalkSpeed = Config.WALK_SPEED
	StarterPlayer.CharacterUseJumpPower = true
	StarterPlayer.CharacterJumpPower = Config.JUMP_POWER
end

function PlayerSetup.start()
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
end

return PlayerSetup
