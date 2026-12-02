-- Daily quest / login reward invariants.
local Config = require(game.ReplicatedStorage.PotionShared.Config)
local Util = require(game.ReplicatedStorage.PotionShared.Util)

return function(t)
	t.test("daily quests are distinct, known, and stable for the same day", function()
		for day = 20000, 20060 do
			for _, userId in { 1, 91268485, 123456789 } do
				local ids = Util.dailyQuests(day, userId)
				t.expect(#ids).toBe(math.min(Config.DailyQuestCount, #Config.Quests))
				local seen = {}
				for i, id in ids do
					t.expect(Config.QuestById[id] ~= nil).toBe(true)
					t.expect(seen[id]).toBe(nil)
					seen[id] = true
					t.expect(Util.dailyQuests(day, userId)[i]).toBe(id)
				end
			end
		end
	end)

	t.test("login streak grows on consecutive days and resets after a gap", function()
		t.expect(Util.nextLoginStreak(-1, 0, 100)).toBe(1)
		t.expect(Util.nextLoginStreak(99, 4, 100)).toBe(5)
		t.expect(Util.nextLoginStreak(100, 4, 100)).toBe(4)
		t.expect(Util.nextLoginStreak(97, 4, 100)).toBe(1)
	end)

	t.test("rewards are positive and grow with progress", function()
		local starter = { upgrades = {} }
		local veteran = { upgrades = { GardenTier = 3, SellBonus = 5 }, rebirths = 2 }
		for _, q in Config.Quests do
			t.expect(Util.questReward(starter, q.id) > 0).toBe(true)
			t.expect(Util.questReward(veteran, q.id) > Util.questReward(starter, q.id)).toBe(true)
		end
		for streak = 1, 10 do
			t.expect(Util.loginReward(starter, streak) >= Util.loginReward(starter, math.max(1, streak - 1))).toBe(true)
		end
	end)
end
