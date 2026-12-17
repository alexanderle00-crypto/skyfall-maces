--!strict
-- Visual effects, made on each screen: damage numbers, slam shockwaves,
-- a kill feed and the four finishers (Shatter, Lightning, Firework, Ghost).

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Remotes = require(ReplicatedStorage.Shared.Remotes)

local player = Players.LocalPlayer

local FxController = {}

local COLORS: { [string]: Color3 } = {
	hit = Color3.fromRGB(255, 244, 230),
	crit = Color3.fromRGB(255, 210, 80),
	slam = Color3.fromRGB(255, 150, 70),
	mega = Color3.fromRGB(255, 80, 60),
	breach = Color3.fromRGB(176, 108, 255),
	wind = Color3.fromRGB(42, 216, 255),
	block = Color3.fromRGB(120, 170, 255),
	["break"] = Color3.fromRGB(176, 108, 255),
	dodge = Color3.fromRGB(160, 255, 180),
	info = Color3.fromRGB(255, 220, 170),
}

local fxFolder: Folder
local feed: Frame

local function fxPart(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = fxFolder
	return p
end

local function tween(obj: Instance, time: number, goal: { [string]: any }, style: Enum.EasingStyle?)
	local t = TweenService:Create(
		obj,
		TweenInfo.new(time, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		goal
	)
	t:Play()
	return t
end

local function shake(strength: number, time: number)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < time do
			local k = strength * (1 - (os.clock() - t0) / time)
			humanoid.CameraOffset = Vector3.new(math.random() - 0.5, math.random() - 0.5, 0) * k
			task.wait()
		end
		humanoid.CameraOffset = Vector3.zero
	end)
end

---------------------------------------------------------------------------
-- Hits and slams
---------------------------------------------------------------------------

local function popup(pos: Vector3, text: string, kind: string)
	local anchor = fxPart({ Size = Vector3.one * 0.2, Transparency = 1, Position = pos })
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.new(0, 200, 0, 50)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.Parent = anchor
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.new(1, 0, 1, 0)
	l.Font = Enum.Font.GothamBlack
	l.Text = text
	l.TextScaled = true
	l.TextColor3 = COLORS[kind] or COLORS.hit
	l.TextStrokeTransparency = 0.3
	l.Parent = bb
	local big = kind == "crit" or kind == "mega"
	bb.Size = if big then UDim2.new(0, 260, 0, 64) else bb.Size
	tween(anchor, 0.9, { Position = pos + Vector3.new(0, 4, 0) })
	tween(l, 0.9, { TextTransparency = 1, TextStrokeTransparency = 1 }, Enum.EasingStyle.Quint)
	Debris:AddItem(anchor, 1)
end

local function shockwave(pos: Vector3, radius: number, kind: string)
	local color = if kind == "updraft"
		then COLORS.wind
		elseif kind == "hit" then COLORS.slam
		else COLORS.info
	local ring = fxPart({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.4, 2, 2),
		CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)),
		Color = color,
		Transparency = 0.2,
	})
	tween(ring, 0.45, { Size = Vector3.new(0.4, radius * 2, radius * 2), Transparency = 1 })
	Debris:AddItem(ring, 0.5)
	if kind ~= "updraft" then
		for _ = 1, 10 do
			local a = math.random() * math.pi * 2
			local dir = Vector3.new(math.cos(a), 0.6 + math.random(), math.sin(a))
			local chunk = fxPart({
				Size = Vector3.one * (0.5 + math.random()),
				Position = pos,
				Color = Color3.fromRGB(110, 96, 90),
				Material = Enum.Material.Rock,
			})
			tween(
				chunk,
				0.6,
				{ Position = pos + dir * radius * 0.5, Transparency = 1, Size = Vector3.one * 0.2 }
			)
			Debris:AddItem(chunk, 0.7)
		end
		local me = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if me and me:IsA("BasePart") and (me.Position - pos).Magnitude < radius * 2.5 then
			shake(if kind == "hit" then 1.2 else 0.6, 0.35)
		end
	end
end

---------------------------------------------------------------------------
-- Finishers
---------------------------------------------------------------------------

local function bodyParts(model: Model): { BasePart }
	local list = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" and d.Transparency < 1 then
			table.insert(list, d)
		end
	end
	return list
end

local function hide(model: Model)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = 1
		elseif d:IsA("Decal") then
			d.Transparency = 1
		end
	end
end

local function center(model: Model): Vector3
	local root = model:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root.Position
	end
	return model:GetPivot().Position
end

local function shatter(model: Model)
	local parts = bodyParts(model)
	local c = center(model)
	hide(model)
	for _, p in parts do
		for _ = 1, 3 do
			local s = math.max(0.3, math.min(p.Size.X, p.Size.Y, p.Size.Z) * 0.6)
			local shard = fxPart({
				Size = Vector3.one * s,
				CFrame = p.CFrame,
				Color = p.Color,
				Material = Enum.Material.Glass,
				Transparency = 0.1,
			})
			local out = (p.Position - c)
			out = if out.Magnitude < 0.1 then Vector3.new(0, 1, 0) else out.Unit
			local goal = p.Position
				+ out * (4 + math.random() * 6)
				+ Vector3.new(math.random() - 0.5, math.random() * 2, math.random() - 0.5) * 6
			tween(shard, 1.1, {
				Position = goal,
				Orientation = Vector3.new(math.random(0, 360), math.random(0, 360), 0),
				Transparency = 1,
			})
			Debris:AddItem(shard, 1.2)
		end
	end
end

local function lightning(model: Model)
	local c = center(model)
	local top = c + Vector3.new(math.random(-6, 6), 70, math.random(-6, 6))
	local prev = top
	local segments = 9
	for i = 1, segments do
		local t = i / segments
		local nextPoint = top:Lerp(c, t)
		if i < segments then
			nextPoint += Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 8
		end
		local len = (nextPoint - prev).Magnitude
		local bolt = fxPart({
			Size = Vector3.new(0.6, 0.6, len),
			CFrame = CFrame.lookAt((prev + nextPoint) / 2, nextPoint),
			Color = Color3.fromRGB(200, 230, 255),
		})
		tween(bolt, 0.5, { Transparency = 1 })
		Debris:AddItem(bolt, 0.6)
		prev = nextPoint
	end
	local flash = Instance.new("PointLight")
	flash.Brightness = 8
	flash.Range = 40
	flash.Color = Color3.fromRGB(190, 220, 255)
	local holder = fxPart({ Size = Vector3.one * 0.2, Transparency = 1, Position = c })
	flash.Parent = holder
	tween(flash, 0.5, { Brightness = 0 })
	Debris:AddItem(holder, 0.6)
	-- Scorch the body, then crumble it.
	for _, p in bodyParts(model) do
		p.LocalTransparencyModifier = 0
		local char = fxPart({
			Size = p.Size,
			CFrame = p.CFrame,
			Color = Color3.fromRGB(30, 26, 30),
			Material = Enum.Material.Slate,
		})
		tween(char, 1.2, { Transparency = 1, Position = p.Position - Vector3.new(0, 2, 0) })
		Debris:AddItem(char, 1.3)
	end
	hide(model)
	shake(0.8, 0.3)
end

local function firework(model: Model)
	local c = center(model)
	hide(model)
	local rocket = fxPart({
		Size = Vector3.new(0.6, 1.4, 0.6),
		Position = c,
		Color = Color3.fromRGB(255, 220, 120),
	})
	tween(rocket, 0.6, { Position = c + Vector3.new(0, 24, 0) }, Enum.EasingStyle.Sine)
	task.delay(0.6, function()
		rocket:Destroy()
		local burst = c + Vector3.new(0, 24, 0)
		local palette = {
			Color3.fromRGB(255, 90, 90),
			Color3.fromRGB(255, 200, 80),
			Color3.fromRGB(90, 220, 255),
			Color3.fromRGB(180, 110, 255),
			Color3.fromRGB(120, 255, 150),
		}
		for i = 1, 28 do
			local dir = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)
			dir = if dir.Magnitude < 0.05 then Vector3.new(0, 1, 0) else dir.Unit
			local spark = fxPart({
				Shape = Enum.PartType.Ball,
				Size = Vector3.one * 0.8,
				Position = burst,
				Color = palette[i % #palette + 1],
			})
			tween(spark, 1.2, {
				Position = burst + dir * 14 - Vector3.new(0, 4, 0),
				Transparency = 1,
				Size = Vector3.one * 0.2,
			})
			Debris:AddItem(spark, 1.3)
		end
	end)
end

local function ghost(model: Model)
	local parts = bodyParts(model)
	hide(model)
	for _, p in parts do
		local g = fxPart({
			Size = p.Size,
			CFrame = p.CFrame,
			Color = Color3.fromRGB(220, 235, 255),
			Material = Enum.Material.ForceField,
			Transparency = 0.2,
		})
		tween(
			g,
			2,
			{ CFrame = p.CFrame + Vector3.new(0, 14, 0), Transparency = 1 },
			Enum.EasingStyle.Sine
		)
		Debris:AddItem(g, 2.1)
	end
end

local FINISHERS: { [string]: (Model) -> () } = {
	Shatter = shatter,
	Lightning = lightning,
	Firework = firework,
	Ghost = ghost,
}

---------------------------------------------------------------------------
-- Kill feed
---------------------------------------------------------------------------

local function feedLine(text: string)
	local l = Instance.new("TextLabel")
	l.BackgroundColor3 = Color3.fromRGB(20, 16, 40)
	l.BackgroundTransparency = 0.35
	l.Size = UDim2.new(1, 0, 0, 26)
	l.Font = Enum.Font.GothamBold
	l.TextSize = 15
	l.TextColor3 = Color3.fromRGB(255, 244, 230)
	l.Text = text
	l.Parent = feed
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 6)
	c.Parent = l
	task.delay(5, function()
		tween(l, 0.5, { TextTransparency = 1, BackgroundTransparency = 1 })
		Debris:AddItem(l, 0.6)
	end)
end

function FxController.init()
	fxFolder = Instance.new("Folder")
	fxFolder.Name = "SkyfallFx"
	fxFolder.Parent = Workspace

	local gui = Instance.new("ScreenGui")
	gui.Name = "SkyfallFeed"
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")
	feed = Instance.new("Frame")
	feed.AnchorPoint = Vector2.new(0.5, 0)
	feed.Position = UDim2.new(0.5, 0, 0, 108)
	feed.Size = UDim2.new(0, 360, 0, 0)
	feed.AutomaticSize = Enum.AutomaticSize.Y
	feed.BackgroundTransparency = 1
	feed.Parent = gui
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 4)
	list.Parent = feed
end

function FxController.start()
	Remotes.get("HitFx").OnClientEvent:Connect(function(pos: unknown, text: unknown, kind: unknown)
		if typeof(pos) == "Vector3" and typeof(text) == "string" and typeof(kind) == "string" then
			popup(pos, text, kind)
		end
	end)
	Remotes.get("SlamFx").OnClientEvent
		:Connect(function(pos: unknown, radius: unknown, kind: unknown)
			if
				typeof(pos) == "Vector3"
				and typeof(radius) == "number"
				and typeof(kind) == "string"
			then
				shockwave(pos, radius, kind)
			end
		end)
	Remotes.get("DeathFx").OnClientEvent
		:Connect(function(model: unknown, finisher: unknown, killer: unknown)
			if typeof(model) ~= "Instance" or not (model :: Instance):IsA("Model") then
				return
			end
			local m = model :: Model
			local name = if typeof(finisher) == "string" then finisher else "Shatter"
			local fx = FINISHERS[name] or shatter
			fx(m)
			local victim = m.Name
			if typeof(killer) == "string" and killer ~= "" then
				feedLine(string.format("%s finished %s  ·  %s", killer, victim, name))
			else
				feedLine(victim .. " fell off the island")
			end
		end)
end

return FxController
