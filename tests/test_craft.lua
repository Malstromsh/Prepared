-- Craft or buy: a consumable's reagents (Recipes.lua) priced against the
-- consumable itself, in the tooltips of the editor and of the lines being
-- prepared.
local MONGOOSE, BEAST, OIL, FREE_ACTION = 13452, 250955, 6370, 5634
local SILVERSAGE, PLAGUEBLOOM, GROMSBLOOD, CRYSTAL_VIAL, IMBUED_VIAL = 13465, 13466, 8846, 8925, 18256
local WEIGHTSTONE, LEADED_VIAL, KELP = 12643, 3372, 3820

local ah, vendor = {}, {}

function SETUP()
	WOW.state.bags[MONGOOSE] = 1
end

local function Find(lines, pattern)
	for _, l in ipairs(lines) do
		if l[1]:find(pattern) then return l end
	end
end

function RUN()
	login()
	local ns = ShConsums
	local A = ns.Auction

	-- the recipes, from Wowhead's Forever database
	local r = ns.RECIPES[MONGOOSE]
	eq(r[1], 171, "the Mongoose: alchemy")
	eq(table.concat(r[2], ","), "13465,2,13466,2,8925,1", "2 Silversage, 2 Plaguebloom, a Crystal Vial")
	eq(table.concat(ns.RECIPES[BEAST][2], ","), "8846,2,13466,2,18256,1", "Beast Slaying: an Imbued Vial")
	eq(ns.RECIPES[1017][3], 3, "Seasoned Wolf Kabob: three made")
	check(ns.RECIPES[13510], "the Flask of the Titans has its recipe")
	check(not ns.RECIPES[21151], "Rumsey Rum: no recipe")

	-- no price anywhere: nothing to show
	eq(A.CraftCost(MONGOOSE).each, nil, "no price: no craft cost")
	eq(#A.CraftLines(MONGOOSE), 0, "no price at all: no lines")
	eq(#A.CraftLines(21151), 0, "no recipe: no lines")

	-- Auctionator: the auction prices, and the vendors it noted (the vials)
	Auctionator = { API = { v1 = {
		GetAuctionPriceByItemID = function(_, id) return ah[id] end,
		GetVendorPriceByItemID = function(_, id) return vendor[id] end,
	} } }
	ah[MONGOOSE], ah[SILVERSAGE], ah[PLAGUEBLOOM] = 9100, 1300, 2500
	vendor[CRYSTAL_VIAL] = 450
	local craft = A.CraftCost(MONGOOSE)
	eq(craft.each, 2 * 1300 + 2 * 2500 + 450, "the Mongoose: 80s 50c of reagents")
	local lines = A.CraftLines(MONGOOSE)
	check(Find(lines, "^Craft or buy"), "a header")
	local buy, made = Find(lines, "^Buy"), Find(lines, "^Craft$")
	check(buy and made, "a buy line and a craft line")
	check(made[2] < 0.5 and made[3] > 0.8, "the craft is cheaper: green")
	check(buy[2] == 1 and buy[3] == 1, "the buy line white")
	check(buy[5]:find("91|T"), "the buy price on the right: " .. tostring(buy[5]))
	check(Find(lines, "2 Mountain Silversage") or Find(lines, "2 item:13465"), "the reagents listed")
	check(Find(lines, "^Crafting saves"), "the gain")

	-- a vendor price noted by Prepared itself wins (the vials)
	ns.db.vendorPrices = { [CRYSTAL_VIAL] = 400 }
	eq(A.CraftCost(MONGOOSE).each, 2 * 1300 + 2 * 2500 + 400, "Prepared's vendor price first")
	ns.db.vendorPrices = {}

	-- buying cheaper: Beast Slaying at 21s, its reagents near 2g
	ah[BEAST], ah[GROMSBLOOD] = 2100, 4400
	vendor[IMBUED_VIAL] = 5400
	lines = A.CraftLines(BEAST)
	check(Find(lines, "^Buying saves"), "buying is cheaper")
	check(Find(lines, "^Buy")[3] > 0.8, "the buy line green")

	-- a reagent without a price: the craft unknown, said why
	ah[FREE_ACTION], ah[KELP], vendor[LEADED_VIAL] = 1000, 400, 36
	lines = A.CraftLines(FREE_ACTION)
	eq(A.CraftCost(FREE_ACTION).each, nil, "Free Action: no price for the oil")
	check(Find(lines, "^No price for"), "the reagents without a price named")
	check(Find(lines, "^Craft$")[5] == "?", "the craft price: ?")
	check(not Find(lines, "saves"), "no verdict")

	-- several made per craft: the price of one
	ah[1017], ah[1015], ah[2678] = 1000, 300, nil
	vendor[2678] = 10
	craft = A.CraftCost(1017)
	eq(craft.made, 3, "three Kabobs a craft")
	eq(craft.each, (2 * 300 + 10) / 3, "the price of one Kabob")
	check(Find(A.CraftLines(1017), "^Craft %(3 per craft%)"), "the craft line says three")

	-- the vendor prices Prepared notes: the reagents too (a vial vendor)
	WOW.merchant = { { id = CRYSTAL_VIAL, price = 450, quantity = 1 }, { id = 2901, price = 100, quantity = 1 } }
	GetMerchantNumItems = function() return #WOW.merchant end
	GetMerchantItemLink = function(i) return "|Hitem:" .. WOW.merchant[i].id .. "::|h[x]|h" end
	GetMerchantItemInfo = function(i) local m = WOW.merchant[i]; return "x", 0, m.price, m.quantity end
	WOW.Fire("MERCHANT_SHOW")
	eq(ns.db.vendorPrices[CRYSTAL_VIAL], 450, "the Crystal Vial noted")
	eq(ns.db.vendorPrices[2901], nil, "a mining pick: neither a consumable nor a reagent")

	-- the tooltips: the editor's line, the line being prepared
	ns.ConfigUI.Show()
	local p = ns.Presets.New("Raid")
	ns.Presets.AddItem(p, MONGOOSE)
	ns.Presets.Changed(); WOW.Advance(1)
	for _, f in ipairs(WOW.frames) do
		if f.id == MONGOOSE and f.stackLines ~= nil or (f.id == MONGOOSE and f.hover) then
			f.hover.scripts.OnEnter(f.hover)
		end
	end
	check(GameTooltip:IsShown(), "the editor's tooltip, no error")
	ns.Presets.SetPreparing(p.id); WOW.Advance(1)
	local shown = 0
	for _, f in ipairs(WOW.frames) do
		if f.data and f.data.prep and f.data.id == MONGOOSE then f.scripts.OnEnter(f); shown = shown + 1 end
	end
	check(shown > 0, "a line being prepared hovered")
end
