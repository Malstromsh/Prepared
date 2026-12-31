-- The tracker, not preparing: only the consumables that leave a buff. What is
-- only carried (a potion) shows while preparing, in the shopping list; a
-- preset holding nothing else says so.
local MONGOOSE, STEW, FREE_ACTION = 13452, 250068, 5634

function SETUP()
	for _, id in ipairs({ MONGOOSE, STEW, FREE_ACTION }) do WOW.state.bags[id] = 5 end
end

function RUN()
	login()
	local ns = ShConsums
	local T, P, look = ns.TrackerUI, ns.Presets, ns.Look()
	look.hideInCombat = false
	T.Place()
	local p = P.New("Raid")
	for _, id in ipairs({ MONGOOSE, STEW, FREE_ACTION }) do P.AddItem(p, id).want = 10 end
	P.Force(p.id)
	eq(ns.Tracker.Row({ id = FREE_ACTION }).state, "stock", "the potion leaves no buff")
	WOW.state.auras[ns.Catalog.Get(MONGOOSE).b] = { expirationTime = WOW.now + 3000, duration = 3600 }
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	local function Line(id) for _, row in ipairs(T.rows) do if row:IsShown() and row.data and row.data.id == id then return row end end end
	local function Full(row) return row.icon.desaturated == false and row.icon.alpha == 1 end
	local function Grey(row) return row.icon.desaturated == true and row.icon.alpha == 0.6 end

	for _, compact in ipairs({ false, true }) do
		local how = compact and "compact" or "list"
		look.compact = compact
		T.ApplyLook()

		look.onlyDue = false; T.Refresh()
		check(Line(MONGOOSE) and Full(Line(MONGOOSE)), how .. ", all shown: the active one in full")
		check(Line(STEW) and Grey(Line(STEW)), how .. ", all shown: the missing one muted")
		check(not Line(FREE_ACTION), how .. ", all shown: no potion")

		look.onlyDue = true; T.Refresh()
		check(not Line(MONGOOSE), how .. ", only missing: the active one hidden")
		check(Line(STEW) and Full(Line(STEW)), how .. ", only missing: the missing one in full")
		check(not Line(FREE_ACTION), how .. ", only missing: no potion")
	end

	-- preparing: every line of the shopping list, the potion too
	look.compact, look.onlyDue = false, false
	T.ApplyLook()
	P.SetPreparing(p.id); T.Refresh()
	check(Line(FREE_ACTION) ~= nil, "preparing: the potion listed")
	P.SetPreparing(nil); T.Refresh()

	-- a preset of potions only: nothing to follow, and said so
	local q = P.New("Potions")
	P.AddItem(q, FREE_ACTION).want = 10
	P.Force(q.id); T.Refresh()
	local said
	for _, row in ipairs(T.rows) do if row:IsShown() and row.empty == "nobuff" then said = true end end
	check(said, "potions only: no buff to follow")
end
