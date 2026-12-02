-- Lune test runner: `lune run scripts/test [filter]`
--
-- Finds every `tests/**/*.spec.luau` under games/* and packages/*, builds a
-- virtual DataModel from that folder's default.project.json (Rojo rules), and
-- runs each spec with Roblox-style `game`, `script` and `require` so tests can
-- `require(game.ReplicatedStorage.Shared.Foo)` exactly like game code does.
--
-- Only pure-Luau modules can be tested this way (no Instance/Vector3/etc).
-- Keep testable logic in src/shared/Logic and src/shared/Data.
--
-- A spec file returns `function(t)` and calls t.test(name, fn) / t.expect(v).

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local serde = require("@lune/serde")
local stdio = require("@lune/stdio")
local task = require("@lune/task")

local filter = process.args[1]

local function join(a: string, b: string): string
	if a == "" or a == "." then
		return b
	end
	return a .. "/" .. b
end

local function dirname(p: string): string
	return string.match(p, "^(.*)/[^/]*$") or "."
end

local function normalize(p: string): string
	local parts = {}
	for part in string.gmatch(p, "[^/]+") do
		if part == ".." and #parts > 0 and parts[#parts] ~= ".." then
			table.remove(parts)
		elseif part ~= "." then
			table.insert(parts, part)
		end
	end
	return table.concat(parts, "/")
end

local function sortedDir(p: string): { string }
	local names = fs.readDir(p)
	table.sort(names)
	return names
end

---------------------------------------------------------------------------
-- Virtual instances
---------------------------------------------------------------------------

type Node = {
	Name: string,
	ClassName: string,
	Parent: Node?,
	_children: { [string]: Node },
	_order: { string },
	_source: string?, -- module file path, if this node is a ModuleScript
}

local NodeMethods = {}
local nodeMeta = {}

local function newNode(name: string, className: string, parent: Node?): Node
	local node = setmetatable({
		Name = name,
		ClassName = className,
		Parent = parent,
		_children = {},
		_order = {},
	}, nodeMeta) :: any
	if parent then
		if parent._children[name] == nil then
			table.insert(parent._order, name)
		end
		parent._children[name] = node
	end
	return node
end

function NodeMethods.FindFirstChild(self: Node, name: string): Node?
	return self._children[name]
end

function NodeMethods.WaitForChild(self: Node, name: string): Node
	local child = self._children[name]
	if not child then
		error(`WaitForChild: {self.Name} has no child named "{name}" (it would hang in Roblox)`, 2)
	end
	return child
end

function NodeMethods.GetChildren(self: Node): { Node }
	local out = {}
	for _, name in self._order do
		table.insert(out, self._children[name])
	end
	return out
end

function NodeMethods.IsA(self: Node, className: string): boolean
	return self.ClassName == className or (className == "LuaSourceContainer" and self._source ~= nil)
end

function NodeMethods.GetService(self: Node, name: string): Node
	return self._children[name] or newNode(name, name, self)
end

function NodeMethods.GetFullName(self: Node): string
	if self.Parent == nil or self.Parent.ClassName == "DataModel" then
		return self.Name
	end
	return NodeMethods.GetFullName(self.Parent) .. "." .. self.Name
end

nodeMeta.__index = function(self, key)
	if NodeMethods[key] then
		return NodeMethods[key]
	end
	local child = rawget(self, "_children")[key]
	if child then
		return child
	end
	error(`{NodeMethods.GetFullName(self)} has no child or member "{key}"`, 2)
end
nodeMeta.__tostring = function(self)
	return self.Name
end

-- Rojo file rules for a directory mounted with $path.
local function mountPath(node: Node, fsPath: string)
	if fs.isFile(fsPath) then
		node._source = fsPath
		node.ClassName = "ModuleScript"
		return
	end
	for _, file in sortedDir(fsPath) do
		local full = join(fsPath, file)
		if fs.isDir(full) then
			mountPath(newNode(file, "Folder", node), full)
		else
			local base, ext = string.match(file, "^(.-)%.(luau?)$")
			if base and ext then
				if base == "init" then
					node._source = full
					node.ClassName = "ModuleScript"
				elseif string.match(base, "%.server$") or string.match(base, "%.client$") then
					local scriptName = string.gsub(base, "%.%a+$", "")
					newNode(scriptName, "Script", node)
				else
					local child = newNode(base, "ModuleScript", node)
					child._source = full
				end
			end
		end
	end
end

local function mountTree(node: Node, tree: { [string]: any }, projectDir: string)
	if tree["$className"] then
		node.ClassName = tree["$className"]
	end
	if tree["$path"] then
		mountPath(node, normalize(join(projectDir, tree["$path"])))
	end
	for key, value in tree do
		if string.sub(key, 1, 1) ~= "$" and type(value) == "table" then
			local child = node._children[key] or newNode(key, value["$className"] or "Folder", node)
			mountTree(child, value, projectDir)
		end
	end
end

local function buildDataModel(projectFile: string): Node
	local project = serde.decode("json", fs.readFile(projectFile))
	local projectDir = dirname(projectFile)
	local dataModel = newNode("game", "DataModel", nil)
	if project.tree["$className"] == "DataModel" then
		mountTree(dataModel, project.tree, projectDir)
	else
		-- A package (not a place): mount it at ReplicatedStorage.<name>.
		local rs = NodeMethods.GetService(dataModel, "ReplicatedStorage")
		mountTree(newNode(project.name, "Folder", rs), project.tree, projectDir)
	end
	return dataModel
end

---------------------------------------------------------------------------
-- Module loading
---------------------------------------------------------------------------

-- Minimal stand-ins for Roblox value types so data/config modules that build
-- colors, vectors or enums can load. They only store their components.
local function valueType(typeName: string, fields: { string })
	local meta = {
		__tostring = function(self)
			local parts = {}
			for _, f in fields do
				table.insert(parts, tostring(self[f]))
			end
			return `{typeName}({table.concat(parts, ", ")})`
		end,
		__eq = function(a, b)
			for _, f in fields do
				if a[f] ~= b[f] then
					return false
				end
			end
			return true
		end,
	}
	return function(...)
		local args = table.pack(...)
		local v = { _type = typeName }
		for i, f in fields do
			v[f] = args[i] or 0
		end
		return setmetatable(v, meta)
	end
end

local newColor3 = valueType("Color3", { "R", "G", "B" })
local newVector2 = valueType("Vector2", { "X", "Y" })
local newVector3 = valueType("Vector3", { "X", "Y", "Z" })
local newUDim = valueType("UDim", { "Scale", "Offset" })
local newUDim2 = valueType("UDim2", { "XScale", "XOffset", "YScale", "YOffset" })

local enumMeta = {}
enumMeta.__index = function(self, key)
	local child = setmetatable({ _path = rawget(self, "_path") .. "." .. key }, enumMeta)
	rawset(self, key, child)
	return child
end
enumMeta.__tostring = function(self)
	return rawget(self, "_path")
end

local robloxShims = {
	Color3 = {
		new = newColor3,
		fromRGB = function(r, g, b)
			return newColor3((r or 0) / 255, (g or 0) / 255, (b or 0) / 255)
		end,
		fromHSV = function(h, s, v)
			return newColor3(h, s, v)
		end,
		fromHex = function(hex)
			hex = string.gsub(hex, "#", "")
			return newColor3(
				tonumber(string.sub(hex, 1, 2), 16) / 255,
				tonumber(string.sub(hex, 3, 4), 16) / 255,
				tonumber(string.sub(hex, 5, 6), 16) / 255
			)
		end,
	},
	Vector2 = { new = newVector2, zero = newVector2(0, 0) },
	Vector3 = { new = newVector3, zero = newVector3(0, 0, 0), one = newVector3(1, 1, 1) },
	UDim = { new = newUDim },
	UDim2 = {
		new = newUDim2,
		fromScale = function(x, y)
			return newUDim2(x, 0, y, 0)
		end,
		fromOffset = function(x, y)
			return newUDim2(0, x, 0, y)
		end,
	},
	NumberRange = { new = valueType("NumberRange", { "Min", "Max" }) },
	Enum = setmetatable({ _path = "Enum" }, enumMeta),
	warn = function(...)
		print("[warn]", ...)
	end,
}

local function makeRuntime(dataModel: Node)
	local cache: { [string]: any } = {}
	local loading: { [string]: boolean } = {}
	local requireFn

	local function makeEnv(scriptNode: any)
		local env = {
			game = dataModel,
			script = scriptNode,
			require = requireFn,
			task = task,
		}
		for k, v in robloxShims do
			env[k] = v
		end
		return setmetatable(env, { __index = _G })
	end

	local function loadFile(path: string, scriptNode: any)
		local chunk = luau.load(fs.readFile(path), {
			debugName = path,
			environment = makeEnv(scriptNode),
		})
		return chunk()
	end

	requireFn = function(target: any)
		if type(target) == "string" then
			return require(target) -- @lune/* builtins
		end
		local source = type(target) == "table" and rawget(target, "_source")
		if not source then
			error(`require: {tostring(target)} is not a ModuleScript`, 2)
		end
		if cache[source] == nil then
			if loading[source] then
				error(`require: circular dependency on {source}`, 2)
			end
			loading[source] = true
			local result = loadFile(source, target)
			loading[source] = nil
			if result == nil then
				error(`require: {source} did not return a value`, 2)
			end
			cache[source] = result
		end
		return cache[source]
	end

	return loadFile
end

---------------------------------------------------------------------------
-- Assertions
---------------------------------------------------------------------------

local function show(v: any): string
	if type(v) == "string" then
		return string.format("%q", v)
	end
	return tostring(v)
end

local function deepEqual(a: any, b: any): boolean
	if a == b then
		return true
	end
	if type(a) ~= "table" or type(b) ~= "table" then
		return false
	end
	for k, v in a do
		if not deepEqual(v, b[k]) then
			return false
		end
	end
	for k in b do
		if a[k] == nil then
			return false
		end
	end
	return true
end

local function expect(actual: any)
	local e = {}
	function e.toBe(expected: any)
		if actual ~= expected then
			error(`expected {show(expected)}, got {show(actual)}`, 2)
		end
	end
	function e.toEqual(expected: any)
		if not deepEqual(actual, expected) then
			error(`expected tables to be deeply equal`, 2)
		end
	end
	function e.toBeNear(expected: number, epsilon: number?)
		if math.abs(actual - expected) > (epsilon or 1e-6) then
			error(`expected ~{expected}, got {actual}`, 2)
		end
	end
	function e.toBeTruthy()
		if not actual then
			error(`expected a truthy value, got {show(actual)}`, 2)
		end
	end
	function e.toThrow(fragment: string?)
		local ok, err = pcall(actual)
		if ok then
			error("expected function to throw", 2)
		end
		if fragment and not string.find(tostring(err), fragment, 1, true) then
			error(`expected error containing {show(fragment)}, got {show(tostring(err))}`, 2)
		end
	end
	return e
end

---------------------------------------------------------------------------
-- Discovery + run
---------------------------------------------------------------------------

local function findSpecs(dir: string, out: { string })
	if not fs.isDir(dir) then
		return
	end
	for _, name in sortedDir(dir) do
		local full = join(dir, name)
		if fs.isDir(full) then
			findSpecs(full, out)
		elseif string.match(name, "%.spec%.luau?$") then
			table.insert(out, full)
		end
	end
end

local passed, failed = 0, 0
local failures = {}

for _, root in { "packages", "games" } do
	if fs.isDir(root) then
		for _, name in sortedDir(root) do
			local dir = join(root, name)
			local projectFile = join(dir, "default.project.json")
			local specs = {}
			findSpecs(join(dir, "tests"), specs)
			if #specs > 0 and fs.isFile(projectFile) then
				print(stdio.style("bold") .. dir .. stdio.style("reset"))
				for _, spec in specs do
					if filter == nil or string.find(spec, filter, 1, true) then
						local loadFile = makeRuntime(buildDataModel(projectFile))
						local okLoad, suite = pcall(loadFile, spec, nil)
						if not okLoad or type(suite) ~= "function" then
							failed += 1
							table.insert(failures, `{spec}: failed to load: {suite}`)
							print(stdio.color("red") .. `  ✗ {spec} (load error)` .. stdio.color("reset"))
						else
							suite({
								expect = expect,
								test = function(testName: string, fn: () -> ())
									local ok, err = pcall(fn)
									if ok then
										passed += 1
										print(stdio.color("green") .. "  ✓ " .. stdio.color("reset") .. testName)
									else
										failed += 1
										table.insert(failures, `{spec} > {testName}: {err}`)
										print(stdio.color("red") .. "  ✗ " .. testName .. stdio.color("reset"))
									end
								end,
							})
						end
					end
				end
			end
		end
	end
end

print("")
for _, failure in failures do
	print(stdio.color("red") .. failure .. stdio.color("reset"))
end
print(`{passed} passed, {failed} failed`)
if failed > 0 or passed == 0 then
	process.exit(1)
end
