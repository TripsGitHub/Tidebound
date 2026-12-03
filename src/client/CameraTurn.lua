-- Holding right mouse while you walk: you turn to face where the camera looks, like a
-- smoother shift lock, so you can steer with the mouse. Standing still, right mouse
-- turns the camera freely as usual and you stay as you are.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local CameraTurn = {}
local player = Players.LocalPlayer

function CameraTurn.start()
	local steering = false
	RunService.RenderStepped:Connect(function(dt)
		local character = player.Character
		local hum = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not hum or not root then
			return
		end
		local want = UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
			and hum.MoveDirection.Magnitude > 0.1
			and not hum.Sit
			and hum.Health > 0
		if want then
			steering = true
			hum.AutoRotate = false
			local look = workspace.CurrentCamera.CFrame.LookVector
			local flat = Vector3.new(look.X, 0, look.Z)
			if flat.Magnitude > 0.05 then
				local goal = CFrame.lookAt(root.Position, root.Position + flat.Unit)
				local alpha = 1 - math.exp(-dt * 14)
				root.CFrame = root.CFrame:Lerp(goal, alpha)
			end
		elseif steering then
			steering = false
			hum.AutoRotate = true
		end
	end)
end

return CameraTurn
