--!strict
-- On-screen display: slam banner, cooldowns, gear menu and control hints that
-- match the device you are using. Scales for phones, PCs, TVs and VR.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local VRService = game:GetService("VRService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SlamMath = require(ReplicatedStorage.Shared.Util.SlamMath)
local Actions = require(script.Parent.Parent.Actions)

local player = Players.LocalPlayer

local HudController = {}

local FONT = Enum.Font.GothamBold
local INK = Color3.fromRGB(255, 244, 230)
local PANEL = Color3.fromRGB(24, 20, 44)
local ACCENT = Color3.fromRGB(255, 170, 90)
local WIND = Color3.fromRGB(42, 216, 255)
local BREACH = Color3.fromRGB(176, 108, 255)

local gui: ScreenGui
local banner: TextLabel
local hint: TextLabel
local bars: { [string]: Frame } = {}
local gearPanel: Frame
local gearButton: TextButton

local gear = { wind = true, breach = true }
local finisherIndex = 1

local function corner(parent: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = parent
end

local function label(parent: Instance, text: string, size: number): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = FONT
	l.Text = text
	l.TextSize = size
	l.TextColor3 = INK
	l.TextStrokeTransparency = 0.5
	l.Parent = parent
	return l
end

local function button(parent: Instance, text: string): TextButton
	local b = Instance.new("TextButton")
	b.AutoButtonColor = true
	b.BackgroundColor3 = PANEL
	b.BackgroundTransparency = 0.15
	b.Font = FONT
	b.TextSize = 18
	b.TextColor3 = INK
	b.Text = text
	b.Size = UDim2.new(1, 0, 0, 44)
	b.Parent = parent
	corner(b, 10)
	return b
end

local function cooldownBar(parent: Instance, name: string, order: number, color: Color3)
	local row = Instance.new("Frame")
	row.Name = name
	row.LayoutOrder = order
	row.Size = UDim2.new(1, 0, 0, 22)
	row.BackgroundColor3 = PANEL
	row.BackgroundTransparency = 0.3
	row.Parent = parent
	corner(row, 6)

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.new(1, 0, 1, 0)
	fill.BackgroundColor3 = color
	fill.BorderSizePixel = 0
	fill.Parent = row
	corner(fill, 6)

	local text = label(row, name, 14)
	text.Name = "Text"
	text.Size = UDim2.new(1, -10, 1, 0)
	text.Position = UDim2.new(0, 8, 0, 0)
	text.TextXAlignment = Enum.TextXAlignment.Left
	text.ZIndex = 2
	bars[name] = row
end

local function setBar(name: string, ready: number, text: string)
	local row = bars[name]
	if not row then
		return
	end
	local fill = row:FindFirstChild("Fill") :: Frame
	local t = row:FindFirstChild("Text") :: TextLabel
	fill.Size = UDim2.new(math.clamp(ready, 0, 1), 0, 1, 0)
	fill.BackgroundTransparency = if ready >= 1 then 0.1 else 0.55
	t.Text = text
end

local function device(): string
	if VRService.VREnabled then
		return "vr"
	end
	local last = UserInputService:GetLastInputType()
	if last == Enum.UserInputType.Touch then
		return "touch"
	end
	if string.find(last.Name, "Gamepad") then
		return "gamepad"
	end
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		return "touch"
	end
	return "keyboard"
end

local HINTS = {
	keyboard = "Click: swing  ·  F: shield  ·  Q: dash  ·  E: updraft  ·  G: gear\nGet high, then click to slam. Bigger drop, bigger hit.",
	touch = "Tap or Swing: attack  ·  hold Block  ·  Dash  ·  Up\nGet high, then tap to slam.",
	gamepad = "RT or RB: swing  ·  LT: shield  ·  B: dash  ·  Y: updraft  ·  Back: gear\nGet high, then swing to slam.",
	vr = "Trigger or a fast downward swing of your right hand: attack\nLeft trigger: shield  ·  B: dash  ·  Y: updraft. Get high, then swing to slam.",
}

local function sendGear()
	Remotes.get("SetGear"):FireServer(gear.wind, gear.breach, Config.FINISHERS[finisherIndex])
end

local function buildGearPanel()
	gearButton = Instance.new("TextButton")
	gearButton.Name = "GearButton"
	gearButton.AnchorPoint = Vector2.new(1, 0)
	gearButton.Position = UDim2.new(1, -12, 0, 12)
	gearButton.Size = UDim2.new(0, 96, 0, 40)
	gearButton.BackgroundColor3 = PANEL
	gearButton.BackgroundTransparency = 0.15
	gearButton.Font = FONT
	gearButton.TextSize = 18
	gearButton.TextColor3 = ACCENT
	gearButton.Text = "Gear"
	gearButton.Parent = gui
	corner(gearButton, 10)

	gearPanel = Instance.new("Frame")
	gearPanel.Name = "GearPanel"
	gearPanel.AnchorPoint = Vector2.new(1, 0)
	gearPanel.Position = UDim2.new(1, -12, 0, 60)
	gearPanel.Size = UDim2.new(0, 260, 0, 0)
	gearPanel.AutomaticSize = Enum.AutomaticSize.Y
	gearPanel.BackgroundColor3 = Color3.fromRGB(14, 12, 30)
	gearPanel.BackgroundTransparency = 0.1
	gearPanel.Visible = false
	gearPanel.Parent = gui
	corner(gearPanel, 12)
	local pad = Instance.new("UIPadding")
	for _, side in { "PaddingTop", "PaddingBottom", "PaddingLeft", "PaddingRight" } do
		(pad :: any)[side] = UDim.new(0, 10)
	end
	pad.Parent = gearPanel
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 8)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = gearPanel

	local title = label(gearPanel, "Your mace", 20)
	title.Size = UDim2.new(1, 0, 0, 26)
	title.TextColor3 = ACCENT

	local wind = button(gearPanel, "")
	wind.LayoutOrder = 1
	local breach = button(gearPanel, "")
	breach.LayoutOrder = 2
	local finisher = button(gearPanel, "")
	finisher.LayoutOrder = 3
	local note = label(
		gearPanel,
		"Wind burst: a slam that hits throws you back up.\nBreach: hits go through shields and break them.",
		13
	)
	note.LayoutOrder = 4
	note.Size = UDim2.new(1, 0, 0, 52)
	note.TextWrapped = true
	note.TextXAlignment = Enum.TextXAlignment.Left

	local function refresh()
		wind.Text = "Wind burst: " .. (if gear.wind then "on" else "off")
		wind.TextColor3 = if gear.wind then WIND else INK
		breach.Text = "Breach: " .. (if gear.breach then "on" else "off")
		breach.TextColor3 = if gear.breach then BREACH else INK
		finisher.Text = "Finisher: " .. Config.FINISHERS[finisherIndex]
	end
	refresh()

	wind.Activated:Connect(function()
		gear.wind = not gear.wind
		refresh()
		sendGear()
	end)
	breach.Activated:Connect(function()
		gear.breach = not gear.breach
		refresh()
		sendGear()
	end)
	finisher.Activated:Connect(function()
		finisherIndex = finisherIndex % #Config.FINISHERS + 1
		refresh()
		sendGear()
	end)
	gearButton.Activated:Connect(function()
		gearPanel.Visible = not gearPanel.Visible
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.G or input.KeyCode == Enum.KeyCode.ButtonSelect then
			gearPanel.Visible = not gearPanel.Visible
		end
	end)
end

function HudController.init()
	gui = Instance.new("ScreenGui")
	gui.Name = "SkyfallHud"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")

	local scale = Instance.new("UIScale")
	scale.Parent = gui
	local function rescale()
		local cam = Workspace.CurrentCamera
		if not cam then
			return
		end
		local short = math.min(cam.ViewportSize.X, cam.ViewportSize.Y)
		scale.Scale = math.clamp(short / 720, 0.7, 1.4)
	end
	rescale()
	local cam = Workspace.CurrentCamera
	if cam then
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	end

	banner = label(gui, "", 30)
	banner.Name = "SlamBanner"
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Position = UDim2.new(0.5, 0, 0, 60)
	banner.Size = UDim2.new(0, 500, 0, 40)
	banner.TextColor3 = ACCENT
	banner.TextStrokeTransparency = 0.2

	local panel = Instance.new("Frame")
	panel.Name = "Cooldowns"
	panel.AnchorPoint = Vector2.new(0, 1)
	panel.Position = UDim2.new(0, 12, 1, -12)
	panel.Size = UDim2.new(0, 170, 0, 0)
	panel.AutomaticSize = Enum.AutomaticSize.Y
	panel.BackgroundTransparency = 1
	panel.Parent = gui
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 5)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.VerticalAlignment = Enum.VerticalAlignment.Bottom
	list.Parent = panel
	cooldownBar(panel, "Swing", 1, ACCENT)
	cooldownBar(panel, "Dash", 2, Color3.fromRGB(120, 220, 140))
	cooldownBar(panel, "Updraft", 3, WIND)
	cooldownBar(panel, "Shield", 4, Color3.fromRGB(100, 150, 255))

	hint = label(gui, "", 15)
	hint.Name = "Hint"
	hint.AnchorPoint = Vector2.new(0.5, 1)
	hint.Position = UDim2.new(0.5, 0, 1, -14)
	hint.Size = UDim2.new(0, 640, 0, 44)
	hint.TextWrapped = true
	hint.TextTransparency = 0.1

	buildGearPanel()
end

function HudController.start()
	-- Keep the server in step with the menu after every respawn.
	player.CharacterAdded:Connect(function()
		task.wait(1)
		sendGear()
	end)

	local function updateHint()
		local d = device()
		hint.Text = HINTS[d]
		-- Phones get the gear button smaller and the hint shorter.
		hint.Visible = d ~= "touch"
			or (Workspace.CurrentCamera and Workspace.CurrentCamera.ViewportSize.X > 900)
				== true
	end
	updateHint()
	UserInputService.LastInputTypeChanged:Connect(updateHint)

	RunService.RenderStepped:Connect(function()
		local b = Actions.body()
		if not b then
			banner.Text = ""
			return
		end
		if Actions.canSlam() then
			local fall = Actions.fall()
			local dmg = SlamMath.damage(fall, 0, SlamMath.radius(fall))
			banner.Text =
				string.format("SLAM READY  ·  %d studs  ·  up to %d", math.floor(fall), dmg)
		else
			banner.Text = ""
		end

		local left, ready = Actions.cooldown(Actions.lastSwing, Config.SWING_COOLDOWN)
		setBar("Swing", ready, if left > 0 then "Swing" else "Swing ready")
		left, ready = Actions.cooldown(Actions.lastDash, Config.DASH_COOLDOWN)
		setBar("Dash", ready, if left > 0 then string.format("Dash %.1fs", left) else "Dash ready")
		left, ready = Actions.cooldown(Actions.lastUpdraft, Config.UPDRAFT_COOLDOWN)
		setBar(
			"Updraft",
			ready,
			if left > 0 then string.format("Updraft %.1fs", left) else "Updraft ready"
		)
		if Actions.shieldBroken() then
			setBar("Shield", 0, "Shield broken")
		else
			setBar("Shield", 1, if Actions.blocking then "Blocking" else "Shield ready")
		end
	end)
end

return HudController
