-- Consumables that do not stack are one or the other (two flasks, two stones
-- for one hand), and a stone goes only on the weapons it is made for.
local SUPREME, TITANS, WISDOM = 13512, 13510, 13511
local SHARP, WEIGHT, SOLID_SHARP, ELEMENTAL, OIL = 12404, 12643, 7964, 18262, 20749
local POISON = 20844
local UNKNOWN, MUTE, LATE = 99001, 99002, 99003 -- stones the table does not know
local E_SHARP, E_WEIGHT, E_OIL = 1643, 1703, 2628

local SWORD, MACE, POLEARM, SHIELD, FIST, BOW, FISHING, TWOHANDER, ORB = 1, 2, 3, 4, 5, 6, 7, 8, 9
local KINDS = { [SWORD] = { 2, 7 }, [MACE] = { 2, 4 }, [POLEARM] = { 2, 6 }, [SHIELD] = { 4, 6 }, [FIST] = { 2, 13 },
	[BOW] = { 2, 2 }, [FISHING] = { 2, 20 }, [TWOHANDER] = { 2, 8 }, [ORB] = { 4, 0 } }
local worn, reads = {}, {}
local lateLines = {}

function SETUP()
	GetInventoryItemID = function(_, slot) return worn[slot] end
	C_Item.GetItemInfoInstant = function(id)
		local k = KINDS[id]
		if k then return id, nil, nil, nil, nil, k[1], k[2] end
		return id
	end
	C_TooltipInfo = { GetItemByID = function(id)
		reads[id] = (reads[id] or 0) + 1
		if id == UNKNOWN then
			return { lines = { { leftText = "Odd Stone" }, { leftText = "Use: Increase sharp weapon damage by 9 for 30 minutes." } } }
		elseif id == MUTE then
			return { lines = { { leftText = "Sharpening Thing" }, { leftText = "Use: Makes it shine." } } }
		elseif id == LATE then
			return { lines = lateLines }
		end
		return { lines = { { leftText = "Item " .. id } } }
	end }
	worn[16] = SWORD
end

local ns, p
local function Read() WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1) end
local function Wear(mh, oh)
	worn[16], worn[17] = mh, oh
	WOW.Fire("PLAYER_EQUIPMENT_CHANGED", 16); WOW.Advance(1)
end
-- a new preset, forced: { id, slot }; one of each in the bags
local function Preset(...)
	WOW.state.auras, WOW.state.weapon, WOW.state.bags = {}, {}, {}
	p = ns.Presets.New("Or")
	for _, it in ipairs({ ... }) do
		p.items[#p.items + 1] = { id = it[1], slot = it[2], want = 2 }
		WOW.state.bags[it[1]] = 1
	end
	ns.Presets.Force(p.id)
	WOW.Fire("BAG_UPDATE_DELAYED"); Read()
end
local function Next() local a, why = ns.Rebuff.Next(); return a and a.id, why, a end
local function Row(i) return ns.Tracker.Rows(p)[i] end

function RUN()
	login()
	ns = ShConsums
	ns.settings.rebuffConfirmWorld = false
	ns.settings.placement = "float"
	ns.Look().onlyDue = false

	-- two flasks: the highest first, the other covered once it is on
	Preset({ SUPREME }, { TITANS })
	local id, _, action = Next()
	eq(id, SUPREME, "two flasks: the highest")
	eq(ns.Rebuff.AfterNext(action), nil, "the other flask is not what comes after")
	local b = ns.Catalog.Get(SUPREME).b
	WOW.state.auras[b] = { expirationTime = WOW.now + 7200, duration = 7200 }
	Read()
	eq(Row(1).state, "active", "Supreme Power on")
	eq(Row(2).state, "active", "Titans covered")
	eq(Row(2).via, SUPREME, "by Supreme Power")
	local why
	id, why = Next()
	check(id == nil and why == "done", "nothing to use: " .. tostring(id) .. " " .. tostring(why))
	WOW.state.auras[b] = { expirationTime = WOW.now + 60, duration = 7200 }
	Read()
	eq(Next(), SUPREME, "about to fade: the highest again")
	-- a flask that is not in the preset covers them too, as the rums do
	WOW.state.auras = { [ns.Catalog.Get(WISDOM).b] = { expirationTime = WOW.now + 7200, duration = 7200 } }
	Read()
	eq(Row(1).via, WISDOM, "another flask on: covered")
	eq(Next(), nil, "not overwritten")

	-- the highest not in the bags: the next one
	Preset({ SUPREME }, { TITANS })
	WOW.state.bags[SUPREME] = nil
	WOW.Fire("BAG_UPDATE_DELAYED"); WOW.Advance(1)
	eq(Next(), TITANS, "the highest not in the bags: the next")
	WOW.state.auras[ns.Catalog.Get(TITANS).b] = { expirationTime = WOW.now + 7200, duration = 7200 }
	Read()
	eq(Row(1).via, TITANS, "Supreme Power covered by Titans")
	id, why = Next()
	check(id == nil and why == "done", "nothing missing: " .. tostring(why))

	-- two stones for the same hand
	Preset({ SHARP, "mh" }, { SOLID_SHARP, "mh" })
	eq(Next(), SHARP, "two stones, one hand: the highest")
	WOW.state.weapon.mh = { left = 1800 * 1000, id = 483 } -- the second one on
	Read()
	eq(Row(1).state, "active", "the first covered by the second")
	eq(Row(1).via, SOLID_SHARP, "by it")
	eq(Row(2).via, nil, "the second by itself")
	eq(Next(), nil, "nothing to use")
	WOW.state.weapon.mh = { left = 60 * 1000, id = 483 }
	Read()
	eq(Next(), SHARP, "about to fade: the highest")
	WOW.state.weapon.mh = { left = 1800 * 1000, id = 9999 }
	Read()
	eq(Row(1).state, "other", "an enchant out of the preset: still another one")
	-- turned off: it covers nothing
	WOW.state.weapon.mh = { left = 1800 * 1000, id = 483 }
	p.items[2].off = true
	Read()
	eq(Row(1).state, "other", "the stone turned off does not cover")

	-- one stone a hand: both, one after the other
	Wear(SWORD, SWORD)
	Preset({ SHARP, "mh" }, { SOLID_SHARP, "oh" })
	id, _, action = Next()
	eq(id, SHARP, "a stone a hand: the main hand")
	eq(ns.Rebuff.AfterNext(action), SOLID_SHARP, "the off hand's comes after")
	WOW.state.weapon.mh = { left = 1800 * 1000, id = E_SHARP }
	Read()
	eq(Next(), SOLID_SHARP, "then the off hand")

	-- a weightstone with a polearm
	Wear(POLEARM)
	Preset({ WEIGHT, "mh" })
	id, why = Next()
	check(id == nil and why == "done", "polearm: the weightstone is not offered")
	eq(Row(1).state, "unfit", "greyed, not missing")
	ns.TrackerUI.Refresh()
	local line, index
	for i, r in ipairs(ns.TrackerUI.rows) do if r:IsShown() and r.data and r.data.id == WEIGHT then line, index = r, i end end
	check(line and line.icon.desaturated, "its icon greyed")
	check(line and line.right.text:find("not this weapon"), "its short reason on the line")
	local tip = {}
	local add = GameTooltip.AddLine
	GameTooltip.AddLine = function(_, text) tip[#tip + 1] = tostring(text) end
	line.scripts.OnEnter(line)
	GameTooltip.AddLine = add
	check(table.concat(tip, "|"):find("Does not go on this weapon"), "the reason in its tooltip")
	local click = { index = index, SetAttribute = function(self, k, v) self[k] = v end }
	ns.RowClicks.PreClick(click, "LeftButton", false)
	eq(click.type1, nil, "a click on it uses nothing")
	Wear(MACE)
	eq(Next(), WEIGHT, "a mace: offered")
	ns.TrackerUI.Refresh()
	ns.RowClicks.PreClick(click, "LeftButton", false)
	eq(click.type1, "macro", "a mace: a click uses it")

	-- oils and poisons: any weapon
	Wear(POLEARM)
	Preset({ OIL, "mh" })
	eq(Next(), OIL, "an oil on a polearm")
	eq(ns.Catalog.StoneKind(OIL), false, "an oil: no restriction")
	eq(ns.Tracker.Row({ id = POISON, slot = "mh" }).state, "missing", "a poison on a polearm")

	-- both kinds for the same hand: the one for the weapon in hand
	Wear(SWORD)
	Preset({ WEIGHT, "mh" }, { SHARP, "mh" })
	eq(Next(), SHARP, "a sword: the sharpening stone")
	WOW.state.weapon.mh = { left = 1800 * 1000, id = E_SHARP }
	Read()
	eq(Row(1).state, "unfit", "the weightstone stays greyed")
	eq(Next(), nil, "nothing more on the sword")
	WOW.state.weapon.mh = nil
	Wear(MACE)
	eq(Next(), WEIGHT, "a mace: the weightstone")
	eq(Row(2).state, "unfit", "the sharpening stone greyed")
	-- changed in a fight: read after it
	WOW.state.combat = true
	Wear(SWORD)
	eq(ns.Tracker.hands.mh, "blunt", "nothing read in combat")
	WOW.state.combat = false
	WOW.Fire("PLAYER_REGEN_ENABLED"); WOW.Advance(1)
	eq(Next(), SHARP, "after the fight: the sword's")
	-- preparing: both to carry
	eq(#ns.TrackerUI.PrepRows(p), 2, "preparing: both stones listed")
	WOW.state.weapon.mh = { left = 1800 * 1000, id = E_SHARP }
	Read()
	for _, r in ipairs(ns.TrackerUI.PrepRows(p)) do eq(r.need, 1, "still one to get: " .. r.id) end

	-- the Elemental Sharpening Stone: any melee weapon
	Preset({ ELEMENTAL, "mh" })
	for _, w in ipairs({ MACE, POLEARM, SWORD, FISHING }) do
		Wear(w)
		eq(Next(), ELEMENTAL, "Elemental on weapon " .. w)
	end
	Wear(BOW)
	eq(Next(), nil, "no stone on a bow")
	eq(Row(1).unfit, "weapon", "not this weapon")
	eq(ns.Presets.FitStone("mh", { ELEMENTAL }), nil, "nor imported for one")

	-- a hand without a weapon, a fist weapon (assumed blunt)
	Wear(SWORD, SHIELD)
	Preset({ SHARP, "oh" })
	eq(Next(), nil, "a shield: no stone")
	eq(Row(1).unfit, "empty", "no weapon in that hand")
	Wear(SWORD)
	eq(Row(1).unfit, "empty", "an empty off hand")
	Wear(FIST)
	Preset({ SHARP, "mh" }, { WEIGHT, "mh" })
	eq(Next(), WEIGHT, "a fist weapon: the weightstone")
	-- the game shows otherwise: the stone on the weapon goes on it
	WOW.state.weapon.mh = { left = 60 * 1000, id = E_SHARP }
	Read()
	eq(Row(1).state, "low", "its enchant is on the weapon: it fits")

	-- a two-handed weapon and enchants for the off hand: never offered, greyed
	Wear(TWOHANDER)
	Preset({ SHARP, "mh" }, { SOLID_SHARP, "oh" })
	eq(Next(), SHARP, "two-handed: the main hand's stone")
	WOW.state.weapon.mh = { left = 1800 * 1000, id = E_SHARP }
	Read()
	id, why = Next()
	check(id == nil and why == "done", "the off hand's never offered: " .. tostring(why))
	eq(Row(2).state, "unfit", "greyed, not missing")
	WOW.state.bags[SOLID_SHARP] = nil
	WOW.Fire("BAG_UPDATE_DELAYED"); WOW.Advance(1)
	eq(select(2, Next()), "done", "not counted as missing from the bags either")
	ns.TrackerUI.Refresh()
	tip = {}
	GameTooltip.AddLine = function(_, text) tip[#tip + 1] = tostring(text) end
	for _, r in ipairs(ns.TrackerUI.rows) do
		if r:IsShown() and r.data and r.data.id == SOLID_SHARP then r.scripts.OnEnter(r) end
	end
	GameTooltip.AddLine = add
	check(table.concat(tip, "|"):find("No weapon in the off hand"), "the reason in its tooltip")
	-- oils and poisons too; an item held in the off hand, no main hand weapon
	for _, it in ipairs({ OIL, POISON }) do
		for _, off in ipairs({ false, SHIELD, ORB }) do
			Wear(TWOHANDER, off or nil)
			eq(ns.Tracker.Row({ id = it, slot = "oh" }).unfit, "empty", "no weapon in the off hand: " .. it)
		end
		Wear(nil, SWORD)
		eq(ns.Tracker.Row({ id = it, slot = "mh" }).unfit, "empty", "no weapon in the main hand: " .. it)
		eq(ns.Tracker.Row({ id = it, slot = "oh" }).state, "missing", "the off hand has one: " .. it)
	end

	-- stones the table does not know: their tooltip, read once
	for _, u in ipairs({ UNKNOWN, MUTE, LATE }) do
		ns.Catalog.byId[u] = { id = u, k = "weapon", n = "Stone " .. u, e = u, r = "P", lvl = 1 }
	end
	reads = {}
	Wear(MACE)
	Preset({ UNKNOWN, "mh" })
	eq(Next(), nil, "'sharp' in its tooltip: not on a mace")
	eq(Row(1).state, "unfit", "greyed")
	Wear(SWORD)
	eq(Next(), UNKNOWN, "on a sword")
	eq(ns.Catalog.STONES[UNKNOWN], nil, "not from the table")
	local before = reads[UNKNOWN]
	ns.Catalog.StoneKind(UNKNOWN); Read()
	eq(reads[UNKNOWN], before, "its tooltip not read again")
	Wear(MACE)
	Preset({ MUTE, "mh" })
	eq(Next(), MUTE, "nothing known in its tooltip (its name aside): no restriction")
	Preset({ LATE, "mh" })
	eq(Next(), LATE, "tooltip not loaded: no restriction")
	lateLines = { { leftText = "Pierre" }, { leftText = "Augmente les dégâts d'une arme tranchante de 9." } }
	eq(Next(), nil, "loaded (in French): not on a mace")
end
