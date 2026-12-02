-- Lucky (critical) brew invariants.
local Config = require(game.ReplicatedStorage.PotionShared.Config)
local Util = require(game.ReplicatedStorage.PotionShared.Util)

return function(t)
	t.test("crit chance is positive, never falls with ladle level, and stays capped", function()
		local previous = 0
		for level = 0, Config.UpgradeById.LuckyLadle.maxLevel + 5 do
			local chance = Util.critChance({ upgrades = { LuckyLadle = level } })
			t.expect(chance > 0).toBe(true)
			t.expect(chance >= previous).toBe(true)
			t.expect(chance <= Config.CritBrew.maxChance).toBe(true)
			previous = chance
		end
	end)

	t.test("a crit multiplies the batch, a miss keeps it", function()
		local data = { upgrades = {} }
		local count, crit = Util.critBrewCount(data, 5, 0)
		t.expect(crit).toBe(true)
		t.expect(count).toBe(5 * Config.CritBrew.multiplier)
		count, crit = Util.critBrewCount(data, 5, 0.999)
		t.expect(crit).toBe(false)
		t.expect(count).toBe(5)
	end)
end
