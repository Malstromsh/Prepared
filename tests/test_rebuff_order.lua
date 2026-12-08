-- The rebuff button: what is missing first, then what is about to fade.
local DENSE, MONGOOSE, STEW = 12643, 13452, 250068

function SETUP()
	for _, id in ipairs({ DENSE, MONGOOSE, STEW }) do WOW.state.bags[id] = 5 end
end

function RUN()
	login()
	local ns = ShConsums
	ns.settings.rebuffConfirmWorld = false
	local p = ns.Presets.New("Raid")
	for _, id in ipairs({ MONGOOSE, DENSE, STEW }) do ns.Presets.AddItem(p, id) end
	ns.Presets.Changed()
	-- the stone about to fade (a minute left), the food up, the elixir missing
	WOW.state.weapon.mh = { left = 60 * 1000, id = 1703 }
	WOW.state.auras[24799] = { expirationTime = WOW.now + 3600, duration = 3600, name = "Well Fed" }
	WOW.Fire("UNIT_INVENTORY_CHANGED", "player"); WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	local a = ns.Rebuff.Next()
	eq(a and a.id, MONGOOSE, "the missing elixir before the stone about to fade (a weapon comes first otherwise)")
	-- the elixir up: the stone
	WOW.state.auras[ns.Catalog.Get(MONGOOSE).b] = { expirationTime = WOW.now + 3600, duration = 3600 }
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	a = ns.Rebuff.Next()
	eq(a and a.id, DENSE, "then the stone")
	-- both missing: the usual order, the weapon first
	WOW.state.weapon.mh = nil
	WOW.state.auras[ns.Catalog.Get(MONGOOSE).b] = nil
	WOW.Fire("UNIT_INVENTORY_CHANGED", "player"); WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	a = ns.Rebuff.Next()
	eq(a and a.id, DENSE, "both missing: the weapon first, as before")
end
