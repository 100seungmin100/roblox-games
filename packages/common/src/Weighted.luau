--!strict
-- Weighted random picks (drop tables, rarity rolls, gacha-free collection rewards).

export type Entry<T> = { value: T, weight: number }

local Weighted = {}

-- Picks one entry's value. `rng` defaults to math.random; pass a seeded
-- function (returning a float in [0, 1)) for deterministic tests.
function Weighted.pick<T>(entries: { Entry<T> }, rng: (() -> number)?): T
	assert(#entries > 0, "Weighted.pick: entries is empty")
	local total = 0
	for _, entry in entries do
		assert(entry.weight >= 0, "Weighted.pick: negative weight")
		total += entry.weight
	end
	assert(total > 0, "Weighted.pick: total weight is 0")
	local roll = (if rng then rng() else math.random()) * total
	for _, entry in entries do
		roll -= entry.weight
		if roll < 0 then
			return entry.value
		end
	end
	return entries[#entries].value
end

-- Probability of each value, for showing odds in UI (required for paid random items).
function Weighted.odds<T>(entries: { Entry<T> }): { [T]: number }
	local total = 0
	for _, entry in entries do
		total += entry.weight
	end
	local result = {}
	for _, entry in entries do
		result[entry.value] = (result[entry.value] or 0) + entry.weight / total
	end
	return result
end

return Weighted
