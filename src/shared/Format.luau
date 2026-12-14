--!strict
local Format = {}

local suffixes = { "", "K", "M", "B", "T", "Qa", "Qi" }

-- 1234 -> "1.23K", 5_600_000 -> "5.6M"
function Format.Number(n: number): string
	if n < 1000 then
		return tostring(math.floor(n))
	end
	local index = 1
	while n >= 1000 and index < #suffixes do
		n /= 1000
		index += 1
	end
	local text = string.format("%.2f", n):gsub("%.?0+$", "")
	return text .. suffixes[index]
end

function Format.Cash(n: number): string
	return "$" .. Format.Number(n)
end

return Format
