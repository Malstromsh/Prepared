-- Craft or buy with reagents made themselves, at every level: the cheaper of
-- buying and making, whole crafts, what you have counted once.
local FREE_ACTION, OIL, FISH, SWIFTTHISTLE, EMPTY, LEADED = 5634, 6370, 6358, 3820, 3371, 3372
local STONESHIELD, STONESCALE, EEL, THORIUM_ORE = 13455, 13423, 13422, 10620
local TITANS, GROMSBLOOD, LOTUS = 13510, 8846, 13468
local FRAG, CASING, TRIGGER, BLASTING, MITHRIL, MITHRIL_ORE, LEATHER, MAGEWEAVE = 10514, 10561, 10560, 10505, 3860, 3858, 7912, 4338
local ROUGH, BAR, ORE, BOLTS, POWDER, STONE, LINEN = 4360, 2840, 2770, 4359, 4357, 2835, 2589

local ah, have = {}, {}
local function Set(prices, stock)
	ah, have = prices, stock or {}
end

function RUN()
	login()
	local ns = ShConsums
	local A, C = ns.Auction, ns.CraftUI
	Auctionator = { API = { v1 = {
		GetAuctionPriceByItemID = function(_, id) return ah[id] end,
		GetVendorPriceByItemID = function() return nil end,
	} } }
	Syndicator = { API = { GetInventoryInfoByItemID = function(id)
		return { characters = { { character = "Brioche", bags = have[id] or 0, bank = 0, mail = 0 } }, warband = { 0 } }
	end } }

	-- the lines and the list of what is bought add up to what you spend
	local function Plan(id, n, msg)
		local plan = C.Plan(id, n)
		local lines, list = 0, 0
		for _, r in ipairs(plan.reagents) do lines = lines + (r.spend or 0) end
		for _, b in ipairs(plan.shopping) do list = list + b.quantity * A.UnitPrice(b.id) end
		eq(lines, plan.pocket, msg .. ": the lines' sum")
		eq(list, plan.pocket, msg .. ": the list's sum")
		return plan
	end

	---------------------------------------------------------------------------
	-- The price of one
	---------------------------------------------------------------------------
	local FREE = { [OIL] = 300, [FISH] = 40, [SWIFTTHISTLE] = 100 }
	Set(FREE)
	eq(A.CraftCost(FREE_ACTION).each, 2 * (2 * 40 + 4) + 100 + 40, "Free Action: 308")
	Set({ [GROMSBLOOD] = 1000, [STONESCALE] = 3000, [EEL] = 1000, [LOTUS] = 300000 })
	eq(A.CraftCost(TITANS).each, 20 * 1000 + 6 * (1000 + 40) / 2 + 300000 + 500, "the Titans: 323620")

	-- three recipes deep: the ore, the bar, the casing, the bomb
	local raw = { [MITHRIL_ORE] = 300, [LEATHER] = 100, [MAGEWEAVE] = 200 }
	Set({ [MITHRIL_ORE] = 300, [LEATHER] = 100, [MAGEWEAVE] = 200, [CASING] = 9000, [TRIGGER] = 9000, [BLASTING] = 800, [MITHRIL] = 1500 })
	eq(A.CraftCost(FRAG).each, 600, "the Frag Bomb from the ore")
	local plan = Plan(FRAG, 3, "Frag Bomb")
	eq(plan.pocket, 1800, "three of them: one craft"); eq(plan.market, 1800, "nothing owned: the same at market prices")
	Set(raw)
	eq(A.CraftCost(FRAG).each, 600, "its parts without a price: from the ore all the same")
	eq(Plan(FRAG, 3, "Frag Bomb, no price").pocket, 1800, "the plan too")
	-- a part in the middle bought cheaper
	Set({ [MITHRIL_ORE] = 300, [LEATHER] = 100, [MAGEWEAVE] = 200, [MITHRIL] = 100 })
	eq(A.CraftCost(FRAG).each, (300 + 500 + 200) / 3, "the bars bought at 100, not smelted at 300")
	eq(Plan(FRAG, 3, "Frag Bomb, bars").pocket, 1000, "the plan too")

	---------------------------------------------------------------------------
	-- What you have, counted once and at every level
	---------------------------------------------------------------------------
	local rough = { [ORE] = 50, [STONE] = 20, [LINEN] = 30, [BAR] = 100, [BOLTS] = 500, [POWDER] = 500 }
	Set(rough, { [BAR] = 1 })
	eq(Plan(ROUGH, 2, "Rough, a bar").pocket, 120, "the bar is the bomb's: another one smelted for the bolts")
	Set(rough, { [BAR] = 1, [POWDER] = 2, [LINEN] = 1 })
	plan = Plan(ROUGH, 2, "Rough, all but a bar")
	eq(plan.pocket, 50, "an ore to buy"); eq(plan.canMake, 0, "not makeable yet"); eq(plan.limit, BOLTS, "the bolts are missing")
	Set(rough, { [ORE] = 2, [STONE] = 2, [LINEN] = 1 })
	plan = Plan(ROUGH, 2, "Rough, raw ones")
	eq(plan.pocket, 0, "all from the raw ones"); eq(plan.canMake, 2, "a craft: 2"); eq(plan.market, 170, "at market prices: two ores, two stones, the linen")

	Set(FREE, { [EMPTY] = 100 })
	plan = Plan(FREE_ACTION, 20, "Free Action, vials")
	eq(plan.pocket, 6000, "the vials in the bags are not bought again"); eq(plan.market, 6160, "at market prices")
	Set(FREE, { [FISH] = 1 })
	plan = Plan(FREE_ACTION, 1, "Free Action, a fish")
	eq(plan.pocket, 268, "3 fish to buy, not 4")
	local fish
	for _, b in ipairs(plan.shopping) do if b.id == FISH then fish = b.quantity end end
	eq(fish, 3, "3 fish on the list")

	-- the vial dearer than the oil: the oil bought, the fish kept
	Set({ [OIL] = 3, [FISH] = 40, [SWIFTTHISTLE] = 100 }, { [FISH] = 4 })
	plan = Plan(FREE_ACTION, 1, "Free Action, cheap oil")
	eq(plan.pocket, 2 * 3 + 100 + 40, "two oils bought"); eq(plan.reagents[1].fromRaw, 0, "none made")

	---------------------------------------------------------------------------
	-- Whole crafts
	---------------------------------------------------------------------------
	Set({ [STONESCALE] = 3000, [EEL] = 1000, [THORIUM_ORE] = 500 })
	eq(A.CraftCost(STONESHIELD).each, 2560, "one, as a share of the crafts")
	plan = Plan(STONESHIELD, 1, "Stoneshield")
	eq(plan.pocket, 3080, "3 oils: two eels, two vials"); eq(plan.market, 3080, "at market prices")
	eq(Plan(STONESHIELD, 2, "Stoneshield x2").pocket, 2 * 2560, "6 oils: three eels")
	-- a full craft, the odd oil bought
	ah[STONESCALE] = 600
	plan = Plan(STONESHIELD, 1, "Stoneshield, odd oil")
	eq(plan.pocket, 1040 + 600 + 1000, "two oils made, one bought")
	eq(plan.reagents[1].crafted, 2, "two made"); eq(plan.reagents[1].bought, 1, "one bought")

	---------------------------------------------------------------------------
	-- A loop, a chain too long: no end to it, bought
	---------------------------------------------------------------------------
	local R = ns.RECIPES
	R[900001] = { 171, { 900002, 1 } }
	R[900002] = { 171, { 900001, 1 } }
	Set({ [900002] = 70 })
	eq(A.CraftCost(900001).each, 70, "a loop: bought")
	plan = Plan(900001, 2, "a loop")
	eq(plan.pocket, 140, "the plan too"); eq(plan.canMake, 0, "nothing to make it with")
	for i = 1, 8 do R[900010 + i] = { 171, { 900011 + i, 1 } } end
	Set({ [900019] = 1 })
	eq(A.CraftCost(900011).each, nil, "eight recipes deep: not followed")
	ah[900017] = 50
	eq(A.CraftCost(900011).each, 50, "bought where it stops")
	eq(Plan(900011, 1, "a long chain").pocket, 50, "the plan too")

	-- no transmute is a way to make a reagent
	for _, id in ipairs({ 7068, 7076, 7078, 7080, 7082, 12360, 12803, 12808 }) do check(not R[id], "no transmute: " .. id) end

	---------------------------------------------------------------------------
	-- The window's lines; the preset's cost: bought, the craft in its tooltip
	---------------------------------------------------------------------------
	C_Item.GetItemNameByID = function(id) return "Item " .. id end
	Set({ [STONESCALE] = 600, [EEL] = 1000, [THORIUM_ORE] = 500 })
	A.SetCraftMode(STONESHIELD, "all")
	C.Open(STONESHIELD, 1)
	local line = C.frame.reagents[1]
	check(line.right.text:find("1 to buy"), "the odd oil: " .. line.right.text)
	check(line.note.text:find("2 to make from bought Item " .. EEL), "the others: " .. line.note.text)

	Set({ [TITANS] = 1000000, [GROMSBLOOD] = 1000, [STONESCALE] = 3000, [EEL] = 1000, [LOTUS] = 300000 })
	local p = ns.Presets.New("Raid")
	ns.Presets.AddItem(p, TITANS)
	ns.Presets.Changed(); WOW.Advance(1)
	local cost = A.PresetCost(p)
	eq(cost.buff, 1000000, "the footer: the buying price")
	eq(cost.lines[1].craft, 20 * 1000 + 6 * 3000 + 300000 + 500, "the craft, its oils bought")
	A.SetCraftMode(TITANS, "all")
	cost = A.PresetCost(p)
	eq(cost.buff, 1000000, "the footer does not follow the way chosen")
	eq(cost.lines[1].craft, C.Plan(TITANS, 1, "all").each, "the craft as in the window")
	ns.ConfigUI.selected = p.id
	local right
	local add = GameTooltip.AddDoubleLine
	GameTooltip.AddDoubleLine = function(_, l, r) if l:find(ns.Catalog.Name(TITANS), 1, true) then right = r end end
	ns.ConfigUI.CostTooltip(WOW.Stub)
	GameTooltip.AddDoubleLine = add
	check(right and right:find("craft all " .. A.Money(323620), 1, true), "the tooltip says it: " .. tostring(right))
end
