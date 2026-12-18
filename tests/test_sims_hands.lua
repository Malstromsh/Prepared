-- The hand of the stones and oils a WoWSims import adds: "auto" when the setup
-- has one hand only, the same enchant on both, or a stone for blades and one for
-- blunt weapons; else the setup's hands.
local SHARP, WEIGHT, OIL, SPELLSTONE = 12404, 12643, 20750, 13603
local SOLID, ELEMENTAL = 7964, 18262
local DEADLY, INSTANT = 20844, 8928
local SWORD, MACE = 1, 2
local KINDS = { [SWORD] = { 2, 7 }, [MACE] = { 2, 4 } }
local worn = {}

function SETUP()
	GetInventoryItemID = function(_, slot) return worn[slot] end
	C_Item.GetItemInfoInstant = function(id)
		local k = KINDS[id]
		if k then return id, nil, nil, nil, nil, k[1], k[2] end
		if id ~= 999999 then return id end -- an item the game does not know
	end
end

local ns
-- "id/hand" of a preset's (or decoded data's) entries
local function Hands(p)
	local out = {}
	for _, e in ipairs(p.items) do out[#out + 1] = e.id .. "/" .. tostring(e.slot) end
	return table.concat(out, " ")
end
local function Import(...)
	local p = ns.Presets.New("Sim")
	local added = ns.Presets.ImportWowSims(p, { cls = 1, spec = "DPS", items = { ... } })
	return Hands(p), added
end
local function Export(consumables)
	return assert(ns.Share.Decode('{"player": {"class": "ClassRogue", "consumables": {' .. consumables .. '}}}'))
end

function RUN()
	login()
	ns = ShConsums

	-- one hand only
	eq(Import({ SHARP, "mh" }), SHARP .. "/auto", "a stone, main hand only: auto")
	eq(Import({ OIL, "mh" }), OIL .. "/auto", "an oil, main hand only: auto")
	eq(Import({ SHARP, "oh" }), SHARP .. "/auto", "off hand only: auto")

	-- the same on both hands
	local hands, added = Import({ SHARP, "mh" }, { SHARP, "oh" })
	eq(hands, SHARP .. "/auto", "the same stone on both hands: one auto entry")
	eq(added, 1, "counted once")

	-- two different ones
	eq(Import({ WEIGHT, "mh" }, { SHARP, "oh" }), WEIGHT .. "/auto " .. SHARP .. "/auto", "a stone for blades, one for blunt weapons: auto")
	eq(Import({ SHARP, "mh" }, { SOLID, "oh" }), SHARP .. "/mh " .. SOLID .. "/oh", "two for blades: their hands")
	eq(Import({ ELEMENTAL, "mh" }, { WEIGHT, "oh" }), ELEMENTAL .. "/mh " .. WEIGHT .. "/oh", "one for any weapon: their hands")
	eq(Import({ WEIGHT, "mh" }, { SHARP, "oh" }, { INSTANT, "mh" }, { DEADLY, "oh" }),
		WEIGHT .. "/auto " .. SHARP .. "/auto " .. INSTANT .. "/mh " .. DEADLY .. "/oh", "with poisons beside: the stones only")
	eq(Import({ INSTANT, "mh" }, { DEADLY, "oh" }), INSTANT .. "/mh " .. DEADLY .. "/oh", "two poisons: their hands")
	eq(Import({ INSTANT, "mh" }, { SHARP, "oh" }), INSTANT .. "/mh " .. SHARP .. "/oh", "a poison and a stone: their hands")

	-- poisons and imbues are never on auto
	eq(Import({ INSTANT, "mh" }), INSTANT .. "/mh", "a poison alone: its hand")
	eq(Import({ OIL, "mh" }, { SPELLSTONE, "mh" }), OIL .. "/auto " .. SPELLSTONE .. "/mh", "an oil and a spellstone: the oil only")

	-- a merged setup: after its stones are chosen for the weapons in hand
	local fury = ns.Presets.WowSimsForClass(1)[1]
	local function Stones()
		local p, out = ns.Presets.New("Fury"), {}
		ns.Presets.ImportWowSims(p, fury)
		for _, e in ipairs(p.items) do if e.slot then out[#out + 1] = e.id .. "/" .. e.slot end end
		return table.concat(out, " ")
	end
	worn = { [16] = SWORD, [17] = SWORD }
	eq(Stones(), SHARP .. "/auto", "merged, two swords: one auto entry")
	worn = { [16] = MACE, [17] = SWORD }
	eq(Stones(), WEIGHT .. "/auto " .. SHARP .. "/auto", "merged, a mace and a sword: both on auto")

	-- they follow the weapons, each hand with its stone
	for class, name in pairs({ [1] = "warrior", [4] = "rogue" }) do
		worn = { [16] = MACE, [17] = SWORD }
		local q = ns.Presets.New(name)
		ns.Presets.ImportWowSims(q, ns.Presets.WowSimsForClass(class)[1])
		local function Lines(mh, oh)
			worn = { [16] = mh, [17] = oh }
			WOW.Fire("PLAYER_EQUIPMENT_CHANGED", 16); WOW.Advance(1)
			local out = {}
			for _, r in ipairs(ns.Tracker.Rows(q)) do
				if r.c.k == "weapon" and r.state ~= "unfit" then out[#out + 1] = r.id .. "/" .. r.entry.slot end
			end
			return table.concat(out, " ")
		end
		eq(Lines(MACE, SWORD), WEIGHT .. "/mh " .. SHARP .. "/oh", name .. ": a mace and a sword")
		eq(Lines(SWORD, MACE), WEIGHT .. "/oh " .. SHARP .. "/mh", name .. ": the other way round")
		eq(Lines(SWORD, SWORD), SHARP .. "/mh " .. SHARP .. "/oh", name .. ": two swords")
		eq(Lines(MACE), WEIGHT .. "/mh", name .. ": a mace alone")
	end

	-- added to an existing preset: its entries kept, no auto over its hands
	local p = ns.Presets.New("Mine")
	p.items = { { id = SHARP, slot = "mh", want = 3 } }
	ns.Presets.ImportWowSims(p, { items = { { SHARP, "mh" } } })
	eq(Hands(p), SHARP .. "/mh", "there already: nothing added")
	eq(p.items[1].want, 3, "its count kept")
	ns.Presets.ImportWowSims(p, { items = { { SHARP, "mh" }, { SHARP, "oh" } } })
	eq(Hands(p), SHARP .. "/auto", "the missing hand added: one entry for both")
	check(p.items[1].want > 3, "both counts")
	p.items = { { id = SHARP, slot = "auto", want = 3 } }
	ns.Presets.ImportWowSims(p, { items = { { SHARP, "mh" }, { SHARP, "oh" } } })
	eq(Hands(p), SHARP .. "/auto", "on auto already: nothing added")

	-- the JSON export: the same rules
	eq(Hands(Export('"mhImbueId": 12404')), SHARP .. "/auto", "JSON, one hand: auto")
	eq(Hands(Export('"mhImbueId": 12404, "ohImbueId": 12404')), SHARP .. "/auto", "JSON, the same on both: one auto entry")
	eq(Hands(Export('"mhImbueId": 12643, "ohImbueId": 12404')), WEIGHT .. "/auto " .. SHARP .. "/auto", "JSON, blades and blunt: auto")
	eq(Hands(Export('"mhImbueId": 8928, "ohImbueId": 20844')), INSTANT .. "/mh " .. DEADLY .. "/oh", "JSON, two poisons: their hands")
	local data = Export('"mhImbueId": 12404, "ohImbueId": 999999')
	eq(Hands(data), SHARP .. "/mh", "JSON, an unknown one on the other hand: the hand kept")
	eq(data.unknown[1], 999999, "and it is left out")
	eq(Hands(ns.Share.Import(Export('"mhImbueId": 12404'))), SHARP .. "/auto", "JSON, imported: auto in the preset")
end
