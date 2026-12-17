--!strict
-- Controls for keyboard and mouse, touch, gamepad and VR controllers.
-- Swinging uses Tool.Activated, which Roblox fires for a mouse click, a tap,
-- the right trigger on a gamepad and the trigger on a VR controller.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")

local Actions = require(script.Parent.Parent.Actions)

local player = Players.LocalPlayer

local InputController = {}

local toolConn: RBXScriptConnection? = nil

local function hookTool(character: Model)
	if toolConn then
		toolConn:Disconnect()
		toolConn = nil
	end
	local tool = character:WaitForChild("Mace", 10)
	if tool and tool:IsA("Tool") then
		toolConn = tool.Activated:Connect(Actions.attack)
	end
end

local function pressed(state: Enum.UserInputState): boolean
	return state == Enum.UserInputState.Begin
end

local function bind(
	name: string,
	title: string,
	position: UDim2,
	handler: (string, Enum.UserInputState, InputObject) -> Enum.ContextActionResult?,
	...: Enum.KeyCode
)
	ContextActionService:BindAction(name, handler, true, ...)
	ContextActionService:SetTitle(name, title)
	ContextActionService:SetPosition(name, position)
end

function InputController.init()
	-- The mace is always in hand; the hotbar would only let people drop it.
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	end)
end

function InputController.start()
	bind("SkySwing", "Swing", UDim2.new(1, -170, 1, -160), function(_, state)
		if pressed(state) then
			Actions.attack()
		end
		return Enum.ContextActionResult.Sink
	end, Enum.KeyCode.ButtonR1)

	bind("SkyBlock", "Block", UDim2.new(1, -250, 1, -110), function(_, state)
		if state == Enum.UserInputState.Begin then
			Actions.setBlock(true)
		elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
			Actions.setBlock(false)
		end
		return Enum.ContextActionResult.Sink
	end, Enum.KeyCode.F, Enum.KeyCode.ButtonL2)

	bind("SkyDash", "Dash", UDim2.new(1, -250, 1, -190), function(_, state)
		if pressed(state) then
			Actions.dash()
		end
		return Enum.ContextActionResult.Sink
	end, Enum.KeyCode.Q, Enum.KeyCode.ButtonB)

	bind("SkyUpdraft", "Up", UDim2.new(1, -100, 1, -230), function(_, state)
		if pressed(state) then
			Actions.updraft()
		end
		return Enum.ContextActionResult.Sink
	end, Enum.KeyCode.E, Enum.KeyCode.ButtonY)

	player.CharacterAdded:Connect(hookTool)
	if player.Character then
		task.spawn(hookTool, player.Character)
	end

	RunService.Heartbeat:Connect(function()
		Actions.track()
		-- Let go of the shield if it breaks while held.
		if Actions.blocking and Actions.shieldBroken() then
			Actions.setBlock(false)
		end
	end)
end

return InputController
