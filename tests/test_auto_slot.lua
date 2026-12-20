-- A weapon enchant on "auto": on each melee weapon in hand it goes on.
local SHARP, SOLID_SHARP, WEIGHT, OIL, RUM = 12404, 7964, 12643, 20750, 21151
local DEADLY, INSTANT = 20844, 8928
local E_SHARP, E_SOLID, E_WEIGHT = 1643, 483, 1703
local SWORD, MACE, TWOHANDER, SHIELD, BOW = 1, 2, 3, 4, 5
local KINDS = { [SWORD] = { 2, 7 }, [MACE] = { 2, 4 }, [TWOHANDER] = { 2, 8 }, [SHIELD] = { 4, 6 }, [BOW] = { 2, 2 } }
local worn = {}

function SETUP()
	GetInventoryItemID = function(_, slot) return worn[slot] end
	C_Item.GetItemInfoInstant = function(id)
		local k = KINDS[id]
		if k then return id, nil, nil, nil, nil, k[1], k[2] end
		return id
	end
end

local ns, p
local function Read() WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1) end
local function Wear(mh, oh)
	worn[16], worn[17] = mh, oh
	WOW.Fire("PLAYER_EQUIPMENT_CHANGED", 16); WOW.Advance(1)
end
local function On(mh, oh)
	WOW.state.weapon = { mh = mh and { left = 1800 * 1000, id = mh }, oh = oh and { left = 1800 * 1000, id = oh } }
	Read()
end
local function Preset(...)
	WOW.state.auras, WOW.state.bags = {}, {}
	p = ns.Presets.New("Auto")
	for _, it in ipairs({ ... }) do
		p.items[#p.items + 1] = { id = it[1], slot = it[2], want = 20 }
		WOW.state.bags[it[1]] = 5
	end
	ns.Presets.Force(p.id)
	WOW.Fire("BAG_UPDATE_DELAYED")
	On(nil, nil)
end
-- "id/hand" of the next use, and of the one after
local function Next()
	local a, why = ns.Rebuff.Next()
	return a and (a.id .. "/" .. tostring(a.row.entry.slot)), why, a
end
local function Lines()
	local out = {}
	for _, r in ipairs(ns.Tracker.Rows(p)) do out[#out + 1] = r.id .. "/" .. tostring(r.entry.slot) .. "/" .. r.state end
	return table.concat(out, " ")
end
local function Names()
	ns.TrackerUI.Refresh()
	local out = {}
	for _, r in ipairs(ns.TrackerUI.rows) do if r:IsShown() and r.data then out[#out + 1] = r.name.text:gsub("|c%x%x%x%x%x%x%x%x", "") end end
	return table.concat(out, ";")
end

function RUN()
	login()
	ns = ShConsums
	ns.settings.rebuffConfirmWorld = false
	ns.settings.placement = "float"
	ns.Look().onlyDue = false

	-- a two-handed weapon: the main hand only
	Wear(TWOHANDER)
	Preset({ SHARP, "auto" })
	eq(Lines(), SHARP .. "/mh/missing", "two-handed: one line, the main hand")
	check(not Names():find("MH "), "no mark with one hand")
	local id, why, action = Next()
	eq(action.macro, "/use item:12404\n/use 16", "on the main hand")
	On(E_SHARP)
	id, why = Next()
	check(id == nil and why == "done", "then nothing")

	-- two swords: both hands, one after the other; the count is the total
	Wear(SWORD, SWORD)
	On(nil, nil)
	eq(Lines(), SHARP .. "/mh/missing " .. SHARP .. "/oh/missing", "two swords: a line a hand")
	check(Names():find("MH ") and Names():find("OH "), "each says its hand: " .. Names())
	id, _, action = Next()
	eq(id, SHARP .. "/mh", "the main hand first")
	eq(ns.Rebuff.AfterNext(action), SHARP, "the off hand after it")
	On(E_SHARP)
	id, _, action = Next()
	eq(id, SHARP .. "/oh", "then the off hand")
	eq(action.macro, "/use item:12404\n/use 17", "on the off hand")
	On(E_SHARP, E_SHARP)
	eq(Next(), nil, "both on: nothing")
	local shop = ns.Presets.Shopping(p)
	check(#shop == 1 and shop[1].want == 20 and shop[1].need == 15, "the count to keep: the total")

	-- a mace and a sword, both kinds of stone: each on its weapon
	Wear(MACE, SWORD)
	Preset({ SHARP, "auto" }, { WEIGHT, "auto" })
	eq(Lines(), SHARP .. "/oh/missing " .. WEIGHT .. "/mh/missing", "each stone on its weapon")
	check(Names():find("MH ") and Names():find("OH "), "their hands said")
	check(next(ns.Presets.Conflicts(p)) == nil, "no conflict between them")
	eq(Next(), SHARP .. "/oh", "the preset's order")
	On(nil, E_SHARP)
	eq(Next(), WEIGHT .. "/mh", "then the mace")
	On(E_WEIGHT, E_SHARP)
	eq(Next(), nil, "both on")

	-- the weapon changed: lines and button follow
	On(nil, nil)
	Wear(TWOHANDER)
	eq(Lines(), SHARP .. "/mh/missing " .. WEIGHT .. "/auto/unfit", "a two-handed sword: the weightstone has no hand")
	eq(Next(), SHARP .. "/mh", "the sharpening stone, main hand")
	WOW.state.combat = true
	Wear(MACE)
	eq(Lines(), SHARP .. "/mh/missing " .. WEIGHT .. "/auto/unfit", "in combat: not read")
	WOW.state.combat = false
	WOW.Fire("PLAYER_REGEN_ENABLED"); WOW.Advance(1)
	eq(Next(), WEIGHT .. "/mh", "after the fight: the mace's")

	-- two stones for the same weapons: the preset's order, else the next one
	Wear(SWORD, SWORD)
	Preset({ SHARP, "auto" }, { SOLID_SHARP, "auto" })
	local conflicts = ns.Presets.Conflicts(p)
	check(conflicts[1] and conflicts[2], "they do not stack")
	eq(Next(), SHARP .. "/mh", "the highest")
	On(E_SHARP)
	eq(Next(), SHARP .. "/oh", "on both hands")
	WOW.state.bags[SHARP] = nil
	WOW.Fire("BAG_UPDATE_DELAYED"); WOW.Advance(1)
	eq(Next(), SOLID_SHARP .. "/oh", "none left: the next one on the other hand")
	On(E_SHARP, E_SOLID)
	id, why = Next()
	check(id == nil and why == "done", "a different one on each hand: both covered: " .. tostring(why))
	-- one fixed on the off hand, the other auto
	Preset({ SOLID_SHARP, "oh" }, { SHARP, "auto" })
	check(ns.Presets.Conflicts(p)[1], "auto meets a fixed hand")
	On(nil, E_SOLID)
	eq(Next(), SHARP .. "/mh", "the hand the fixed one left")
	On(E_SHARP, E_SOLID)
	eq(Next(), nil, "the off hand not done again")

	-- older presets: their hand kept, none meaning the main hand
	Wear(TWOHANDER)
	Preset({ SHARP, "oh" })
	ns.InitDB()
	eq(p.items[1].slot, "oh", "an older preset's off hand kept")
	eq(Lines(), SHARP .. "/oh/unfit", "the off hand still, not moved")
	eq(Next(), nil, "not offered")
	Wear(SWORD, SWORD)
	eq(Next(), SHARP .. "/oh", "two swords: the off hand only")
	On(nil, E_SHARP)
	eq(Next(), nil, "not the main hand")
	Preset({ SHARP })
	eq(Lines(), SHARP .. "/nil/missing", "no hand: one line")
	eq(select(3, Next()).macro, "/use item:12404\n/use 16", "the main hand")

	-- a set hand each: said too, on the icons when compact
	local function Corners()
		ns.TrackerUI.Refresh()
		local out = {}
		for _, r in ipairs(ns.TrackerUI.rows) do if r:IsShown() and r.data then out[#out + 1] = r.slot:IsShown() and r.slot.text or "-" end end
		return table.concat(out, " ")
	end
	Preset({ SHARP, "mh" }, { SHARP, "oh" })
	local names = Names()
	check(names:find("MH ") and names:find("OH "), "the same stone, an entry a hand: " .. names)
	check(not p.items[1].mark and not p.items[2].mark, "nothing written in the preset")
	eq(Corners(), "- -", "a list: not on the icon")
	ns.Look().compact = true
	eq(Corners(), "MH OH", "compact: on the icon")
	Preset({ SHARP, "auto" }, { RUM })
	eq(Corners(), "MH OH -", "on auto too, the weapon's only")
	Wear(TWOHANDER)
	eq(Corners(), "- -", "one hand: none")
	ns.Look().compact = false
	Wear(SWORD, SWORD)
	Preset({ SHARP, "mh" })
	check(not Names():find("MH "), "one entry for one hand: not said")

	-- a stone on a hand: its line only, the others of that hand back with it gone
	Preset({ SHARP, "auto" }, { SOLID_SHARP, "auto" })
	local function Count() local n = 0; for _ in (Names() .. ";"):gmatch("[^;]+;") do n = n + 1 end return n end
	eq(Count(), 4, "none on: every choice")
	On(E_SOLID)
	local hands = Names()
	eq(Count(), 3, "one on the main hand: its line, the off hand's two: " .. hands)
	eq(select(2, hands:gsub("MH ", "")), 1, "the main hand once")
	check(hands:find("MH " .. ns.Catalog.Name(SOLID_SHARP), 1, true), "the one on it")
	On(E_SHARP, E_SOLID)
	eq(Count(), 2, "both on: a line a hand")
	p.items[1].light = true
	ns.Presets.ToggleLight(p); WOW.Advance(1)
	check(Names():find("OH " .. ns.Catalog.Name(SOLID_SHARP), 1, true), "light mode, covered by one out of the list: its line stays")
	ns.Presets.ToggleLight(p)
	WOW.state.bags[SOLID_SHARP] = nil; On(E_SHARP)
	WOW.Fire("BAG_UPDATE_DELAYED"); WOW.Advance(1)
	eq(Count(), 3, "the covered one none left, the off hand's out of stock: " .. Names())

	-- light mode: a stone left out, both its hands in the tooltip
	Preset({ SHARP, "auto" }, { RUM })
	p.items[2].light = true
	On(E_SHARP)
	ns.Presets.ToggleLight(p); WOW.Advance(1)
	check(Names():find("1 not in light mode"), "counted once: " .. Names())
	local both, AddDoubleLine = {}, GameTooltip.AddDoubleLine
	GameTooltip.AddDoubleLine = function(_, l, r) both[#both + 1] = l .. "=" .. r end
	for _, r in ipairs(ns.TrackerUI.rows) do if r:IsShown() and r.data and r.data.others then r.scripts.OnEnter(r) end end
	GameTooltip.AddDoubleLine = AddDoubleLine
	check(#both == 2 and both[1]:find("MH|r=.*:") and both[2]:find("OH|r=.*x5"), "the main hand's time, the off hand's count: " .. table.concat(both, " / "))
	ns.Presets.ToggleLight(p)

	-- no weapon it goes on
	local tip
	local add = GameTooltip.AddLine
	local function Tip()
		ns.TrackerUI.Refresh()
		tip = {}
		GameTooltip.AddLine = function(_, text) tip[#tip + 1] = tostring(text) end
		for _, r in ipairs(ns.TrackerUI.rows) do if r:IsShown() and r.data then r.scripts.OnEnter(r) end end
		GameTooltip.AddLine = add
		return table.concat(tip, "|")
	end
	-- the count in red when it does not do the hands due
	local function Counts(bags)
		WOW.state.bags[SHARP] = bags
		WOW.Fire("BAG_UPDATE_DELAYED"); WOW.Advance(1)
		local out, text = {}, Tip()
		for _, r in ipairs(ns.TrackerUI.rows) do
			if r:IsShown() and r.data then out[#out + 1] = r.right.text:find("ff4040") and "red" or r.right.text:find("x%d") and "grey" or "time" end
		end
		return table.concat(out, " "), text:find("Not enough for both hands") ~= nil
	end
	Preset({ SHARP, "auto" })
	WOW.shift = true -- the full tooltip
	local colors, said = Counts(1)
	WOW.shift = false
	check(colors == "red red" and said, "one for two hands: " .. colors)
	colors, said = Counts(2)
	check(colors == "grey grey" and not said, "two: " .. colors)
	On(E_SHARP)
	colors, said = Counts(1)
	check(colors == "time grey" and not said, "one hand left to do, one stone: " .. colors)
	Wear(MACE, SHIELD)
	Preset({ SHARP, "auto" })
	eq(Lines(), SHARP .. "/auto/unfit", "a mace and a shield: one greyed line")
	eq(Next(), nil, "never offered")
	check(Tip():find("Does not go on the weapons in hand"), "why: " .. Tip())
	Wear(nil, SHIELD)
	check(Tip():find("No melee weapon in hand"), "no weapon: " .. Tip())
	Preset({ OIL, "auto" })
	Wear(SWORD, SHIELD)
	eq(Lines(), OIL .. "/mh/missing", "an oil with a shield: the main hand")
	Wear(BOW)
	eq(Lines(), OIL .. "/auto/unfit", "not on a bow")

	-- added: auto for a stone and an oil, a hand each for the poisons
	p = ns.Presets.New("Added")
	eq(ns.Presets.AddItem(p, SHARP).slot, "auto", "a stone")
	eq(ns.Presets.AddItem(p, OIL).slot, "auto", "an oil")
	eq(ns.Presets.AddItem(p, RUM).slot, nil, "a rum: no hand")
	eq(ns.Presets.AddItem(p, DEADLY).slot, "mh", "a poison: the main hand")
	eq(ns.Presets.AddItem(p, INSTANT).slot, "oh", "the second: the off hand")
	ns.ConfigUI.ReplaceItem(p, 3, WEIGHT)
	eq(p.items[3].slot, "auto", "a stone in place of a rum")
	p.items[1].slot = "oh"
	ns.ConfigUI.ReplaceItem(p, 1, SOLID_SHARP)
	eq(p.items[1].slot, "oh", "a stone in place of a stone: its hand kept")

	-- shared: auto kept
	local line = ns.Share.Encode(p)
	local data = assert(ns.Share.Decode(line))
	eq(data.items[2].slot, "auto", "auto shared")
	eq(data.items[1].slot, "oh", "the off hand too")

	-- the editor: the three choices
	ns.ConfigUI.Show()
	ns.ConfigUI.selected = p.id
	ns.ConfigUI.Refresh()
	local row = ns.ConfigUI.itemRows[2]
	check(row.info.text:find("Auto"), "the editor's line: " .. tostring(row.info.text))
	row.hover.scripts.OnMouseUp(row.hover, "RightButton")
	check(WOW.MenuEntry("Auto").isSelected() and not WOW.MenuEntry("Main hand").isSelected(), "its menu: auto chosen")
	WOW.MenuClick("Off hand"); eq(p.items[2].slot, "oh", "off hand")
	WOW.MenuClick("Main hand"); eq(p.items[2].slot, "mh", "main hand")
	WOW.MenuClick("Auto"); eq(p.items[2].slot, "auto", "auto again")
end
