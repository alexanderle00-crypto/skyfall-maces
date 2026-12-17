--!strict
-- Registry of everyone who can fight: player characters and bots.
-- All combat state lives here, on the server.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

export type Fighter = {
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	player: Player?,
	isBot: boolean,
	gear: Types.Gear,
	finisher: string,
	peakY: number,
	airborne: boolean,
	slamming: boolean,
	slamStart: number,
	blocking: boolean,
	shieldBrokenUntil: number,
	iframesUntil: number,
	lastSwing: number,
	lastDash: number,
	lastUpdraft: number,
	lastHitBy: Fighter?,
	lastHitAt: number,
	dead: boolean,
}

export type Settings = {
	gear: Types.Gear,
	finisher: string,
}

local Fighters = {}

local byModel: { [Model]: Fighter } = {}
local settings: { [Player]: Settings } = {}

function Fighters.settingsFor(player: Player): Settings
	local s = settings[player]
	if not s then
		s = { gear = { wind = true, breach = true }, finisher = "Shatter" }
		settings[player] = s
	end
	return s
end

function Fighters.forget(player: Player)
	settings[player] = nil
end

function Fighters.add(model: Model, humanoid: Humanoid, root: BasePart, player: Player?): Fighter
	local s: Settings = if player
		then Fighters.settingsFor(player)
		else { gear = { wind = true, breach = false }, finisher = "Shatter" }
	local f: Fighter = {
		model = model,
		humanoid = humanoid,
		root = root,
		player = player,
		isBot = player == nil,
		gear = { wind = s.gear.wind, breach = s.gear.breach },
		finisher = s.finisher,
		peakY = root.Position.Y,
		airborne = false,
		slamming = false,
		slamStart = 0,
		blocking = false,
		shieldBrokenUntil = 0,
		iframesUntil = 0,
		lastSwing = 0,
		lastDash = 0,
		lastUpdraft = 0,
		lastHitBy = nil,
		lastHitAt = 0,
		dead = false,
	}
	byModel[model] = f
	return f
end

function Fighters.remove(model: Model)
	byModel[model] = nil
end

function Fighters.get(model: Model?): Fighter?
	if not model then
		return nil
	end
	return byModel[model]
end

function Fighters.fromPlayer(player: Player): Fighter?
	return Fighters.get(player.Character)
end

function Fighters.all(): { Fighter }
	local list = {}
	for _, f in byModel do
		table.insert(list, f)
	end
	return list
end

function Fighters.alive(f: Fighter): boolean
	return not f.dead and f.humanoid.Health > 0 and f.model.Parent ~= nil
end

-- Set a fighter's velocity. Player characters are simulated by their own client,
-- so the server asks that client to apply it; bots are simulated here.
function Fighters.push(f: Fighter, velocity: Vector3)
	local player = f.player
	if player then
		Remotes.get("Launch"):FireClient(player, velocity)
	else
		f.root.AssemblyLinearVelocity = velocity
	end
end

Players.PlayerRemoving:Connect(Fighters.forget)

return Fighters
