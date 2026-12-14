--!strict
-- Weekly limited creatures. One is active per week, spawns rarely in every zone,
-- and can never be caught again once its week ends.
--
-- To add more weeks: add a creature to the Limited list in Creatures.luau,
-- then add its id to the end of Schedule below. Never reorder or remove old entries.

local Creatures = require(script.Parent.Creatures)

local WEEK = 7 * 24 * 60 * 60

local Weekly = {
	-- Week 1 starts Friday Dec 18, 2026 at 18:00 UTC (noon US Central). A new week starts every Friday.
	StartTime = 1797616800,
	-- Chance that any new wild spawn is the weekly creature.
	SpawnChance = 1 / 100,
	Schedule = {
		"Frostfang",
		"Jinglepuff",
		"Sparklet",
		"Snowlet",
		"Aurorabbit",
		"Blizzardon",
		"Cocoaloaf",
		"Heartling",
	},
}

-- Which week number it is (1 = first week). Before the start date this is 1, so the
-- first creature can be tested early. Past the end of the schedule there is no weekly creature.
function Weekly.WeekNumber(now: number): number
	return math.max(1, math.floor((now - Weekly.StartTime) / WEEK) + 1)
end

-- The active creature (or nil) and the seconds left in its week.
function Weekly.Current(now: number): (Creatures.Creature?, number)
	local week = Weekly.WeekNumber(now)
	local id = Weekly.Schedule[week]
	local endsAt = Weekly.StartTime + week * WEEK
	if not id then
		return nil, 0
	end
	return Creatures.ById[id], math.max(0, endsAt - now)
end

return Weekly
