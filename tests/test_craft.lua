-- Craft or buy: a consumable's reagents (Recipes.lua) priced against the
-- consumable itself, in the tooltips of the editor and of the lines being
-- prepared.
local MONGOOSE, BEAST, OIL, FREE_ACTION = 13452, 250955, 6370, 5634
local SILVERSAGE, PLAGUEBLOOM, GROMSBLOOD, CRYSTAL_VIAL, IMBUED_VIAL = 13465, 13466, 8846, 8925, 18256
local WEIGHTSTONE, LEADED_VIAL, KELP = 12643, 3372, 3820

local ah, vendor = {}, {}

function SETUP()
	WOW.state.bags[MONGOOSE] = 1
	-- noted by an older version, a limited stock among them
	ShConsumsDB = { vendorPrices = { [CRYSTAL_VIAL] = 450, [GROMSBLOOD] = 1000 } }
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

	-- an older version's vendor prices: emptied, once
	eq(ns.db.vendorPrices, nil, "the old vendor prices emptied")
	check(not A.FromVendor(GROMSBLOOD), "the Gromsblood no longer a vendor's")
	ns.db.vendorPrices = { [CRYSTAL_VIAL] = 450 }
	A.OnLogin()
	eq(ns.db.vendorPrices[CRYSTAL_VIAL], 450, "the next login keeps them")
	ns.db.vendorPrices = nil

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
	check(not Find(lines, "2 Mountain Silversage") and not Find(lines, "2 item:13465"), "the reagents: in the window")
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
	WOW.merchant = { { id = CRYSTAL_VIAL, price = 450, quantity = 1 }, { id = 2901, price = 100, quantity = 1 },
		{ id = GROMSBLOOD, price = 1000, quantity = 1, left = 2 } }
	GetMerchantNumItems = function() return #WOW.merchant end
	GetMerchantItemLink = function(i) return "|Hitem:" .. WOW.merchant[i].id .. "::|h[x]|h" end
	GetMerchantItemInfo = function(i) local m = WOW.merchant[i]; return "x", 0, m.price, m.quantity, m.left or -1 end
	WOW.Fire("MERCHANT_SHOW")
	eq(ns.db.vendorPrices[CRYSTAL_VIAL], 450, "the Crystal Vial noted")
	eq(ns.db.vendorPrices[2901], nil, "a mining pick: neither a consumable nor a reagent")
	eq(ns.db.vendorPrices[GROMSBLOOD], nil, "a limited stock: not noted")
	check(not A.FromVendor(GROMSBLOOD), "nor a vendor's")
	-- the modern client: C_MerchantFrame only
	GetMerchantItemInfo = nil
	C_MerchantFrame = { GetItemInfo = function(i)
		local m = WOW.merchant[i]
		return { price = m.price, stackCount = m.quantity, numAvailable = m.left or -1, hasExtendedCost = false }
	end }
	ns.db.vendorPrices = {}
	WOW.merchant[1].price, WOW.merchant[1].quantity = 2250, 5
	WOW.Fire("MERCHANT_SHOW")
	eq(ns.db.vendorPrices[CRYSTAL_VIAL], 450, "C_MerchantFrame: the vial noted, the price of one")
	eq(ns.db.vendorPrices[GROMSBLOOD], nil, "C_MerchantFrame: a limited stock not noted")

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

	---------------------------------------------------------------------------
	-- The window: a count of your choosing, your reagents everywhere
	---------------------------------------------------------------------------
	local C = ns.CraftUI
	-- this character only: bags and bank
	WOW.state.bags[SILVERSAGE], WOW.state.bags[PLAGUEBLOOM] = 40, 10
	local plan = C.Plan(MONGOOSE, 20)
	check(not plan.all, "without Syndicator: this character")
	eq(plan.canMake, 5, "10 Plaguebloom make 5")
	eq(plan.limit, PLAGUEBLOOM, "the Plaguebloom runs out first")
	-- Syndicator: every character's bags, bank and mail
	Syndicator = { API = { GetInventoryInfoByItemID = function(id)
		local have = { [SILVERSAGE] = { 40, 0, 131 }, [PLAGUEBLOOM] = { 0, 40, 91 }, [CRYSTAL_VIAL] = { 3, 0, 0 } }
		local h = have[id] or { 0, 0, 0 }
		return { characters = { { bags = h[1], bank = h[2], mail = 0 }, { bags = 0, bank = 0, mail = h[3] } }, guilds = { { bank = 500 } }, warband = { 0 } }
	end } }
	plan = C.Plan(MONGOOSE, 200)
	check(plan.all, "Syndicator: every character")
	eq(plan.canMake, 65, "171 Silversage, 131 Plaguebloom: 65")
	eq(plan.crafts, 200, "200 crafts")
	eq(plan.buy, 200 * 9100, "buying 200")
	eq(plan.market, 200 * (2 * 1300 + 2 * 2500 + 450), "crafting 200 at market prices")
	local sage, plague, vial = plan.reagents[1], plan.reagents[2], plan.reagents[3]
	eq(sage.need, 400, "400 Silversage"); eq(sage.toBuy, 229, "229 to buy")
	eq(plague.toBuy, 269, "269 Plaguebloom to buy")
	check(vial.vendor, "the vial from a vendor"); eq(vial.toBuy, 197, "197 vials (3 owned)")
	eq(plan.pocket, 229 * 1300 + 269 * 2500 + 197 * 450, "out of pocket: only what you lack")
	plan = C.Plan(MONGOOSE, 60)
	eq(plan.reagents[1].toBuy, 0, "60: the Silversage is there")
	eq(plan.pocket, 0 * 1300 + 0 * 2500 + 57 * 450, "60: only the vials")

	-- opened from the editor's menu, at what the preset being prepared lacks
	local row = ns.ConfigUI.itemRows[1]
	local said, itemTooltip = nil, ns.Widgets.ItemTooltip
	ns.Widgets.ItemTooltip = function(_, _, extra) said = extra end
	row.hover.scripts.OnEnter(row.hover)
	ns.Widgets.ItemTooltip = itemTooltip
	check(said and #said > 0 and not Find(said, "^Craft") and not Find(said, "^Buy"), "the line's tooltip: no craft or buy prices")
	row.hover.scripts.OnMouseUp(row.hover, "RightButton")
	check(WOW.MenuEntry("Craft or buy...").text:find("^|T"), "coins before it")
	WOW.MenuClick("Craft or buy...")
	local f = C.frame
	check(f and f:IsShown(), "the window open")
	eq(f.count:GetText(), "3", "starts at what is missing: 4 to keep, one in the bags")
	f.count:SetText("65"); f.count.scripts.OnTextChanged(f.count, true)
	check(f.canMake.left.text:find("65"), "says it: " .. tostring(f.canMake.left.text))
	check(f.totals.pocket.text:find("|T"), "an out of pocket price")
	check(f.reagents[1].left.text:find("^130 "), "130 Silversage for 65: " .. f.reagents[1].left.text)
	check(f.reagents[1].right.text:find("have 171"), "you have 171")
	check(not f.reagents[4].left:IsShown(), "three reagents only")
	-- a bulk count typed: recomputed
	f.count:SetText("200")
	f.count.scripts.OnTextChanged(f.count, true)
	check(f.reagents[1].right.text:find("229 to buy"), "200: 229 Silversage to buy")
	check(not f.searchReagents:IsEnabled(), "the searches wait for the auction house")
	check(not (f.searchItem.scripts.OnEnter or f.searchReagents.scripts.OnEnter or f.max.scripts.OnEnter), "no tooltip for what a click shows")
	f.max:Click()
	eq(f.count:GetText(), "65", "Make all")
	-- left open in a fight: frozen until it ends (a potion drunk changes the bags)
	local draws = 0
	local draw = C.Draw
	C.Draw = function(...) draws = draws + 1; return draw(...) end
	WOW.state.combat = true
	WOW.Fire("BAG_UPDATE_DELAYED"); WOW.Fire("BAG_UPDATE_DELAYED")
	eq(draws, 0, "not drawn in combat")
	WOW.state.combat = false
	WOW.Fire("PLAYER_REGEN_ENABLED")
	eq(draws, 1, "drawn once after the fight")
	WOW.Fire("PLAYER_REGEN_ENABLED")
	eq(draws, 1, "not again for nothing")
	WOW.Fire("BAG_UPDATE_DELAYED")
	eq(draws, 2, "out of combat: drawn on a bag change")
	C.Draw = draw
	-- each reagent counted once per drawing
	local asked = 0
	local count = C.CountOwned
	C.CountOwned = function(...) asked = asked + 1; return count(...) end
	C.Refresh()
	check(asked <= 3, "three reagents, three lookups: " .. asked)
	C.CountOwned = count
	-- a reagent hovered: on which character it is
	local where = C.Where(SILVERSAGE)
	eq(#where, 2, "two characters have Silversage")
	eq(where[1].mail, 131, "the most first: 131 in a mailbox")
	f.reagents[1].hit.scripts.OnEnter(f.reagents[1].hit)
	check(GameTooltip:IsShown(), "the reagent's tooltip")
	eq(f.reagents[1].hit.id, SILVERSAGE, "on the Silversage")
	-- many characters: ten lines
	local api, names, double, line = Syndicator.API.GetInventoryInfoByItemID, {}, GameTooltip.AddDoubleLine, GameTooltip.AddLine
	Syndicator.API.GetInventoryInfoByItemID = function()
		local chars = {}
		for i = 1, 15 do chars[i] = { character = "Alt" .. i, bags = i, bank = 0, mail = 0 } end
		return { characters = chars, warband = { 3 } }
	end
	GameTooltip.AddDoubleLine = function(_, l) names[#names + 1] = l end
	GameTooltip.AddLine = function(_, l) names[#names + 1] = l end
	f.reagents[1].hit.scripts.OnEnter(f.reagents[1].hit)
	GameTooltip.AddDoubleLine, GameTooltip.AddLine = double, line
	Syndicator.API.GetInventoryInfoByItemID = api
	check(#names == 10 and names[1] == "Warband bank" and names[2] == "Alt15" and names[10] == "and 7 more (Shift: all)", "the most first, then how many more: " .. table.concat(names, ", "))
	check(not f.reagents[4].hit:IsShown(), "no hover on an empty line")
	f:Hide()

	-- a click on a line being prepared at the auction house: the item and
	-- its reagents searched, the window opened
	local searched
	Auctionator.API.v1.MultiSearchAdvanced = function(_, terms) searched = terms end
	C_Item.GetItemNameByID = function(id) return "Item " .. id end
	WOW.Fire("AUCTION_HOUSE_SHOW"); WOW.Advance(1)
	for i, r in ipairs(ns.TrackerUI.rows) do
		if r:IsShown() and r.data and r.data.prep and r.data.id == MONGOOSE then
			local b = CreateFrame("Button"); b.index = i
			ns.RowClicks.PreClick(b, "LeftButton", false)
		end
	end
	check(searched, "searched")
	eq(#searched, 3, "the Mongoose, the Silversage, the Plaguebloom (not the vendor's vial)")
	eq(searched[2].searchString, "Item " .. SILVERSAGE, "the reagents searched")
	check(f:IsShown(), "the window opened")
	check(f.searchReagents:IsEnabled(), "the searches at the auction house")
	searched = nil
	f.count:SetText("200"); f.count.scripts.OnTextChanged(f.count, true)
	f.searchReagents:Click()
	eq(#searched, 2, "the reagents to buy")
	eq(searched[1].quantity, 229, "with the count to buy")
	-- the auction house closed: the window opened there closes with it
	WOW.Fire("AUCTION_HOUSE_CLOSED")
	check(not f:IsShown(), "closed with the auction house")
	-- opened from the editor: it stays
	C.Open(MONGOOSE)
	WOW.Fire("AUCTION_HOUSE_CLOSED")
	check(f:IsShown(), "from the editor: stays")
end
