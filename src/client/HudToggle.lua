-- A small "Hide UI" button: tucks away the HUD extras (quest card, map, XP bar,
-- compass, player list, kill feed, admin button) so they don't get in the way,
-- especially on phones. Your hotbar, stats, menu buttons and any open panel stay.
-- Press it again ("Show UI") to bring everything back. Remembered per session.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIKit = require(script.Parent.UIKit)

local HudToggle = {}
local HIDE = { "XpBar", "Compass", "Tutorial", "Minimap", "MapTab", "PlayerList", "PlayerListTab", "KillFeed", "AdminButton", "GuideHint" }

function HudToggle.init(hud: ScreenGui)
	local C = UIKit.Colors
	local minimised = false
	local button = UIKit.new("TextButton", {
		Parent = hud,
		Name = "HideUI",
		AnchorPoint = Vector2.new(0, 0),
		Position = UDim2.fromOffset(10, 96),
		Size = UDim2.fromOffset(78, 24),
		BackgroundColor3 = C.wood,
		BackgroundTransparency = 0.15,
		Text = "Hide UI",
		TextColor3 = Color3.new(1, 1, 1),
		TextSize = 14,
		FontFace = UIKit.FontFace,
		AutoButtonColor = true,
		ZIndex = 20,
	}, {
		UIKit.new("UICorner", { CornerRadius = UDim.new(0, 6) }),
		UIKit.new("UIStroke", { Color = C.rim, Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
	})
	local was: { [GuiObject]: boolean } = {}
	local function apply()
		for _, name in HIDE do
			local g = hud:FindFirstChild(name) :: GuiObject?
			if g and g:IsA("GuiObject") then
				if minimised then
					if g.Visible then
						was[g] = true
						g.Visible = false
					end
				elseif was[g] then
					g.Visible = true
				end
			end
		end
		if not minimised then
			table.clear(was)
		end
	end
	button.Activated:Connect(function()
		minimised = not minimised
		hud:SetAttribute("Minimised", minimised)
		button.Text = if minimised then "Show UI" else "Hide UI"
		apply()
	end)
	-- Some of these redraw themselves (the quest card, the map): keep them tucked away.
	RunService.Heartbeat:Connect(function()
		if minimised then
			apply()
		end
	end)
	_ = Players
end

return HudToggle
