local Format = require(game.ReplicatedStorage.Common.Format)

return function(t)
	t.test("abbreviate keeps small numbers whole", function()
		t.expect(Format.abbreviate(0)).toBe("0")
		t.expect(Format.abbreviate(999)).toBe("999")
	end)

	t.test("abbreviate adds suffixes and trims zeros", function()
		t.expect(Format.abbreviate(1000)).toBe("1K")
		t.expect(Format.abbreviate(1250)).toBe("1.2K")
		t.expect(Format.abbreviate(1500000)).toBe("1.5M")
		t.expect(Format.abbreviate(-2500)).toBe("-2.5K")
	end)

	t.test("commas groups thousands", function()
		t.expect(Format.commas(1234567)).toBe("1,234,567")
		t.expect(Format.commas(100)).toBe("100")
		t.expect(Format.commas(-1000)).toBe("-1,000")
	end)

	t.test("duration formats m:ss and h:mm:ss", function()
		t.expect(Format.duration(75)).toBe("1:15")
		t.expect(Format.duration(3725)).toBe("1:02:05")
	end)
end
