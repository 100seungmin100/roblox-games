--!strict
-- Loads every ModuleScript under a folder (sorted by name), then calls Init() on all and Start() on all.

local Loader = {}

function Loader.run(folder: Instance): { [string]: any }
	local modules: { ModuleScript } = {}
	for _, child in folder:GetChildren() do
		if child:IsA("ModuleScript") then
			table.insert(modules, child)
		end
	end
	table.sort(modules, function(a, b)
		return a.Name < b.Name
	end)

	local loaded: { [string]: any } = {}
	for _, module in modules do
		loaded[module.Name] = require(module) :: any
	end
	for _, module in modules do
		local m = loaded[module.Name]
		if type(m) == "table" and type(m.Init) == "function" then
			m.Init()
		end
	end
	for _, module in modules do
		local m = loaded[module.Name]
		if type(m) == "table" and type(m.Start) == "function" then
			task.spawn(m.Start)
		end
	end
	return loaded
end

return Loader
