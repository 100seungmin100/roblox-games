local Wallet = require(game.ReplicatedStorage.Shared.Logic.Wallet)
local Economy = require(game.ReplicatedStorage.Shared.Data.Economy)

return function(t)
	t.test("new wallet starts with configured coins", function()
		t.expect(Wallet.new().coins).toBe(Economy.startingCoins)
	end)

	t.test("trySpend refuses to go negative", function()
		local w = Wallet.new(10)
		t.expect(Wallet.trySpend(w, 11)).toBe(false)
		t.expect(w.coins).toBe(10)
		t.expect(Wallet.trySpend(w, 10)).toBe(true)
		t.expect(w.coins).toBe(0)
	end)

	t.test("add caps at maxCoins", function()
		local w = Wallet.new(Economy.maxCoins - 1)
		Wallet.add(w, 100)
		t.expect(w.coins).toBe(Economy.maxCoins)
	end)
end
