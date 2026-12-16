-- The hand of the stones and oils a WoWSims import adds: "auto" when the setup
-- has one hand only or the same enchant on both, else the setup's hands.
local SHARP, WEIGHT, OIL, SPELLSTONE = 12404, 12643, 20750, 13603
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
	eq(Import({ WEIGHT, "mh" }, { SHARP, "oh" }), WEIGHT .. "/mh " .. SHARP .. "/oh", "two stones: their hands")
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
	eq(Stones(), WEIGHT .. "/mh " .. SHARP .. "/oh", "merged, a mace and a sword: a stone a hand")

	-- added to an existing preset: its entries kept, no auto over its hands
	local p = ns.Presets.New("Mine")
	p.items = { { id = SHARP, slot = "mh", want = 3 } }
	ns.Presets.ImportWowSims(p, { items = { { SHARP, "mh" } } })
	eq(Hands(p), SHARP .. "/mh", "there already: nothing added")
	eq(p.items[1].want, 3, "its count kept")
	ns.Presets.ImportWowSims(p, { items = { { SHARP, "mh" }, { SHARP, "oh" } } })
	eq(Hands(p), SHARP .. "/mh " .. SHARP .. "/oh", "the missing hand added, the other kept")
	p.items = { { id = SHARP, slot = "auto", want = 3 } }
	ns.Presets.ImportWowSims(p, { items = { { SHARP, "mh" }, { SHARP, "oh" } } })
	eq(Hands(p), SHARP .. "/auto", "on auto already: nothing added")

	-- the JSON export: the same rules
	eq(Hands(Export('"mhImbueId": 12404')), SHARP .. "/auto", "JSON, one hand: auto")
	eq(Hands(Export('"mhImbueId": 12404, "ohImbueId": 12404')), SHARP .. "/auto", "JSON, the same on both: one auto entry")
	eq(Hands(Export('"mhImbueId": 8928, "ohImbueId": 20844')), INSTANT .. "/mh " .. DEADLY .. "/oh", "JSON, two poisons: their hands")
	local data = Export('"mhImbueId": 12404, "ohImbueId": 999999')
	eq(Hands(data), SHARP .. "/mh", "JSON, an unknown one on the other hand: the hand kept")
	eq(data.unknown[1], 999999, "and it is left out")
	eq(Hands(ns.Share.Import(Export('"mhImbueId": 12404'))), SHARP .. "/auto", "JSON, imported: auto in the preset")
end
