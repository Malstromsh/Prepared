-- A food and a drink are not the same: a food (a meal's aura) removes
-- Dragonbreath Chili, a drink (Sage's Tea, a mage's water) does not. Nothing
-- that would cut either short is offered before its end.
local STEW, TEA, SMOOTHIE, CHILI, SCROLL, JUJU = 250068, 249870, 249876, 12217, 10310, 12451
local STEW_USE, TEA_USE, WATER = 900001, 900002, 430

function SETUP()
	for _, id in ipairs({ STEW, TEA, CHILI, SCROLL, JUJU }) do WOW.state.bags[id] = 5 end
	WOW.state.bags[12384] = 1 -- the Cache of Mau'ari, for the Juju
	WOW.items[STEW] = { name = "Savory Turtle Stew", spell = "Food", spellID = STEW_USE }
	WOW.items[TEA] = { name = "Sage's Tea", spell = "Drink", spellID = TEA_USE }
end

function RUN()
	login()
	local ns = ShConsums
	ns.settings.rebuffConfirmWorld = false
	ns.Look().rebuffPreview = true
	local b, frame = ShConsumsRebuffButton, ShConsumsRebuff
	local p = ns.Presets.New("Raid")

	local function aura(name, seconds)
		return { expirationTime = WOW.now + (seconds or 30), duration = seconds or 30, name = name }
	end
	local function auras(list)
		WOW.state.auras = list or {}
		WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	end
	local function preset(...)
		while #p.items > 0 do ns.Presets.RemoveItem(p, #p.items) end
		for _, id in ipairs({ ... }) do ns.Presets.AddItem(p, id) end
		ns.Presets.Changed()
		ns.Rebuff.mealLock = nil
		auras()
	end
	local function moving(on)
		WOW.state.speed = on and 7 or 0
		WOW.Fire(on and "PLAYER_STARTED_MOVING" or "PLAYER_STOPPED_MOVING"); WOW.Advance(1)
	end
	local function press()
		b.scripts.PreClick(b)
		local macro = b:GetAttribute("type1") and b:GetAttribute("macrotext1")
		b.scripts.PostClick(b)
		return macro and tonumber(macro:match("item:(%d+)")) or nil
	end
	local function nextId() return (ns.Rebuff.Next() or {}).id end
	local function buff(id) return ns.Catalog.Get(id).b end
	local function icon(id) return ns.Catalog.Icon(id) end
	-- the button's tooltip, as one text
	local function tooltip()
		local lines, addLine, setText = {}, GameTooltip.AddLine, GameTooltip.SetText
		GameTooltip.AddLine = function(_, text) lines[#lines + 1] = tostring(text) end
		GameTooltip.SetText = GameTooltip.AddLine
		b.scripts.OnEnter(b)
		GameTooltip.AddLine, GameTooltip.SetText = addLine, setText
		return table.concat(lines, "\n")
	end
	local function has(text, part, what) check((text or ""):find(part, 1, true), what .. ": " .. tostring(text)) end

	-- which is which
	check(ns.Tracker.IsDrink(TEA), "the tea: a drink, by its use spell")
	check(not ns.Tracker.IsDrink(STEW), "the stew: a food")
	check(ns.Tracker.IsDrink(SMOOTHIE), "a smoothie the game says nothing of: the catalog's list")
	WOW.items[TEA].spell = "Food & Drink"
	check(not ns.Tracker.IsDrink(TEA), "food and drink at once: a food")
	WOW.items[TEA].spell = "Drink"

	-- on the move, the food still to eat: not the chili
	preset(CHILI, STEW)
	moving(true)
	local a, why, held, late = ns.Rebuff.Next()
	check(a == nil and why == "moving", "on the move: nothing to use, " .. tostring(why))
	eq(held and held.id, STEW, "the food waits for a stop")
	eq(late and late.id, CHILI, "the chili waits for the meal")
	eq(press(), nil, "a press uses nothing")
	has(b.label.text, "stop", "the label")
	check(frame.preview:IsShown(), "the chili in the small icon")
	has(tooltip(), "Dragonbreath Chili: after the meal", "the tooltip says why")
	-- none in the bags: nothing to wait for
	WOW.state.bags[STEW] = 0
	WOW.Fire("BAG_UPDATE_DELAYED"); WOW.Advance(0.5)
	eq(nextId(), CHILI, "no food in the bags: the chili")
	WOW.state.bags[STEW] = 5
	WOW.Fire("BAG_UPDATE_DELAYED"); WOW.Advance(0.5)
	-- the chili about to fade: renewed, it would keep the food out
	auras({ [buff(CHILI)] = { expirationTime = WOW.now + 30, duration = 600 } })
	a, why = ns.Rebuff.Next()
	check(a == nil and why == "chili", "the chili fading, the food due: not renewed, " .. tostring(why))
	moving(false)

	-- Well Fed during the meal: what would cut the meal short waits for its end
	preset(CHILI, STEW, SCROLL, JUJU)
	local fed = { [STEW_USE] = aura("Food"), [buff(STEW)] = aura("Well Fed", 3600) }
	auras(fed)
	a, why, held = ns.Rebuff.Next()
	check(a == nil and why == "eating", "fed, still eating: waiting, " .. tostring(why))
	check(held and held.id ~= STEW, "what comes next is shown, not the meal")
	eq(press(), nil, "fed, still eating: a press uses nothing")
	has(b.label.text, "eating", "the label")
	fed[STEW_USE] = nil
	for _, id in ipairs({ SCROLL, JUJU }) do fed[buff(id)] = aura(nil, 3600) end
	auras(fed)
	eq(nextId(), CHILI, "the meal over: the chili")

	-- the meal and the chili only: the chili shown, greyed
	preset(CHILI, STEW)
	auras({ [STEW_USE] = aura("Food") })
	_, why, held = ns.Rebuff.Next()
	check(why == "eating" and held and held.id == CHILI, "eating: the chili is what waits")
	has(tooltip(), "Waits for the end of the current meal.", "the tooltip")

	-- the chili with only a drink: no need to wait for it, but not during it
	preset(CHILI, TEA)
	moving(true)
	eq(nextId(), CHILI, "only the tea to drink: the chili on the move")
	moving(false)
	auras({ [buff(CHILI)] = aura(nil, 600) })
	eq(nextId(), TEA, "the chili on: the tea all the same")
	has(tooltip(), "drink (sit and drink)", "the tea's step")
	auras({ [TEA_USE] = aura("Drink") })
	_, why, held = ns.Rebuff.Next()
	check(why == "eating" and held and held.id == CHILI, "drinking: the chili would cancel it")
	eq(press(), nil, "drinking: a press uses nothing")
	has(b.label.text, "drinking", "the label")
	auras({ [buff(TEA)] = aura("Well Fed", 3600) })
	eq(nextId(), CHILI, "the drink over: the chili")

	-- the tea during a mage's water
	preset(TEA)
	auras({ [WATER] = aura("Drink") })
	_, why, held = ns.Rebuff.Next()
	check(why == "eating" and held and held.id == TEA, "a mage's water: the tea waits")
	check(b.icon.texture == icon(TEA) and b.icon.desaturated, "its icon, greyed")
	has(b.label.text, "drinking", "the label")
	local tip = tooltip()
	has(tip, "Sage's Tea", "the tooltip names it")
	has(tip, "Waits for the end of the current drink.", "and says why")
	-- the tea itself, from the press
	auras()
	eq(press(), TEA, "the tea")
	WOW.Advance(1)
	has(b.label.text, "drinking", "pressed: drinking, not eating")
	has(tooltip(), "In progress", "the tea is what is drunk")
	-- its aura under a name of its own: still a drink
	auras({ [TEA_USE] = aura("Sage's Tea") })
	check(ns.Tracker.snapshot.drinking and not ns.Tracker.snapshot.eating, "its aura, whatever its name: a drink")

	-- a meal and a drink at once: the end of both
	preset(STEW, SCROLL)
	local both = { [STEW_USE] = aura("Food"), [WATER] = aura("Drink") }
	auras(both)
	eq(nextId(), nil, "eating and drinking: waiting")
	both[STEW_USE], both[buff(STEW)] = nil, aura("Well Fed", 3600)
	auras(both)
	eq(nextId(), nil, "the meal over, still drinking: waiting")
	has(b.label.text, "drinking", "the label")
	both[WATER] = nil
	auras(both)
	eq(nextId(), SCROLL, "both over: the scroll")
end
