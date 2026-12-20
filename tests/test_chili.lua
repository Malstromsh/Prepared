-- Dragonbreath Chili: any food eaten removes its buff (the game counts it
-- as food), so the rebuff button uses it after the meal, never before.
local STEW, CHILI, SCROLL = 250068, 12217, 10310

function SETUP()
	for _, id in ipairs({ STEW, CHILI, SCROLL }) do WOW.state.bags[id] = 5 end
end

function RUN()
	login()
	local ns = ShConsums
	ns.Look().onlyDue = false
	ns.settings.rebuffConfirmWorld = false
	local p = ns.Presets.New("Raid")
	for _, id in ipairs({ CHILI, STEW, SCROLL }) do ns.Presets.AddItem(p, id) end
	ns.Presets.Changed(); WOW.Advance(1)
	local order = {}
	for _, step in ipairs(ns.Rebuff.Plan(p)) do order[#order + 1] = step.row.id end
	eq(table.concat(order, " "), SCROLL .. " " .. STEW .. " " .. CHILI, "the scroll, the food, then the chili")
	-- while eating: the chili waits
	WOW.state.auras[ns.Catalog.Get(SCROLL).b] = { expirationTime = WOW.now + 1800 }
	WOW.state.auras[433] = { expirationTime = WOW.now + 30, duration = 30, name = "Food" }
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	local a, why = ns.Rebuff.Next()
	check(a == nil and why == "eating", "eating: the chili waits for the end of the meal")
	-- fed, the meal over: the chili
	WOW.state.auras[433] = nil
	WOW.state.auras[ns.Catalog.Get(STEW).b] = { expirationTime = WOW.now + 3600, duration = 3600 }
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	a = ns.Rebuff.Next()
	eq(a and a.id, CHILI, "after the meal: the chili")
	eq(ns.Rebuff.PhaseText(a.phase), "after the meal (eating removes it)", "it says why")

	-- the chili on, the food due again: the meal is the player's choice
	WOW.state.auras[ns.Catalog.Get(CHILI).b] = { expirationTime = WOW.now + 600, duration = 600 }
	WOW.state.auras[ns.Catalog.Get(STEW).b] = nil
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	local held
	a, why, held = ns.Rebuff.Next()
	check(a == nil and why == "chili" and held and held.id == STEW, "the button does not eat: " .. tostring(why))
	check(ShConsumsRebuff:IsShown() and ShConsumsRebuffButton.label.text:find("chili"), "shown greyed, saying why")
	ShConsumsRebuffButton.scripts.PreClick(ShConsumsRebuffButton, "LeftButton", false)
	eq(ShConsumsRebuffButton:GetAttribute("type1"), nil, "a press eats nothing")
	-- nor a click on the food's line in the tracker
	local rc
	for i, r in ipairs(ns.TrackerUI.rows) do
		if r:IsShown() and r.data and r.data.id == STEW then rc = CreateFrame("Button"); rc.index = i end
	end
	check(rc ~= nil, "the food's line")
	if rc then
		ns.RowClicks.PreClick(rc, "LeftButton", false)
		eq(rc:GetAttribute("type1"), nil, "its click eats nothing")
	end
	-- the chili gone: the food again
	WOW.state.auras[ns.Catalog.Get(CHILI).b] = nil
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	eq((ns.Rebuff.Next() or {}).id, STEW, "no chili: the food")
	if rc then
		ns.RowClicks.PreClick(rc, "LeftButton", false)
		eq(rc:GetAttribute("type1"), "macro", "and its line's click eats")
	end
end
