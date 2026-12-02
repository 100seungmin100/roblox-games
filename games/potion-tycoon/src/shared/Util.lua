-- 서버와 클라이언트가 똑같이 쓰는 계산 함수 (가격, 시간, 로테이션)
local Config = require(script.Parent.Config)

local Util = {}

function Util.formatNumber(n)
	n = math.floor(n or 0)
	local suffixes = { "", "K", "M", "B", "T", "Qa", "Qi" }
	local i = 1
	local v = n
	while v >= 1000 and i < #suffixes do
		v = v / 1000
		i = i + 1
	end
	if i == 1 then
		return tostring(n)
	end
	return string.format("%.1f%s", v, suffixes[i])
end

function Util.formatTime(seconds)
	seconds = math.max(0, math.floor(seconds))
	local m = math.floor(seconds / 60)
	local s = seconds % 60
	if m >= 60 then
		return string.format("%d:%02d:%02d", math.floor(m / 60), m % 60, s)
	end
	return string.format("%d:%02d", m, s)
end

function Util.level(data, upgradeId)
	return (data.upgrades and data.upgrades[upgradeId]) or 0
end

function Util.gardenTier(data)
	return 1 + Util.level(data, "GardenTier")
end

function Util.cauldronCount(data)
	return 1 + Util.level(data, "Cauldrons")
end

function Util.batchSize(data)
	return 1 + Util.level(data, "BatchSize")
end

function Util.equipSlots(passes)
	if passes and passes.ExtraPetSlot then
		return Config.BaseEquipSlots + 1
	end
	return Config.BaseEquipSlots
end

-- 다음 레벨 비용. 최대 레벨이면 nil
function Util.upgradeCost(upgradeId, currentLevel)
	local u = Config.UpgradeById[upgradeId]
	if not u or currentLevel >= u.maxLevel then
		return nil
	end
	if u.costs then
		return u.costs[currentLevel + 1]
	end
	return math.floor(u.baseCost * (u.growth ^ currentLevel))
end

function Util.recipeUnlocked(data, recipe)
	local tier = Util.gardenTier(data)
	for ingId in pairs(recipe.needs) do
		local ing = Config.IngredientById[ingId]
		if ing and ing.tier > tier then
			return false
		end
	end
	return true
end

-- 지금 재료로 몇 개 만들 수 있는지 (가마솥 크기 한도 적용)
function Util.brewableCount(data, recipe)
	local count = Util.batchSize(data)
	for ingId, need in pairs(recipe.needs) do
		local have = (data.ingredients and data.ingredients[ingId]) or 0
		count = math.min(count, math.floor(have / need))
	end
	return count
end

-- 대박 제조 확률 (0 ~ maxChance)
function Util.critChance(data)
	local c = Config.CritBrew
	return math.min(c.maxChance, c.baseChance + c.perLevel * Util.level(data, "LuckyLadle"))
end

-- roll 은 0 이상 1 미만의 난수. 대박이면 늘어난 개수, 아니면 원래 개수와 false
function Util.critBrewCount(data, count, roll)
	if roll < Util.critChance(data) then
		return count * Config.CritBrew.multiplier, true
	end
	return count, false
end

function Util.brewTime(data, recipe, passes)
	local t = recipe.time * (1 - 0.06 * Util.level(data, "BrewSpeed"))
	if passes and passes.FastBrew then
		t = t * 0.5
	end
	return math.max(1, t)
end

function Util.getRotation(now)
	local idx = math.floor(now / Config.RotationSeconds)
	local recipe = Config.Recipes[(idx % #Config.Recipes) + 1]
	local egg = Config.LimitedEggs[(idx % #Config.LimitedEggs) + 1]
	return {
		index = idx,
		featuredRecipe = recipe.id,
		limitedEgg = egg.id,
		endsIn = Config.RotationSeconds - (now % Config.RotationSeconds),
	}
end

function Util.getEvent(now)
	local inHour = now % 3600
	local fullMoon = inHour < Config.FullMoonSeconds
	local timer
	if fullMoon then
		timer = Config.FullMoonSeconds - inHour
	else
		timer = 3600 - inHour
	end
	local wday = os.date("!*t", math.floor(now)).wday -- 1 = 일요일, 7 = 토요일
	return {
		fullMoon = fullMoon,
		fullMoonTimer = timer,
		weekend = (wday == 1 or wday == 7),
	}
end

function Util.harvestAmount(data, now)
	local amount = 1 + Util.level(data, "HarvestAmount")
	if Util.getEvent(now).weekend then
		amount = amount * Config.WeekendHarvestMultiplier
	end
	return amount
end

function Util.petMultiplier(data)
	local bonus = 0
	local equipped = {}
	for _, uid in ipairs(data.equipped or {}) do
		equipped[uid] = true
	end
	for _, pet in ipairs(data.pets or {}) do
		if equipped[pet.uid] then
			local def = Config.Pets[pet.id]
			if def then
				bonus = bonus + (def.mult - 1)
			end
		end
	end
	return 1 + bonus
end

-- 환생 ----------------------------------------------------------------------
function Util.rebirths(data)
	return (data and data.rebirths) or 0
end

function Util.rebirthCost(rebirths)
	local r = Config.Rebirth
	return math.floor(r.baseCost * (r.growth ^ rebirths))
end

function Util.rebirthMultiplier(data)
	return 1 + Config.Rebirth.bonusPerRebirth * Util.rebirths(data)
end

-- 환생 적용 (data 를 직접 바꿈). 펫, 발견 기록, 총 수익, 영수증은 유지
function Util.applyRebirth(data)
	data.rebirths = Util.rebirths(data) + 1
	data.coins = Config.Rebirth.startCoins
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

-- 일일 퀘스트 / 출석 ------------------------------------------------------
function Util.dayIndex(now)
	return math.floor(now / 86400)
end

-- 그날 그 플레이어의 퀘스트 id 목록 (같은 날이면 몇 번 불러도 같음)
function Util.dailyQuests(day, userId)
	local seed = (day * 7919 + (userId or 0) * 104729) % 2147483647
	local pool = {}
	for _, q in ipairs(Config.Quests) do
		table.insert(pool, q.id)
	end
	local picked = {}
	for _ = 1, math.min(Config.DailyQuestCount, #pool) do
		seed = (seed * 48271) % 2147483647
		local i = (seed % #pool) + 1
		table.insert(picked, table.remove(pool, i))
	end
	return picked
end

-- 보상 단위 : 열린 물약 중 가장 비싼 기본가 x 가게 홍보 x 환생 배수
function Util.rewardUnit(data)
	local best = 0
	for _, r in ipairs(Config.Recipes) do
		if Util.recipeUnlocked(data, r) and r.value > best then
			best = r.value
		end
	end
	best = best * (1 + 0.1 * Util.level(data, "SellBonus")) * Util.rebirthMultiplier(data)
	return math.max(Config.QuestRewardMin, best)
end

function Util.questReward(data, questId)
	local mult
	if questId == "AllClear" then
		mult = Config.QuestAllClearReward
	else
		local q = Config.QuestById[questId]
		mult = q and q.reward or 0
	end
	return math.floor(Util.rewardUnit(data) * mult)
end

-- 오늘 접속했을 때의 연속 출석 일수
function Util.nextLoginStreak(lastDay, streak, today)
	if lastDay == today then
		return streak
	elseif lastDay == today - 1 then
		return streak + 1
	end
	return 1
end

function Util.loginReward(data, streak)
	local list = Config.LoginRewards
	local mult = list[math.clamp(streak, 1, #list)]
	return math.floor(Util.rewardUnit(data) * mult)
end

function Util.sellPrice(data, recipeId, now, passes)
	local recipe = Config.RecipeById[recipeId]
	if not recipe then
		return 0
	end
	local price = recipe.value
	price = price * (1 + 0.1 * Util.level(data, "SellBonus"))
	price = price * Util.petMultiplier(data)
	price = price * Util.rebirthMultiplier(data)
	if passes and passes.VIP then
		price = price * Config.VIPSellMultiplier
	end
	if Util.getEvent(now).fullMoon then
		price = price * Config.FullMoonMultiplier
	end
	if Util.getRotation(now).featuredRecipe == recipeId then
		price = price * Config.FeaturedMultiplier
	end
	return math.floor(price)
end

function Util.needsText(recipe)
	local parts = {}
	for _, ing in ipairs(Config.Ingredients) do
		local n = recipe.needs[ing.id]
		if n then
			table.insert(parts, ing.name .. " " .. n)
		end
	end
	return table.concat(parts, ", ")
end

function Util.eggOddsText(egg)
	local total = 0
	for _, p in ipairs(egg.pets) do
		total = total + p.weight
	end
	local parts = {}
	for _, p in ipairs(egg.pets) do
		local def = Config.Pets[p.id]
		table.insert(parts, string.format("%s %g%%", def.name, math.floor(p.weight / total * 1000 + 0.5) / 10))
	end
	return table.concat(parts, " · ")
end

return Util
