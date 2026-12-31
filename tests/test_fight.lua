-- In a fight the tracker is not redrawn for what it does not show: the group's
-- members, the bags, items loaded for others. Once, at its end.
local MONGOOSE, STEW = 13452, 250068
local roster = { { "DRUID" }, { "PRIEST" }, { "MAGE" } }

function SETUP()
	GetNumGroupMembers = function() return #roster end
	GetRaidRosterInfo = function(i) local r = roster[i]; if r then return "P" .. i, 0, 1, 60, r[1], r[1], "", true, r.dead or false end end
	UnitIsUnit = function(a, b) return a == "raid1" and b == "player" end
	WOW.state.bags[MONGOOSE], WOW.state.bags[STEW] = 5, 5
end

function RUN()
	login()
	ShConsums.Look().hideInCombat = false -- the tracker kept in fights: what it redraws there
	local ns = ShConsums
	local T, P = ns.TrackerUI, ns.Presets
	ns.Look().onlyDue = false
	T.InCapital = function() return true end -- the shopping line shown
	T.Place()
	local p = P.New("Raid")
	P.AddItem(p, MONGOOSE).want = 10
	P.AddItem(p, STEW).want = 10
	P.Force(p.id)
	WOW.state.raid = true
	WOW.Fire("GROUP_ROSTER_UPDATE"); WOW.Advance(2)
	T.Refresh()

	local redraws, shopping = 0, 0
	local nextChange, counts = T.NextChange, P.ShoppingCounts -- once for each redraw
	T.NextChange = function(...) redraws = redraws + 1 return nextChange(...) end
	P.ShoppingCounts = function(...) shopping = shopping + 1 return counts(...) end
	local function Redraws(fn)
		WOW.Advance(3)
		redraws, shopping = 0, 0
		fn()
		WOW.Advance(3)
		return redraws
	end
	local function Often(event, arg) return function() for _ = 1, 20 do WOW.Fire(event, arg); WOW.Advance(0.1) end end end
	local function Combat(on)
		WOW.state.combat = on
		WOW.Fire(on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
	end

	-- in a fight
	Combat(true)
	roster[2].dead = true
	eq(Redraws(Often("UNIT_FLAGS", "raid2")), 0, "fight: a member's state")
	eq(Redraws(Often("UNIT_CONNECTION", "raid2")), 0, "fight: a member's connection")
	eq(Redraws(Often("GROUP_ROSTER_UPDATE")), 0, "fight: the group")
	WOW.state.bags[MONGOOSE] = 4
	eq(Redraws(Often("BAG_UPDATE_DELAYED")), 0, "fight: the bags")
	eq(Redraws(Often("GET_ITEM_INFO_RECEIVED", 999)), 0, "fight: an item of no concern")
	check(Redraws(Often("GET_ITEM_INFO_RECEIVED", MONGOOSE)) > 0, "an item of the preset: its name may have come")
	local tip = T.footerTip
	check(tip ~= nil, "something to get")
	Redraws(T.Refresh)
	eq(redraws, 1, "a redraw of its own, in the fight")
	eq(shopping, 0, "without the shopping worked out again")
	eq(T.footerTip, tip, "the Prepare button's text kept")
	-- its end: the bags and the group caught up with
	check(Redraws(function() Combat(false) end) > 0, "the end: redrawn")
	check(shopping > 0, "the shopping too")
	local fort
	for _, row in ipairs(T.rows) do if row:IsShown() and row.data and row.data.key == "fort" then fort = true end end
	check(not fort, "the priest died in the fight: no Fortitude expected")

	-- dead while the raid fights: out of combat, the events go on
	eq(Redraws(Often("UNIT_FLAGS", "raid3")), 0, "out of combat: nothing changed, no redraw")
	roster[2].dead = false
	eq(Redraws(Often("UNIT_FLAGS", "raid2")), 1, "a member back: one redraw")
	eq(Redraws(Often("UNIT_FLAGS", "target")), 0, "not one of the group")
	eq(Redraws(Often("GET_ITEM_INFO_RECEIVED", 999)), 0, "an item of no concern, out of combat too")

	-- preparing: the counts show in a fight too
	WOW.state.raid = false
	P.SetPreparing(p.id)
	WOW.Advance(1)
	Combat(true)
	WOW.state.bags[MONGOOSE] = 7
	WOW.Fire("BAG_UPDATE_DELAYED"); WOW.Advance(1)
	local line
	for _, row in ipairs(T.rows) do if row:IsShown() and row.data and row.data.id == MONGOOSE then line = row end end
	check(line and line.right.text:find("7/10"), "preparing: the count followed in a fight: " .. tostring(line and line.right.text))
	Combat(false)

	-- the shopping: the other characters listed once for all its consumables
	local listed, OtherChars = 0, ns.Stock.OtherChars
	ns.Stock.OtherChars = function(...) listed = listed + 1 return OtherChars(...) end
	ns.db.chars["Mule-" .. GetRealmName()] = { name = "Mule", realm = GetRealmName(), bags = { [MONGOOSE] = 1, [STEW] = 2 }, bank = {}, mail = {} }
	local found = 0
	for _, r in ipairs(P.Shopping(p)) do found = found + r.fromAlts end
	eq(found, 3, "what Mule has of both")
	eq(listed, 1, "the characters listed once")
	ns.Stock.OtherChars = OtherChars
end
