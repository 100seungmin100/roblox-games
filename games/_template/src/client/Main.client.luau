-- Client entry point. Every ModuleScript in ./Controllers is loaded automatically.

local Loader = require(game:GetService("ReplicatedStorage").Shared.Loader)

Loader.run(script.Parent.Controllers)
