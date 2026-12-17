--!strict
-- One place that names every RemoteEvent. The server creates them; clients wait for them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local NAMES = table.freeze({
	-- client -> server requests
	"Swing",
	"Slam",
	"Block",
	"Dash",
	"Updraft",
	"SetGear",
	-- server -> client
	"Launch", -- set your own velocity (knockback, slam dive, wind burst)
	"HitFx", -- floating text at a position
	"SlamFx", -- shockwave at a position
	"DeathFx", -- finishing effect on a character
})

local Remotes = {}

local function folder(): Folder
	if RunService:IsServer() then
		local existing = ReplicatedStorage:FindFirstChild("Remotes")
		if existing and existing:IsA("Folder") then
			return existing
		end
		local f = Instance.new("Folder")
		f.Name = "Remotes"
		f.Parent = ReplicatedStorage
		return f
	end
	return ReplicatedStorage:WaitForChild("Remotes") :: Folder
end

function Remotes.get(name: string): RemoteEvent
	assert(table.find(NAMES, name), "Unknown remote " .. name)
	local f = folder()
	local existing = f:FindFirstChild(name)
	if existing and existing:IsA("RemoteEvent") then
		return existing
	end
	if RunService:IsServer() then
		local r = Instance.new("RemoteEvent")
		r.Name = name
		r.Parent = f
		return r
	end
	return f:WaitForChild(name) :: RemoteEvent
end

function Remotes.createAll()
	for _, name in NAMES do
		Remotes.get(name)
	end
end

return Remotes
