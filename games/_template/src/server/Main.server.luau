-- Server entry point. Do not put game logic here.
-- Every ModuleScript in ./Services is loaded automatically: Init() on all, then Start() on all.
-- Add a feature by adding a new service file, so parallel work never edits the same file.

local Loader = require(game:GetService("ReplicatedStorage").Shared.Loader)

Loader.run(script.Parent.Services)
