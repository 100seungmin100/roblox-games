-- Rebirth invariants: each rebirth costs more and pays more, and resetting keeps
-- what players collected (pets, records) while clearing the run's progress.
local Config = require(game.ReplicatedStorage.PotionShared.Config)
local Util = require(game.ReplicatedStorage.PotionShared.Util)

local function freshData()
	local data = { coins = 0, ingredients = {}, potions = {}, upgrades = {}, pets = {}, equipped = {} }
	for _, ing in Config.Ingredients do
		data.ingredients[ing.id] = 50
	end
	for _, r in Config.Recipes do
		data.potions[r.id] = 5
	end
	for _, u in Config.Upgrades do
		data.upgrades[u.id] = 1
	end
	return data
end

return function(t)
	t.test("rebirth cost and sell bonus both rise with every rebirth", function()
		local previousCost, previousPrice = 0, 0
		for n = 0, 10 do
			local cost = Util.rebirthCost(n)
			t.expect(cost > previousCost).toBe(true)
			previousCost = cost
			local data = freshData()
			data.rebirths = n
			local price = Util.sellPrice(data, Config.Recipes[1].id, 1800, nil)
			t.expect(price > previousPrice).toBe(true)
			previousPrice = price
		end
	end)

	t.test("rebirth clears the run but keeps pets and records", function()
		local data = freshData()
		data.coins = 999999
		data.totalEarned = 123456
		data.pets = { { uid = "a", id = "Slime" } }
		data.equipped = { "a" }
		data.discovered = { Healing = true }
		Util.applyRebirth(data)
		t.expect(data.rebirths).toBe(1)
		t.expect(data.coins).toBe(Config.Rebirth.startCoins)
		t.expect(data.totalEarned).toBe(123456)
		t.expect(#data.pets).toBe(1)
		t.expect(#data.equipped).toBe(1)
		t.expect(data.discovered.Healing).toBe(true)
		for _, u in Config.Upgrades do
			t.expect(data.upgrades[u.id]).toBe(0)
		end
		for _, ing in Config.Ingredients do
			t.expect(data.ingredients[ing.id]).toBe(0)
		end
		t.expect(Util.rebirthCost(1) > Util.rebirthCost(0)).toBe(true)
	end)
end
