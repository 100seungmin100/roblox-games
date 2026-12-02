-- 플레이어 데이터 저장/불러오기 (DataStore)
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("PotionShared"):WaitForChild("Config"))

local DataManager = {}

local store, orderedStore
local storeOk = pcall(function()
	store = DataStoreService:GetDataStore(Config.DataStoreName)
	orderedStore = DataStoreService:GetOrderedDataStore(Config.DataStoreName .. "_Earned")
end)

local function deepCopy(t)
	if type(t) ~= "table" then
		return t
	end
	local c = {}
	for k, v in pairs(t) do
		c[k] = deepCopy(v)
	end
	return c
end

function DataManager.defaultData()
	local data = {
		version = 1,
		coins = 0,
		totalEarned = 0,
		potionsSold = 0,
		ingredients = {},
		potions = {},
		upgrades = {},
		pets = {},
		equipped = {},
		luckUntil = 0,
		receipts = {},
		discovered = {},
		rebirths = 0,
		quests = { day = -1, ids = {}, progress = {}, claimed = {}, bonusClaimed = false },
		loginStreak = 0,
		lastLoginDay = -1,
	}
	for _, ing in ipairs(Config.Ingredients) do
		data.ingredients[ing.id] = 0
	end
	for _, r in ipairs(Config.Recipes) do
		data.potions[r.id] = 0
	end
	for _, u in ipairs(Config.Upgrades) do
		data.upgrades[u.id] = 0
	end
	return data
end

-- 새로 추가된 항목을 기존 저장 데이터에 채워 넣기
local function reconcile(data, template)
	for k, v in pairs(template) do
		if data[k] == nil then
			data[k] = deepCopy(v)
		elseif type(v) == "table" and type(data[k]) == "table" then
			reconcile(data[k], v)
		end
	end
	return data
end

local function key(player)
	return "u_" .. player.UserId
end

-- 반환값: data, canSave
function DataManager.load(player)
	if not storeOk or not store then
		return DataManager.defaultData(), false
	end
	for attempt = 1, 3 do
		local ok, result = pcall(function()
			return store:GetAsync(key(player))
		end)
		if ok then
			if type(result) == "table" then
				return reconcile(result, DataManager.defaultData()), true
			end
			return DataManager.defaultData(), true
		end
		warn("[PotionWorkshop] 데이터 불러오기 실패 (" .. attempt .. "/3): " .. tostring(result))
		task.wait(attempt * 2)
	end
	-- 불러오기에 실패하면 덮어쓰기 방지를 위해 저장하지 않음
	return DataManager.defaultData(), false
end

function DataManager.save(player, data)
	if not storeOk or not store then
		return false
	end
	local ok, err = pcall(function()
		store:UpdateAsync(key(player), function()
			return data
		end)
	end)
	if not ok then
		warn("[PotionWorkshop] 저장 실패: " .. tostring(err))
		return false
	end
	if orderedStore then
		pcall(function()
			orderedStore:SetAsync(key(player), math.floor(data.totalEarned))
		end)
	end
	return true
end

-- 전체 서버 랭킹 상위 N명 : { {userId, value}, ... }
function DataManager.getTop(n)
	if not orderedStore then
		return {}
	end
	local ok, page = pcall(function()
		return orderedStore:GetSortedAsync(false, n):GetCurrentPage()
	end)
	if not ok or not page then
		return {}
	end
	local result = {}
	for _, entry in ipairs(page) do
		local userId = tonumber(string.sub(entry.key, 3))
		if userId then
			table.insert(result, { userId = userId, value = entry.value })
		end
	end
	return result
end

return DataManager
