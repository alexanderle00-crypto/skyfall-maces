--!strict
-- Builds the mace and shield in code, so the place needs no uploaded models.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)

local Equipment = {}

local WOOD = Color3.fromRGB(70, 52, 40)
local STEEL = Color3.fromRGB(196, 202, 210)
local GOLD = Color3.fromRGB(224, 178, 90)
local WIND = Color3.fromRGB(42, 216, 255)
local BREACH = Color3.fromRGB(176, 108, 255)

local function part(name: string, size: Vector3, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = true
	return p
end

local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = b
end

function Equipment.mace(gear: Types.Gear): Tool
	local tool = Instance.new("Tool")
	tool.Name = "Mace"
	tool.ToolTip = "Swing, or slam from high up"
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	-- Held near the bottom of the handle, head up, like a classic sword.
	tool.Grip = CFrame.new(0, -1.4, 0)

	local handle = part("Handle", Vector3.new(0.35, 4.2, 0.35), WOOD, Enum.Material.Wood)
	handle.CanTouch = true
	handle.CFrame = CFrame.new()
	handle.Parent = tool

	local head = part("Head", Vector3.new(1.7, 1.7, 1.7), STEEL, Enum.Material.Metal)
	head.Shape = Enum.PartType.Ball
	head.CFrame = CFrame.new(0, 2.4, 0)
	head.Parent = tool
	weld(handle, head)

	local dirs = {
		Vector3.new(1, 0, 0),
		Vector3.new(-1, 0, 0),
		Vector3.new(0, 0, 1),
		Vector3.new(0, 0, -1),
		Vector3.new(0, 1, 0),
	}
	for i, d in dirs do
		local spike = part("Spike" .. i, Vector3.new(0.3, 0.9, 0.3), GOLD, Enum.Material.Metal)
		local at = head.Position + d * 0.95
		local up = if math.abs(d.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis
		spike.CFrame = CFrame.lookAt(at, at + d, up) * CFrame.Angles(math.rad(90), 0, 0)
		spike.Parent = tool
		weld(handle, spike)
	end

	Equipment.paintMace(tool, gear)
	return tool
end

-- Wind burst makes the head glow cyan; Breach makes the spikes purple.
function Equipment.paintMace(tool: Tool, gear: Types.Gear)
	for _, child in tool:GetChildren() do
		if child:IsA("BasePart") then
			if child.Name == "Head" then
				child.Color = if gear.wind then WIND else STEEL
				child.Material = if gear.wind then Enum.Material.Neon else Enum.Material.Metal
			elseif string.sub(child.Name, 1, 5) == "Spike" then
				child.Color = if gear.breach then BREACH else GOLD
				child.Material = if gear.breach then Enum.Material.Neon else Enum.Material.Metal
			end
		end
	end
end

function Equipment.shield(character: Model, color: Color3): BasePart?
	local arm = character:FindFirstChild("LeftLowerArm") or character:FindFirstChild("Left Arm")
	if not arm or not arm:IsA("BasePart") then
		return nil
	end
	local disc = part("Shield", Vector3.new(0.3, 3.2, 3.2), color, Enum.Material.SmoothPlastic)
	disc.Shape = Enum.PartType.Cylinder
	local w = Instance.new("Weld")
	w.Part0 = arm
	w.Part1 = disc
	w.C0 = CFrame.new(-0.45, 0, 0)
	w.Parent = disc
	disc.CFrame = arm.CFrame * w.C0
	disc.Parent = character
	return disc
end

-- Show the shield's state: glowing while blocking, gone while broken.
function Equipment.paintShield(character: Model, blocking: boolean, broken: boolean)
	local disc = character:FindFirstChild("Shield")
	if not disc or not disc:IsA("BasePart") then
		return
	end
	disc.Transparency = if broken then 1 else 0
	disc.Material = if blocking then Enum.Material.Neon else Enum.Material.SmoothPlastic
end

return Equipment
