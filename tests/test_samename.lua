-- Two characters of the account with the same first name (Forever: Solly
-- Shaman, Solly Paladin): each its own record.
function RUN()
	WOW.state.guid = "Player-1-0000AAA"
	login()
	local ns = ShConsums
	local first = ns.CharKey()
	eq(ns.char.guid, "Player-1-0000AAA", "the first one: its id")
	local shaman = ns.Presets.New("Enhancement")

	-- the other one logs on: the same first name, another id and class
	WOW.state.guid = "Player-1-0000BBB"
	local unitClass = UnitClass
	UnitClass = function() return "Paladin", "PALADIN", 2 end
	ns.InitDB()
	local key = ns.CharKey()
	check(key ~= first and key:find("#", 1, true), "its own key: " .. key)
	eq(ns.char.class, "PALADIN", "its own record")
	check(ns.db.chars[first].class ~= "PALADIN", "the first one's record untouched")
	ns.CheckRenamed()
	eq(ns.char.guid, "Player-1-0000BBB", "its id kept")
	-- the first one, and its preset, from Prepare for
	local others = ns.Stock.OtherChars()
	eq(#others, 1, "the other one seen")
	eq(others[1].key, first, "the first one")
	eq(#ns.Presets.For(first), 1, "its preset")

	-- its id unknown when the addon loads: found at login, the records split there
	ns.keyOverride = nil
	ns.db.chars[key] = nil
	local getGuid = UnitGUID
	UnitGUID = function() return nil end
	ns.InitDB()
	eq(ns.CharKey(), first, "no id yet: the plain key")
	eq(ns.db.chars[first].class, "PALADIN", "read into it for now")
	UnitGUID = getGuid
	ns.CheckRenamed()
	check(ns.CharKey() ~= first, "at login: its own key")
	check(ns.db.chars[first].class ~= "PALADIN", "the first one's record back as it was")
	eq(ns.char.class, "PALADIN", "this one's own")
	UnitClass = unitClass
end
