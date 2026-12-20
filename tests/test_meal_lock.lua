-- Food and drinks are never used twice: not before the aura of the one just
-- pressed, nor while eating or drinking anything.
local STEW, TEA, CHILI, RUM, SCROLL, MONGOOSE = 250068, 249870, 12217, 21151, 10310, 13452
local STEW_USE, TEA_USE, OTHER_USE = 900001, 900002, 900003

function SETUP()
	for _, id in ipairs({ STEW, TEA, CHILI, RUM, SCROLL, MONGOOSE }) do WOW.state.bags[id] = 5 end
	WOW.items[STEW] = { name = "Savory Turtle Stew", spell = "Food", spellID = STEW_USE }
	WOW.items[TEA] = { name = "Sage's Tea", spell = "Drink", spellID = TEA_USE }
end

local function auras(list)
	WOW.state.auras = list or {}
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
end

-- one press of the button: the item used, or nil
local function press()
	local b = ShConsumsRebuffButton
	b.scripts.PreClick(b)
	local macro = b:GetAttribute("type1") and b:GetAttribute("macrotext1")
	b.scripts.PostClick(b)
	return macro and tonumber(macro:match("item:(%d+)")) or nil
end

function RUN()
	login()
	local ns = ShConsums
	ns.Look().onlyDue = false
	ns.settings.rebuffConfirmWorld = false
	local p = ns.Presets.New("Raid")
	local function reset() ns.Rebuff.mealLock = nil; auras() end
	local function preset(...)
		while #p.items > 0 do ns.Presets.RemoveItem(p, #p.items) end
		for _, id in ipairs({ ... }) do ns.Presets.AddItem(p, id) end
		ns.Presets.Changed()
		reset()
	end
	local function aura(name, seconds)
		return { expirationTime = WOW.now + (seconds or 30), duration = seconds or 30, name = name }
	end

	-- two presses before the aura
	preset(STEW)
	eq(press(), STEW, "the food")
	eq(press(), nil, "a second press at once eats nothing")
	WOW.Advance(5)
	eq(press(), nil, "nor 5 s later, the aura still not there")
	WOW.Advance(3.5)
	eq(press(), STEW, "no sign of it after 8 s: offered again")

	-- the aura comes late, then the meal is cut short
	reset()
	eq(press(), STEW, "the food")
	WOW.Advance(3)
	auras({ [STEW_USE] = aura("Food") })
	check(not ns.Rebuff.MealLocked() and ns.Rebuff.Eating(), "the aura takes over from the lock")
	eq(press(), nil, "eating: nothing")
	auras()
	eq(press(), STEW, "the meal cut short: the food again")

	-- clear failures, and what is not one
	reset(); press()
	WOW.Fire("UNIT_SPELLCAST_FAILED", "player", "guid", OTHER_USE)
	eq(press(), nil, "another spell failed: still waiting")
	WOW.Fire("UI_ERROR_MESSAGE", 50, "Item is not ready yet")
	eq(press(), nil, "an unrelated error: still waiting")
	WOW.Fire("UNIT_SPELLCAST_FAILED", "player", "guid", STEW_USE)
	eq(press(), STEW, "its own use failed: offered again")
	WOW.state.bags[STEW] = 4
	WOW.Fire("BAG_UPDATE_DELAYED"); WOW.Advance(0.5)
	WOW.Fire("UNIT_SPELLCAST_FAILED", "player", "guid", STEW_USE)
	eq(press(), nil, "one already left the bags: still waiting")
	WOW.Fire("PLAYER_STARTED_MOVING")
	eq(press(), STEW, "moved: offered again")
	WOW.state.combat = true
	WOW.Fire("PLAYER_REGEN_DISABLED")
	eq(ns.Rebuff.Next(), nil, "nothing in combat")
	WOW.state.combat = false
	WOW.Fire("PLAYER_REGEN_ENABLED")
	eq(press(), STEW, "after a fight: offered again")

	-- what goes with a meal is still offered
	preset(STEW, MONGOOSE)
	eq(press(), STEW, "the food")
	eq(press(), MONGOOSE, "the elixir while the aura is on its way")
	check(ns.Rebuff.MealLocked(), "the elixir leaves the lock")

	-- the healer's tea during another drink
	preset(TEA, SCROLL, MONGOOSE)
	local SCROLL_BUFF, ELIXIR_BUFF = ns.Catalog.Get(SCROLL).b, ns.Catalog.Get(MONGOOSE).b
	-- the scroll and the elixir on, plus what is given
	local function buffed(extra)
		local list = extra or {}
		list[SCROLL_BUFF], list[ELIXIR_BUFF] = aura(nil, 3600), aura(nil, 3600)
		return list
	end
	for _, name in ipairs({ "Drink", "Boisson", "Food & Drink", "Nourriture et boisson", "Food" }) do
		auras({ [430] = aura(name) })
		eq(press(), MONGOOSE, name .. ": only the elixir")
		auras(buffed({ [430] = aura(name) }))
		eq(press(), nil, name .. ": no tea")
	end
	auras(buffed({ [430] = aura("Drink") }))
	local label = ShConsumsRebuffButton.label.text or ""
	check(ShConsumsRebuff:IsShown() and label:find("drinking"), "the button says so: " .. label)
	local cd = ShConsumsRebuffButton.cooldown.cd
	check(cd and cd[1] == ns.Tracker.snapshot.eatingSince and cd[2] == 10, "any drink, its aura does not tell which: swept 10 s")
	auras(buffed())
	eq((ns.Rebuff.Next() or {}).id, TEA, "the drink over: the tea")
	-- a drink begun right before the press, not in the snapshot yet
	WOW.state.auras[430] = aura("Drink")
	eq(press(), nil, "a drink just begun: read at the press")
	-- the tea itself
	auras(buffed())
	eq(press(), TEA, "the tea")
	eq(press(), nil, "not twice")
	auras(buffed({ [TEA_USE] = aura("Drink") }))
	check(ns.Tracker.snapshot.drinking and not ns.Tracker.snapshot.eating, "the tea is a drink")
	check(ns.Tracker.snapshot.eatingSince, "its start known: its buff is waited for")

	-- the chili, and a rum: not twice either
	preset(CHILI)
	eq(press(), CHILI, "the chili")
	eq(press(), nil, "the chili not twice")
	preset(RUM, STEW, SCROLL)
	eq(press(), RUM, "the rum")
	eq(press(), SCROLL, "the scroll right after the rum: no meal to cancel")
	auras({ [SCROLL_BUFF] = aura(nil, 3600) })
	eq(press(), nil, "the rum not twice, nor the food yet")
	auras({ [SCROLL_BUFF] = aura(nil, 3600), [ns.Catalog.Get(RUM).b] = aura(nil, 900) })
	eq(press(), STEW, "the rum's buff on: the food")

	-- a line of the tracker: its press is two clicks, down then up
	preset(STEW)
	CharacterFrame:Show()
	ns.TrackerUI.Refresh()
	local rc
	for i, r in ipairs(ns.TrackerUI.rows) do
		if r:IsShown() and r.data and r.data.id == STEW then rc = CreateFrame("Button"); rc.index = i end
	end
	check(rc ~= nil, "the food's line")
	local function click()
		local used
		for _, down in ipairs({ true, false }) do
			ns.RowClicks.PreClick(rc, "LeftButton", down)
			used = rc:GetAttribute("type1") -- the game acts on the up (by default)
			ns.RowClicks.PostClick(rc)
		end
		return used
	end
	eq(click(), "macro", "a click on the line eats")
	eq(click(), nil, "the next click does not")
	eq(press(), nil, "nor the button")
	reset()
	WOW.state.auras[430] = aura("Drink")
	eq(click(), nil, "nor the line while drinking")
end
