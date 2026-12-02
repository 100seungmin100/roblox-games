local Weighted = require(game.ReplicatedStorage.Common.Weighted)

return function(t)
	local entries = {
		{ value = "common", weight = 3 },
		{ value = "rare", weight = 1 },
	}

	t.test("pick respects weights at the boundaries", function()
		t.expect(Weighted.pick(entries, function()
			return 0
		end)).toBe("common")
		t.expect(Weighted.pick(entries, function()
			return 0.74
		end)).toBe("common")
		t.expect(Weighted.pick(entries, function()
			return 0.76
		end)).toBe("rare")
	end)

	t.test("odds sum to 1", function()
		local odds = Weighted.odds(entries)
		t.expect(odds.common).toBeNear(0.75)
		t.expect(odds.rare).toBeNear(0.25)
	end)

	t.test("pick rejects empty tables", function()
		t.expect(function()
			Weighted.pick({})
		end).toThrow("empty")
	end)
end
