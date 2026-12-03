-- The one-button rebuff: order, bags, meal, weapon confirmation, combat.
local DENSE, STEW, MONGOOSE, TITANS, RUM, SCROLL = 12643, 250068, 13452, 13510, 21151, 10310

function SETUP()
	for _, id in ipairs({ DENSE, STEW, MONGOOSE, RUM, SCROLL }) do WOW.state.bags[id] = 5 end
end

local function nextId()
	local a, why = ShConsums.Rebuff.Next()
	return a and a.id, why, a
end

function RUN()
	login()
	local ns = ShConsums
	local p = ns.Presets.New("Raid")
	for _, id in ipairs({ MONGOOSE, RUM, STEW, TITANS, DENSE, SCROLL }) do ns.Presets.AddItem(p, id) end
	ns.Presets.Changed()
	local b = ShConsumsRebuffButton
	local frame = ShConsumsRebuff
	check(b ~= nil and frame.stateDriver == "[combat] 1; 0", "hidden in combat by the game")
	check(frame:GetAttribute("_onstate-combat"):find("Hide"), "secure snippet hides it")
	WOW.Advance(1)
	check(frame:IsShown(), "shown: something is due")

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

	check(frame:IsShown() and b.label.text:find("eating"), "shown while eating")

	-- 4. fed: the rum, then the scroll (both would cancel the meal)
	WOW.state.auras[1248398] = { expirationTime = WOW.now + 3600 }
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	eq(nextId(), RUM, "rum after the meal")
	WOW.state.auras[25804] = { expirationTime = WOW.now + 900 }
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	eq(nextId(), SCROLL, "scroll after the meal")
	WOW.state.auras[ns.Catalog.Get(SCROLL).b] = { expirationTime = WOW.now + 1800 }
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	id, why = nextId()
	check(id == nil and why == "missing in bags", "the flask is not in the bags: " .. tostring(why))
	check(not frame:IsShown(), "nothing to press: hidden")

	-- moving ends the meal
	ns.Rebuff.eatingUntil = WOW.now + 20
	WOW.Fire("PLAYER_STARTED_MOVING")
	check(not ns.Rebuff.Eating(), "moving stops eating")

	-- a buff close to its end is due again
	WOW.state.auras[17538] = { expirationTime = WOW.now + 120 }
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	eq(nextId(), MONGOOSE, "elixir under 5 minutes")
	check(frame:IsShown(), "shown again")
	-- the elixir cooldown shows on the icon
	WOW.cooldowns = { [MONGOOSE] = { WOW.now, 3 } }
	WOW.Fire("BAG_UPDATE_COOLDOWN"); WOW.Advance(0.5)
	check(b.cooldown and b.cooldown.cd and b.cooldown.cd[2] == 3, "cooldown on the button")
	WOW.cooldowns = nil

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

	p.items[1].off = nil -- the elixir is due again
	ns.Presets.Changed(); WOW.Advance(1)
	-- header: X hides it, /cons button brings it back
	frame.header.close:Click()
	check(not frame:IsShown() and ns.settings.rebuffShown == false, "X hides it")
	ns.Commands.Run("button")
	check(ns.settings.rebuffShown and frame:IsShown(), "/cons button brings it back")
	frame.header.scripts.OnDragStart(frame.header); frame.header.scripts.OnDragStop(frame.header)
	check(ns.settings.rebuffPos ~= nil, "dragged by its header")
	ns.Commands.Run("reset")
	check(ns.settings.rebuffPos == nil, "/cons reset")

	-- docked: only with the character sheet
	ns.settings.rebuffPlacement = "sheet"
	ShConsumsTracker.GetLeft = function() return 500 end
	ShConsumsTracker.GetBottom = function() return 300 end
	CharacterFrame:Hide(); ns.Rebuff.Refresh()
	check(not frame:IsShown(), "docked: hidden without the sheet")
	CharacterFrame:Show(); WOW.Advance(0.5)
	check(frame:IsShown(), "docked: shown with the sheet")
	ns.settings.rebuffPlacement = "free"

	-- /sc alias
	eq(SLASH_SHCONSUMS4, "/sc", "/sc alias")

	-- option: hide the button
	ns.settings.rebuffShown = false
	ns.Rebuff.Refresh()
	check(not frame:IsShown(), "hidden by the option")
end
