-- Builds UI from modules in ../UI. Keep UI construction in UI/, wiring here.

local HudController = {}

function HudController.Start()
	local Hud = require(script.Parent.Parent.UI.Hud)
	Hud.mount()
end

return HudController
