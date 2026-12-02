-- Invariants for the economy/collection data. These should hold however the
-- numbers are tuned, so balancing changes don't need to edit tests.
local Config = require(game.ReplicatedStorage.PotionShared.Config)
local Util = require(game.ReplicatedStorage.PotionShared.Util)

return function(t)
	t.test("every recipe uses known ingredients", function()
		for _, recipe in Config.Recipes do
			for ingId in recipe.needs do
				t.expect(Config.IngredientById[ingId] ~= nil).toBe(true)
			end
		end
	end)

	t.test("upgrade costs rise every level and stop at maxLevel", function()
		for _, upgrade in Config.Upgrades do
			local previous = 0
			for level = 0, upgrade.maxLevel - 1 do
				local cost = Util.upgradeCost(upgrade.id, level)
				t.expect(type(cost)).toBe("number")
				t.expect(cost > previous).toBe(true)
				previous = cost
			end
			t.expect(Util.upgradeCost(upgrade.id, upgrade.maxLevel)).toBe(nil)
		end
	end)

	t.test("brew time never drops below 1 second", function()
		local maxed = { upgrades = { BrewSpeed = 99 } }
		for _, recipe in Config.Recipes do
			t.expect(Util.brewTime(maxed, recipe, { FastBrew = true }) >= 1).toBe(true)
		end
	end)
end
