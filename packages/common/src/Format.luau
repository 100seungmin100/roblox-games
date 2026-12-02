--!strict
-- Number formatting for currency / counters shown in UI.

local Format = {}

local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc" }

-- 1234 -> "1.2K", 1500000 -> "1.5M", 999 -> "999"
function Format.abbreviate(n: number, decimals: number?): string
	local places = decimals or 1
	local sign = if n < 0 then "-" else ""
	local value = math.abs(n)
	local index = 1
	while value >= 1000 and index < #SUFFIXES do
		value /= 1000
		index += 1
	end
	if index == 1 then
		return sign .. tostring(math.floor(value))
	end
	local factor = 10 ^ places
	local rounded = math.floor(value * factor) / factor
	local text = string.format("%." .. places .. "f", rounded)
	text = string.gsub(text, "%.?0+$", "")
	return sign .. text .. SUFFIXES[index]
end

-- 1234567 -> "1,234,567"
function Format.commas(n: number): string
	local sign = if n < 0 then "-" else ""
	local digits = tostring(math.floor(math.abs(n)))
	local out = string.reverse((string.gsub(string.reverse(digits), "(%d%d%d)", "%1,")))
	out = string.gsub(out, "^,", "")
	return sign .. out
end

-- 75 -> "1:15", 3725 -> "1:02:05"
function Format.duration(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	local h = s // 3600
	local m = (s % 3600) // 60
	local sec = s % 60
	if h > 0 then
		return string.format("%d:%02d:%02d", h, m, sec)
	end
	return string.format("%d:%02d", m, sec)
end

return Format
