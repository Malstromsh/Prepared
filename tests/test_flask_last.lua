-- The flask last, after the food and the elixirs, whatever the preset's order.
local TITANS, MONGOOSE, STEW, SCROLL = 13510, 13452, 250068, 10310

function SETUP()
	for _, id in ipairs({ TITANS, MONGOOSE, STEW, SCROLL }) do WOW.state.bags[id] = 5 end
end

function RUN()
	login()
	local ns = ShConsums
	ns.settings.rebuffConfirmWorld = false
	local p = ns.Presets.New("Raid")
	-- the flask listed first
	for _, id in ipairs({ TITANS, MONGOOSE, STEW, SCROLL }) do ns.Presets.AddItem(p, id) end
	ns.Presets.Changed()
	WOW.Advance(1)
	local order = {}
	for _, step in ipairs(ns.Rebuff.Plan(p)) do order[#order + 1] = step.row.id end
	eq(table.concat(order, ","), table.concat({ SCROLL, STEW, MONGOOSE, TITANS }, ","), "scroll, food, elixir, then the flask")
	-- while eating: the elixir first, the flask after it
	ns.Tracker.snapshot.eating = true
	local a = ns.Rebuff.Next()
	eq(a and a.id, MONGOOSE, "eating: the elixir before the flask")
	WOW.state.auras[ns.Catalog.Get(MONGOOSE).b] = { expirationTime = WOW.now + 3600, duration = 3600 }
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	ns.Tracker.snapshot.eating = true
	a = ns.Rebuff.Next()
	eq(a and a.id, TITANS, "then the flask, still eating")
end
