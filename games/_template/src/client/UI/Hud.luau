local Players = game:GetService("Players")

local Hud = {}

function Hud.mount()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Hud"
	gui.ResetOnSpawn = false

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromOffset(240, 40)
	label.Position = UDim2.new(0, 16, 0, 16)
	label.BackgroundTransparency = 0.3
	label.Text = "Hello from the template"
	label.Parent = gui

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return gui
end

return Hud
