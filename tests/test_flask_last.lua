-- The flask last, after the food and the elixirs, whatever the preset's order.
-- By default it waits for the end of the meal (Settings: with the elixirs).
-- Several scrolls: all of them first, step by step, as the presses go.
local TITANS, MONGOOSE, STEW, SCROLL = 13510, 13452, 250068, 10310
local STAM, SAGES = 10307, 13447

function SETUP()
	for _, id in ipairs({ TITANS, MONGOOSE, STEW, SCROLL, STAM, SAGES }) do WOW.state.bags[id] = 5 end
end

local function Order(ns, p)
	local order = {}
	for _, step in ipairs(ns.Rebuff.Plan(p)) do order[#order + 1] = step.row.id end
	return table.concat(order, ",")
end

function RUN()
	login()
	local ns = ShConsums
	ns.settings.rebuffConfirmWorld = false
	check(ns.settings.flaskAfterMeal == true, "the flask after the meal by default")
	local p = ns.Presets.New("Raid")
	-- the flask listed first
	for _, id in ipairs({ TITANS, MONGOOSE, STEW, SCROLL }) do ns.Presets.AddItem(p, id).manual = nil end -- the flask left to the button
	ns.Presets.Changed()
	WOW.Advance(1)
	eq(Order(ns, p), table.concat({ SCROLL, STEW, MONGOOSE, TITANS }, ","), "scroll, food, elixir, then the flask")
	-- while eating: the elixir, then the flask waits for the end of the meal
	ns.Tracker.snapshot.eating = true
	local a = ns.Rebuff.Next()
	eq(a and a.id, MONGOOSE, "eating: the elixir")
	WOW.state.auras[ns.Catalog.Get(MONGOOSE).b] = { expirationTime = WOW.now + 3600, duration = 3600 }
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	ns.Tracker.snapshot.eating = true
	local why
	a, why = ns.Rebuff.Next()
	check(a == nil and why == "eating", "the flask waits for the end of the meal: " .. tostring(why))
	-- the meal over, the scroll and the food on
	for _, id in ipairs({ SCROLL, STEW }) do
		WOW.state.auras[ns.Catalog.Get(id).b] = { expirationTime = WOW.now + 3600, duration = 3600, name = "Well Fed" }
	end
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	ns.Tracker.snapshot.eating = false
	a = ns.Rebuff.Next()
	eq(a and a.id, TITANS, "meal over: the flask")
	-- the setting off: the flask while eating, after the elixirs
	ns.settings.flaskAfterMeal = false
	ns.Tracker.snapshot.eating = true
	a = ns.Rebuff.Next()
	eq(a and a.id, TITANS, "setting off: the flask while eating")
	ns.settings.flaskAfterMeal = true
	for _, id in ipairs({ SCROLL, STEW, MONGOOSE }) do WOW.state.auras[ns.Catalog.Get(id).b] = nil end
	ns.Tracker.snapshot.eating = false
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)

	-- two scrolls and two elixirs: each step whole, in the preset's order
	ns.Presets.AddItem(p, STAM)
	ns.Presets.AddItem(p, SAGES)
	ns.Presets.Changed()
	WOW.Advance(1)
	eq(Order(ns, p), table.concat({ SCROLL, STAM, STEW, MONGOOSE, SAGES, TITANS }, ","), "the scrolls, the food, the elixirs, the flask")
	-- one scroll on: the rest unchanged
	WOW.state.auras[ns.Catalog.Get(STAM).b] = { expirationTime = WOW.now + 1800, duration = 1800 }
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	eq(Order(ns, p), table.concat({ SCROLL, STEW, MONGOOSE, SAGES, TITANS }, ","), "one scroll left: the same order")
end
