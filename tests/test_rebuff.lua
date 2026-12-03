-- The one-button rebuff: order, bags, meal, weapon confirmation, combat.
local DENSE, STEW, MONGOOSE, TITANS, RUM = 12643, 250068, 13452, 13510, 21151

function SETUP()
	for _, id in ipairs({ DENSE, STEW, MONGOOSE, RUM }) do WOW.state.bags[id] = 5 end
end

local function nextId()
	local a, why = ShConsums.Rebuff.Next()
	return a and a.id, why, a
end

function RUN()
	login()
	local ns = ShConsums
	local p = ns.Presets.New("Raid")
	for _, id in ipairs({ MONGOOSE, RUM, STEW, TITANS, DENSE }) do ns.Presets.AddItem(p, id) end
	ns.Presets.Changed()
	local b = ShConsumsRebuffButton
	check(b ~= nil and b.stateDriver == "[combat] hide; show", "button hidden in combat by the game")

	-- 1. the weightstone first, standing
	local id, _, a = nextId()
	eq(id, DENSE, "weapon first")
	eq(a.macro, "/use item:12643\n/use 16", "applied to the main hand")
	b.scripts.PreClick(b)
	eq(b:GetAttribute("macrotext1"), a.macro, "macro set before the press")
	eq(b:GetAttribute("type1"), "macro", "left button uses it")
	b.scripts.PostClick(b)

	-- the game asks to replace the old enchant: the next press confirms
	StaticPopup2.which = "REPLACE_ENCHANT"; StaticPopup2:Show()
	id, _, a = nextId()
	check(a.kind == "confirm" and a.macro == "/click StaticPopup2Button1", "confirm the replacement")
	StaticPopup2:Hide()

	-- 2. the food once the stone is on
	WOW.state.weapon.mh = { left = 1800 * 1000, id = 1703 }
	WOW.Fire("UNIT_INVENTORY_CHANGED", "player"); WOW.Advance(1)
	id, _, a = nextId()
	eq(id, STEW, "then the food")
	eq(a.macro, "/use [@player] item:250068", "used on self")
	b.scripts.PreClick(b); b.scripts.PostClick(b)
	check(ns.Rebuff.Eating(), "eating")

	-- 3. while eating: the elixir, not the rum
	id = nextId()
	eq(id, MONGOOSE, "elixir while eating")
	WOW.state.auras[17538] = { expirationTime = WOW.now + 3600 }
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	local why
	id, why = nextId()
	check(id == nil and why == "waiting for food", "rum waits for the Well Fed buff: " .. tostring(why))

	-- 4. fed: the rum
	WOW.state.auras[1248398] = { expirationTime = WOW.now + 3600 }
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	eq(nextId(), RUM, "rum after the meal")
	WOW.state.auras[25804] = { expirationTime = WOW.now + 900 }
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	id, why = nextId()
	check(id == nil and why == "missing in bags", "the flask is not in the bags: " .. tostring(why))

	-- moving ends the meal
	ns.Rebuff.eatingUntil = WOW.now + 20
	WOW.Fire("PLAYER_STARTED_MOVING")
	check(not ns.Rebuff.Eating(), "moving stops eating")

	-- a buff close to its end is due again
	WOW.state.auras[17538] = { expirationTime = WOW.now + 120 }
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	eq(nextId(), MONGOOSE, "elixir under 5 minutes")

	-- never in combat
	WOW.state.combat = true
	id, why = nextId()
	check(id == nil and why == "combat", "nothing in combat")
	b:SetAttribute("macrotext1", "unchanged")
	b.scripts.PreClick(b)
	eq(b:GetAttribute("macrotext1"), "unchanged", "attributes untouched in combat")
	WOW.state.combat = false

	-- an item turned off is skipped
	p.items[1].off = true
	ns.Presets.Changed(); WOW.Advance(1)
	id, why = nextId()
	check(id ~= MONGOOSE, "turned off: skipped")

	-- move mode
	ns.Commands.Run("move")
	local m = ns.Rebuff.mover
	check(m:IsShown(), "/cons move shows the handle")
	m.scripts.OnDragStart(m); m.scripts.OnDragStop(m)
	check(ns.settings.rebuffPos ~= nil, "position saved")
	m.scripts.OnMouseUp(m, "RightButton")
	check(not m:IsShown(), "right-click: done")
	ns.Commands.Run("reset")
	check(ns.settings.rebuffPos == nil, "/cons reset")
	ns.Commands.Run("move")
	WOW.state.combat = true; WOW.Fire("PLAYER_REGEN_DISABLED")
	check(not m:IsShown(), "move mode ends in combat")
	WOW.state.combat = false

	-- option: hide the button
	ns.settings.rebuffShown = false
	ns.Rebuff.ApplyShown()
	check(not b:IsShown() and b.stateDriver == nil, "button hidden by the option")
end
