--!strict
-- VR: swing your right hand down fast to attack (the trigger also works).
-- Everything else uses the controller buttons that InputController binds.

local RunService = game:GetService("RunService")
local VRService = game:GetService("VRService")
local Workspace = game:GetService("Workspace")

local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local Actions = require(script.Parent.Parent.Actions)

local VRController = {}

local lastPos: Vector3? = nil
local armedAt = 0

local function step(dt: number)
	if not VRService.VREnabled or dt <= 0 then
		lastPos = nil
		return
	end
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local hand = VRService:GetUserCFrame(Enum.UserCFrame.RightHand)
	-- Hand positions are relative to the VR origin; HeadScale matches the camera scale.
	local pos = hand.Position * cam.HeadScale
	local prev = lastPos
	lastPos = pos
	if not prev then
		return
	end
	local velocity = (pos - prev) / dt
	local now = os.clock()
	if velocity.Y < -Config.VR_SWING_SPEED and now >= armedAt then
		Actions.attack()
		armedAt = now + Config.SWING_COOLDOWN
	end
end

function VRController.start()
	RunService.RenderStepped:Connect(step)
end

return VRController
