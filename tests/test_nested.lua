-- A reagent made itself (Blackmouth Oil from Oily Blackmouth): its price
-- the cheaper of buying or making it, what your raw ones make counted.
local FREE_ACTION, OIL, FISH, KELP, LEADED, EMPTY = 5634, 6370, 6358, 3820, 3372, 3371
local TITANS, STONESCALE, EEL = 13510, 13423, 13422

local ah, vendor, have = {}, {}, {}

function RUN()
	login()
	local ns = ShConsums
	local A, C = ns.Auction, ns.CraftUI

	-- the recipes of the reagents, from Wowhead's Forever database
	eq(table.concat(ns.RECIPES[OIL][2], ","), "6358,2,3371,1", "Blackmouth Oil: 2 Oily Blackmouth, an Empty Vial")
	eq(ns.RECIPES[STONESCALE][3], 2, "Stonescale Oil: two made")
	check(not ns.RECIPES[7068], "no transmute")

	Auctionator = { API = { v1 = {
		GetAuctionPriceByItemID = function(_, id) return ah[id] end,
		GetVendorPriceByItemID = function(_, id) return vendor[id] end,
	} } }
	Syndicator = { API = { GetInventoryInfoByItemID = function(id)
		return { characters = { { character = "Brioche", bags = have[id] or 0, bank = 0, mail = 0 } }, warband = { 0 } }
	end } }

	-- the oil cheaper made: 2 fish at 1c and a vial (4c) against 3s
	ah[OIL], ah[FISH], ah[KELP], ah[FREE_ACTION] = 300, 1, 400, 1300
	vendor[EMPTY], vendor[LEADED] = 4, 36
	eq(A.MadeCost(OIL), 2 * 1 + 4, "an oil made: 6c")
	local price, made = A.ReagentPrice(OIL)
	eq(price, 6, "the oil at its made price"); check(made, "made")
	local craft = A.CraftCost(FREE_ACTION)
	eq(craft.each, 2 * 6 + 400 + 36, "Free Action with made oil")
	check(craft.reagents[1].viaCraft, "the oil line: made")
	-- bought cheaper: the bought price
	ah[OIL] = 3
	price, made = A.ReagentPrice(OIL)
	eq(price, 3, "bought cheaper"); check(not made, "bought")
	ah[OIL] = 300

	-- your fish count: 106 Oily Blackmouth make 53 oils, 26 Free Action
	have[FISH], have[KELP] = 106, 211
	local plan = C.Plan(FREE_ACTION, 20)
	local oil = plan.reagents[1]
	eq(oil.have, 0, "no oil"); eq(oil.fromRaw, 40, "40 made from your fish"); eq(oil.toBuy, 0, "none to buy")
	eq(plan.canMake, 26, "53 oils make 26")
	eq(plan.pocket, 40 * 4 + 20 * 36, "out of pocket: the empty vials and the leaded ones")
	plan = C.Plan(FREE_ACTION, 30)
	oil = plan.reagents[1]
	eq(oil.fromRaw, 53, "53 from your fish"); eq(oil.toBuy, 7, "7 more")
	eq(plan.pocket, 53 * 4 + 7 * 6 + 30 * 36, "the 7 more made from bought fish")

	-- the window says it; the search asks for the fish
	C_Item.GetItemNameByID = function(id) return "Item " .. id end
	C.Open(FREE_ACTION, 30)
	local f = C.frame
	local right, note = f.reagents[1].right.text, f.reagents[1].note
	check(right:find("have 0|r$"), "the oil line as any other: " .. right)
	check(note:IsShown() and note.text:find("^|cffff993353 to make %(.-%), 7 to make from bought |T.-|t Item " .. FISH), "how it is made, under it: " .. note.text)
	check(not f.reagents[2].note:IsShown(), "no note for the kelp")
	f.reagents[1].hit.scripts.OnEnter(f.reagents[1].hit)
	check(GameTooltip:IsShown(), "the oil's tooltip: where the fish are")
	local searched
	Auctionator.API.v1.MultiSearchAdvanced = function(_, terms) searched = terms end
	WOW.Fire("AUCTION_HOUSE_SHOW"); WOW.Advance(1)
	C.SearchReagents()
	eq(searched[1].searchString, "Item " .. FISH, "the fish searched for the oil")
	eq(searched[1].quantity, 14, "14 fish for 7 oils")
	searched = nil
	C.SearchAndOpen(FREE_ACTION)
	local names = {}
	for _, t in ipairs(searched) do names[t.searchString] = true end
	check(names["Item " .. OIL] and names["Item " .. FISH] and names["Item " .. KELP], "the oil, its fish, the kelp searched")
	check(not names["Item " .. LEADED], "not the vial")

	-- the Flask of the Titans: Stonescale Oil, two per eel
	ah[STONESCALE], ah[EEL] = 500, 100
	eq(A.MadeCost(STONESCALE), (100 + 36) / 2, "a Stonescale Oil made: half an eel and half a vial")
	have[EEL] = 5
	eq(C.CanMake(STONESCALE), 10, "5 eels make 10 oils")

	-- a vial not yet seen at a vendor: never short in what you can make,
	-- at its list price, not at the auction house's (sold dearer there)
	vendor[EMPTY] = nil
	ah[EMPTY], ah[8925] = 500, 9000
	check(A.FromVendor(EMPTY), "the Empty Vial is a vendor's")
	eq(C.CanMake(OIL), 53, "the fish still make 53")
	local p, source = A.UnitPrice(EMPTY)
	eq(p, 4, "the Empty Vial at its list price"); eq(source, "vendor", "a vendor's")
	eq(A.UnitPrice(8925), 500, "the Crystal Vial at 5s, not the auction house's 90s")
	vendor[8925] = 450
	eq(A.UnitPrice(8925), 450, "the vendor's noted price first (a reputation discount)")

	-- the vendors' drinks and Winter Veil goods, not yet seen at a vendor and
	-- none owned: never what runs out, never searched, at their list price
	for _, v in ipairs({ { 1205, 100, 249867, 3357 }, { 1708, 200, 249868, 3818 }, { 1645, 400, 249869, 8838 }, { 8766, 800, 249870, 13465 },
		{ 2894, 50, 2888, 2886 }, { 17194, 2, 17197, 6889 }, { 17196, 50, 17198, 6889 } }) do
		local id, list, dish, other = v[1], v[2], v[3], v[4]
		have[other], ah[id] = 10, 9000
		local recipe, per = ns.RECIPES[dish][2], nil
		for i = 1, #recipe, 2 do if recipe[i] == other then per = recipe[i + 1] end end
		local n, limit = C.CanMake(dish)
		eq(n, 10 / per, "item " .. id .. ": does not limit"); eq(limit, other, "item " .. id .. ": the other reagent runs out")
		p, source = A.UnitPrice(id)
		eq(p, list, "item " .. id .. ": its list price"); eq(source, "vendor", "item " .. id .. ": a vendor's")
		for _, b in ipairs(C.Plan(dish, 20).shopping) do
			if b.id == id then check(b.vendor, "item " .. id .. ": bought at a vendor") end
		end
		have[other], ah[id] = nil, nil
	end
	for id, list in pairs({ [2880] = 100, [17034] = 200, [17035] = 400 }) do
		ah[id] = 9000
		p, source = A.UnitPrice(id)
		eq(p, list, "item " .. id .. ": its list price"); eq(source, "vendor", "item " .. id .. ": a vendor's")
		ah[id] = nil
	end
	have[2841] = 10
	eq(C.CanMake(4371), 5, "10 Bronze Bars make 5 tubes, without a Weak Flux")
	have[2841] = nil
	-- Volatile Rum: a limited stock in Dire Maul, it does run out
	have[4625] = 10
	local n, limit = C.CanMake(9061)
	eq(n, 0, "no rum, no Goblin Rocket Fuel"); eq(limit, 9260, "the rum runs out")
	have[4625] = nil

	-- the Crystal Charge: a quest's hand-in, 10 red and 10 yellow crystals for 6
	local CHARGE, RED, YELLOW = 11566, 11186, 11188
	local r = ns.RECIPES[CHARGE]
	eq(r[1], 0, "no profession"); eq(r[3], 6, "6 each time"); eq(r[4], 4385, "the quest")
	have[RED], have[YELLOW] = 200, 200
	ah[RED], ah[YELLOW] = 50, 80
	local plan = C.Plan(CHARGE, 20)
	eq(plan.canMake, 120, "200 of each: 20 hand-ins, 120 charges")
	eq(plan.crafts, 4, "20 charges: 4 hand-ins")
	eq(A.CraftCost(CHARGE).each, (10 * 50 + 10 * 80) / 6, "a charge: a sixth of 20 crystals")
	local found
	for _, l in ipairs(A.CraftLines(CHARGE)) do if l[1]:find("quest's hand%-in") then found = true end end
	check(found, "the tooltip says it is a quest")
	C.Open(CHARGE)
	check(f.canMake.left.text:find("6 each time"), "the window says it")
	C.Open(FREE_ACTION)
	check(not f.canMake.left.text:find("each time"), "not for a craft")

	-- the Jujus: Witch Doctor Mau'ari's, 3 E'ko for 3 (Juju Power: Winterfall E'ko)
	local JUJU, EKO = 12451, 12431
	r = ns.RECIPES[JUJU]
	check(r[1] == 0 and r[2][1] == EKO and r[2][2] == 3 and r[3] == 3 and r[4] == 4802, "Juju Power: 3 Winterfall E'ko, quest 4802")
	check(ns.RECIPES[12460][2][1] == 12436 and ns.RECIPES[12450][2][1] == 12430, "Juju Might: Frostmaul E'ko; Juju Flurry: Frostsaber E'ko")
	have[EKO], ah[EKO] = 10, 1500
	plan = C.Plan(JUJU, 6)
	eq(plan.canMake, 9, "10 E'ko: 3 hand-ins, 9 Jujus")
	eq(A.CraftCost(JUJU).each, 1500, "a Juju: an E'ko")
	C.Open(JUJU)
	check(f.canMake.left.text:find("3 each time"), "the window says it")
	-- Blasted Lands' buffs: hand-ins too, and a section of their own in Other
	r = ns.RECIPES[8410]
	check(r and r[1] == 0 and r[2][1] == 8391 and r[2][2] == 3 and r[3] == 1, "R.O.I.D.S.: 3 Snickerfang Jowls, 2 lungs, 1 pincer, for one")
	eq(ns.Catalog.Section(ns.Catalog.Get(8410)), "Blasted Lands buffs (one of each)", "its section")
	eq(#ns.Catalog.Sections(ns.Catalog.Get(8410)), 1, "in that section only")
	local labels = {}
	for _, s in ipairs(ns.ConfigUI.PickerSections(ns.Catalog.List("other", true, true))) do labels[#labels + 1] = s.label end
	check(labels[1] == "Blasted Lands buffs (one of each)", "first in Other: " .. table.concat(labels, ", "))
	-- all seven in the catalog (Power and Might from WoWSims, the others added)
	for _, id in ipairs({ 12450, 12451, 12455, 12457, 12458, 12459, 12460 }) do
		check(ns.Catalog.Get(id) and C.Has(id), "Juju in the catalog with its hand-in: " .. id)
	end
	eq(ns.Catalog.Get(12458).st["Intellect"], 30, "Juju Guile: Intellect +30")
	eq(ns.Catalog.Get(12450).k, "potion", "Juju Flurry: used on a pull, as a potion")
	eq(ns.Catalog.Get(12459).k, "potion", "Juju Escape too")
	check(not ns.Tracker.BUFF_KINDS[ns.Catalog.Get(12450).k], "Juju Flurry: not a buff to keep up")
	eq(ns.StatText("Attack speed +3% for 20 sec"), "Attack speed +3% for 20 sec", "its text")
	-- the quantity's mouse wheel: 3 at a time, on the multiples of 3
	f.count:SetText("20")
	f.count.scripts.OnMouseWheel(f.count, 1)
	eq(f.count:GetText(), "21", "up to the next multiple of 3")
	f.count.scripts.OnMouseWheel(f.count, 1)
	eq(f.count:GetText(), "24", "3 more")
	f.count.scripts.OnMouseWheel(f.count, -1)
	eq(f.count:GetText(), "21", "3 less")
	check(f.reagents[1].left.text:find("Winterfall E'ko") or f.reagents[1].left.text:find(tostring(EKO)) or f.reagents[1].left.text:find("^6 "), "its E'ko listed: " .. tostring(f.reagents[1].left.text))
	-- unique: the quantity at one, and kept there
	C.Open(8411)
	eq(f.count:GetText(), "1", "Lung Juice Cocktail: one, not 20")
	WOW.items[12451] = { name = "Juju Power", stack = 20 }
	C.Open(12451)
	eq(f.count:GetText(), "21", "a Juju: a stack, 21, not 20 (3 a hand-in)")
	C.Open(8411)
	f.count.scripts.OnMouseWheel(f.count, 1)
	eq(f.count:GetText(), "2", "the mouse wheel: more, for the next raids")
	-- preparing it: the Auctionator list asks what the missing one needs
	local bl = ns.Presets.New("Blasted Lands")
	ns.Presets.AddItem(bl, 8411).want = 1 -- unique: one (from its tooltip in the game)
	ns.Presets.SetPreparing(bl.id); WOW.Advance(1)
	have[8392] = 1
	searched = nil
	C.SearchAndOpen(8411)
	local q = {}
	for _, t in ipairs(searched or {}) do q[t.searchString] = t.quantity end
	eq(q["Item 8411"], 1, "the cocktail: one")
	eq(q["Item 8392"], 2, "the lungs: 3, one in the bags")
	eq(q["Item 8393"], 2, "the pincers: 2")
	eq(q["Item 8394"], 1, "the brain: 1")
	eq(f.count:GetText(), "1", "the window at one")
end
