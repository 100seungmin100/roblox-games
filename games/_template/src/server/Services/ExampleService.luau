-- A service is a table with optional Init() and Start().
-- Init: set up state, no cross-service calls. Start: connect events, may use other services.

local Players = game:GetService("Players")

local ExampleService = {}

function ExampleService.Init()
	ExampleService.joined = 0
end

function ExampleService.Start()
	Players.PlayerAdded:Connect(function(player)
		ExampleService.joined += 1
		print(`[ExampleService] {player.Name} joined ({ExampleService.joined} this session)`)
	end)
end

return ExampleService
