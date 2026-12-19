-- The preset's cost: a stone or an oil once for each hand it goes on with the
-- weapons in hand, and only the first of those that do not stack.
local SHARP, SOLID, WEIGHT, ELEMENTAL, OIL = 12404, 7964, 12643, 18262, 20750
local TITANS, SUPREME = 13510, 13512
local SWORD, MACE, TWOHANDER, SHIELD = 1, 2, 3, 4
local KINDS = { [SWORD] = { 2, 7 }, [MACE] = { 2, 4 }, [TWOHANDER] = { 2, 8 }, [SHIELD] = { 4, 6 } }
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
local function Wear(mh, oh)
	worn = { [16] = mh, [17] = oh }
	WOW.Fire("PLAYER_EQUIPMENT_CHANGED", 16); WOW.Advance(1)
end
local function Preset(...)
	p = ns.Presets.New("Cost")
	for _, it in ipairs({ ... }) do p.items[#p.items + 1] = { id = it[1], slot = it[2], want = 20 } end
	ns.Presets.Changed(); WOW.Advance(1)
end
local function Cost() return ns.Auction.PresetCost(p) end

function RUN()
	login()
	ns = ShConsums
	ns.db.vendorPrices = { [SHARP] = 100, [SOLID] = 10, [WEIGHT] = 70, [ELEMENTAL] = 1000, [OIL] = 300, [TITANS] = 5000, [SUPREME] = 8000 }

	Preset({ SHARP, "auto" })
	Wear(SWORD, SWORD)
	local cost = Cost()
	eq(cost.buff, 200, "two swords: two stones")
	eq(cost.hour, 400, "twice an hour each")
	eq(cost.death, 0, "they stay through a death")
	check(#cost.lines == 1 and cost.lines[1].n == 2 and cost.lines[1].price == 200, "one line for both")
	ns.ConfigUI.Show(); ns.ConfigUI.selected = p.id; ns.ConfigUI.Refresh()
	local two = ShConsumsConfig.cost.buff.text.text
	local tip, add = {}, GameTooltip.AddDoubleLine
	GameTooltip.AddDoubleLine = function(_, l) tip[#tip + 1] = l end
	ns.ConfigUI.CostTooltip(WOW.Stub, "buff")
	GameTooltip.AddDoubleLine = add
	check(table.concat(tip, "|"):find(ns.Catalog.Name(SHARP) .. " x2", 1, true), "its tooltip: x2")
	for _, w in ipairs({ { TWOHANDER }, { SWORD, SHIELD }, { SWORD, MACE } }) do
		Wear(w[1], w[2])
		eq(Cost().buff, 100, "one hand it goes on: one")
	end
	check(ShConsumsConfig.cost.buff.text.text ~= two, "the open editor follows the weapons")
	Wear(MACE)
	eq(Cost().buff, 0, "none it goes on: nothing")

	Wear(MACE, SWORD)
	Preset({ SHARP, "auto" }, { WEIGHT, "auto" }, { ELEMENTAL, "auto" })
	eq(Cost().buff, 170, "a stone a hand, not the one that comes instead")
	Preset({ ELEMENTAL, "auto" }, { SHARP, "auto" }, { WEIGHT, "auto" })
	eq(Cost().buff, 2000, "the one for any weapon first: on both")
	Wear(MACE, SHIELD)
	Preset({ SHARP, "auto" }, { ELEMENTAL, "auto" })
	eq(Cost().buff, 1000, "one that fits no weapon does not count, nor hide the next")
	Wear(SWORD, SWORD)
	Preset({ OIL, "mh" }, { SOLID, "oh" })
	eq(Cost().buff, 310, "a hand each")
	Preset({ OIL, "mh" }, { OIL, "oh" })
	eq(Cost().buff, 600, "the same oil, an entry a hand")
	Wear(TWOHANDER)
	eq(Cost().buff, 300, "the off hand's without a weapon: not counted")

	Preset({ SUPREME }, { TITANS })
	eq(Cost().buff, 8000, "two flasks: the first")
	p.items[1].off = true
	eq(Cost().buff, 5000, "the first off: the other one")

	-- light mode: a stone on Auto marked Light, still on both hands
	Wear(SWORD, SWORD)
	Preset({ SHARP, "auto" }, { TITANS })
	p.items[1].light = true
	eq(Cost().buff, 5200, "normal mode: both")
	ns.Presets.ToggleLight(p)
	eq(Cost().buff, 200, "light mode: its two stones")
end
