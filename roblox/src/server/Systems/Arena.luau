--!strict
-- Builds the floating sky island at dusk: the ring, pillars, launch pads,
-- spawns, lighting, rocks and clouds. Everything is made in code.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Fighters = require(script.Parent.Parent.Fighters)

local Arena = {}

local GRASS = Color3.fromRGB(104, 150, 86)
local STONE = Color3.fromRGB(122, 112, 124)
local DARK = Color3.fromRGB(78, 68, 86)
local GOLD = Color3.fromRGB(224, 178, 90)
local PAD = Color3.fromRGB(255, 132, 70)

local map: Model

local function block(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = map
	return p
end

-- A Roblox cylinder runs along X; turn it upright.
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90))

local function disc(
	name: string,
	center: Vector3,
	radius: number,
	height: number,
	color: Color3,
	mat: Enum.Material
): Part
	return block({
		Name = name,
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(height, radius * 2, radius * 2),
		CFrame = CFrame.new(center) * UPRIGHT,
		Color = color,
		Material = mat,
	})
end

local function lighting()
	Lighting.ClockTime = 17.6
	Lighting.GeographicLatitude = 20
	Lighting.Brightness = 2.4
	Lighting.Ambient = Color3.fromRGB(70, 56, 90)
	Lighting.OutdoorAmbient = Color3.fromRGB(150, 116, 140)
	Lighting.EnvironmentDiffuseScale = 0.5
	Lighting.EnvironmentSpecularScale = 0.5

	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Density = 0.32
	atmosphere.Offset = 0.2
	atmosphere.Color = Color3.fromRGB(255, 176, 140)
	atmosphere.Decay = Color3.fromRGB(110, 80, 150)
	atmosphere.Glare = 0.6
	atmosphere.Haze = 1.6
	atmosphere.Parent = Lighting

	local grade = Instance.new("ColorCorrectionEffect")
	grade.Saturation = 0.12
	grade.Contrast = 0.06
	grade.TintColor = Color3.fromRGB(255, 240, 230)
	grade.Parent = Lighting

	local bloom = Instance.new("BloomEffect")
	bloom.Intensity = 0.6
	bloom.Size = 30
	bloom.Threshold = 1.6
	bloom.Parent = Lighting
end

local function island()
	local top = Config.ARENA_Y
	local r = Config.ARENA_RADIUS
	disc("Ground", Vector3.new(0, top - 3, 0), r, 6, GRASS, Enum.Material.Grass)
	disc("Rim", Vector3.new(0, top - 3.2, 0), r + 1.2, 5.6, GOLD, Enum.Material.Slate)
	-- Rocky underside, narrowing as it goes down
	for i = 1, 5 do
		local layerR = r * (1 - i * 0.17)
		disc(
			"Rock" .. i,
			Vector3.new(0, top - 6 - i * 5, 0),
			layerR,
			5.2,
			if i % 2 == 0 then STONE else DARK,
			Enum.Material.Rock
		)
	end
	-- Inner circle marking
	disc(
		"Circle",
		Vector3.new(0, top + 0.02, 0),
		12,
		0.1,
		Color3.fromRGB(240, 214, 160),
		Enum.Material.Sand
	).CanCollide =
		false
end

local function pillars()
	for i = 0, 3 do
		local a = math.rad(45 + i * 90)
		local x = math.cos(a) * Config.PILLAR_RING
		local z = math.sin(a) * Config.PILLAR_RING
		local h = Config.PILLAR_HEIGHT
		disc(
			"Pillar",
			Vector3.new(x, Config.ARENA_Y + h / 2, z),
			Config.PILLAR_RADIUS,
			h,
			STONE,
			Enum.Material.Cobblestone
		)
		disc(
			"PillarCap",
			Vector3.new(x, Config.ARENA_Y + h + 0.5, z),
			Config.PILLAR_RADIUS + 0.6,
			1,
			GOLD,
			Enum.Material.Metal
		)
	end
end

local padCooldown: { [Model]: number } = {}

local function pads()
	for i = 0, 2 do
		local a = math.rad(i * 120)
		local pos = Vector3.new(
			math.cos(a) * Config.PAD_RING,
			Config.ARENA_Y + 0.25,
			math.sin(a) * Config.PAD_RING
		)
		local pad = disc("LaunchPad", pos, Config.PAD_RADIUS, 0.5, PAD, Enum.Material.Neon)
		local light = Instance.new("PointLight")
		light.Color = PAD
		light.Range = 14
		light.Brightness = 2
		light.Parent = pad

		pad.Touched:Connect(function(hit: BasePart)
			local model = hit:FindFirstAncestorOfClass("Model")
			local f = Fighters.get(model)
			if not f or not Fighters.alive(f) then
				return
			end
			local now = os.clock()
			if (padCooldown[f.model] or 0) > now then
				return
			end
			padCooldown[f.model] = now + 1
			local v = f.root.AssemblyLinearVelocity
			Fighters.push(f, Vector3.new(v.X * 0.5, Config.PAD_LAUNCH, v.Z * 0.5))
		end)
	end
end

local function spawns()
	for i = 0, 5 do
		local a = math.rad(30 + i * 60)
		local s = Instance.new("SpawnLocation")
		s.Name = "Spawn"
		s.Anchored = true
		s.Duration = 0
		s.Size = Vector3.new(5, 0.4, 5)
		s.Transparency = 1
		s.CanCollide = false
		s.CFrame = CFrame.lookAt(
			Vector3.new(math.cos(a) * 44, Config.ARENA_Y + 0.2, math.sin(a) * 44),
			Vector3.new(0, Config.ARENA_Y + 0.2, 0)
		)
		s.Parent = map
		local decal = s:FindFirstChildOfClass("Decal")
		if decal then
			decal:Destroy()
		end
	end
end

local function scenery()
	local rng = Random.new(7)
	-- Small floating rocks
	for _ = 1, 14 do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = rng:NextNumber(90, 170)
		local s = rng:NextNumber(4, 12)
		block({
			Name = "FloatingRock",
			Size = Vector3.new(s, s * 0.7, s),
			CFrame = CFrame.new(
				math.cos(a) * d,
				Config.ARENA_Y + rng:NextNumber(-40, 30),
				math.sin(a) * d
			) * CFrame.Angles(rng:NextNumber(0, 1), rng:NextNumber(0, 6), rng:NextNumber(0, 1)),
			Color = DARK,
			Material = Enum.Material.Rock,
			CanCollide = false,
			CanQuery = false,
		})
	end
	-- Clouds below the island
	for _ = 1, 22 do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = rng:NextNumber(30, 220)
		local s = rng:NextNumber(18, 40)
		block({
			Name = "Cloud",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(s, s, s),
			Position = Vector3.new(
				math.cos(a) * d,
				Config.ARENA_Y - rng:NextNumber(30, 60),
				math.sin(a) * d
			),
			Color = Color3.fromRGB(255, 226, 222),
			Material = Enum.Material.SmoothPlastic,
			Transparency = 0.35,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
		})
	end
end

function Arena.init()
	Workspace.Gravity = Config.GRAVITY
	Workspace.FallenPartsDestroyHeight = Config.KILL_Y - 30

	local old = Workspace:FindFirstChild("SkyfallArena")
	if old then
		old:Destroy()
	end
	map = Instance.new("Model")
	map.Name = "SkyfallArena"

	lighting()
	island()
	pillars()
	pads()
	spawns()
	scenery()

	map.Parent = Workspace
end

-- Forget launch-pad cooldowns for characters that are gone.
function Arena.start()
	while true do
		task.wait(10)
		for model in padCooldown do
			if model.Parent == nil then
				padCooldown[model] = nil
			end
		end
	end
end

return Arena
