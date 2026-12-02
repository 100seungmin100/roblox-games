--!strict
-- Pure currency logic (no Roblox APIs), so it runs in Lune tests.

local Economy = require(script.Parent.Parent.Data.Economy)

export type Wallet = { coins: number }

local Wallet = {}

function Wallet.new(coins: number?): Wallet
	return { coins = coins or Economy.startingCoins }
end

function Wallet.add(wallet: Wallet, amount: number)
	assert(amount >= 0, "Wallet.add: amount must be >= 0")
	wallet.coins = math.min(wallet.coins + amount, Economy.maxCoins)
end

function Wallet.trySpend(wallet: Wallet, amount: number): boolean
	assert(amount >= 0, "Wallet.trySpend: amount must be >= 0")
	if wallet.coins < amount then
		return false
	end
	wallet.coins -= amount
	return true
end

return Wallet
