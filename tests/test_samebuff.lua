-- Foods giving the same buff: compared in the craft or buy window and its
-- tooltip lines, searched together at the auction house.
local DUMPLINGS, BRUSCITTI, STAG_STEAK, FLANK, SWIFTSTRIKE = 20452, 250070, 250071, 250069, 250072
local STAG_MEAT, BEAR_FLANK, SOOTHING = 5471, 3404, 3713

local ah, vendor = {}, {}

function RUN()
	login()
	local ns = ShConsums
	local C = ns.CraftUI

	-- the same buff: the other Well Fed foods with the same stats
	local same = ns.Catalog.SameBuff(DUMPLINGS)
	local set = {}
	for _, id in ipairs(same) do set[id] = true end
	check(set[BRUSCITTI] and set[STAG_STEAK], "Strength +20: Bruscitti and Stag Steak")
	check(not set[DUMPLINGS], "not itself")
	check(not set[FLANK], "not the Agility food")
	eq(#ns.Catalog.SameBuff(21151), 0, "a rum: none")
	eq(#ns.Catalog.SameBuff(13452), 0, "an elixir: none")
	local list = C.SameBuffList(DUMPLINGS)
	check(#list >= 3 and #list == #same + 1, "the list: itself and the others")

	-- prices: the Stag Steak crafted from the stag meat you have is the cheapest
	Auctionator = { API = { v1 = {
		GetAuctionPriceByItemID = function(_, id) return ah[id] end,
		GetVendorPriceByItemID = function(_, id) return vendor[id] end,
	} } }
	ah[DUMPLINGS], ah[BRUSCITTI], ah[STAG_STEAK] = 2500, 1800, 2000
	ah[STAG_MEAT], vendor[SOOTHING] = 200, 144
	WOW.state.bags[STAG_MEAT] = 281
	local stag = C.Compare(STAG_STEAK)
	eq(stag.craft, 3 * 200 + 4 * 144, "the Stag Steak crafted: 3 meat, 4 spices")
	eq(stag.canMake, 93, "281 meat make 93")
	eq(C.Compare(DUMPLINGS).craft, nil, "the Dumplings: no price for their reagents")
	local lines = ns.Auction.CraftLines(DUMPLINGS)
	local found
	for _, l in ipairs(lines) do if l[1]:find("^Cheaper, same buff") then found = l[1] end end
	check(found and found:find("Steaming Stag Steak") or found and found:find("item:" .. STAG_STEAK), "the cheaper one named: " .. tostring(found))

	-- the window: a "Same buff" block, a click switches to another one
	C_Item.GetItemNameByID = function(id) return ns.Catalog.Get(id) and ns.Catalog.Get(id).n or ("Item " .. id) end
	check(C.Open(DUMPLINGS), "opened")
	local f = C.frame
	check(f.sameTitle:IsShown(), "the block shown")
	local rows = {}
	for _, b in ipairs(f.same) do if b:IsShown() then rows[b.id] = b end end
	check(rows[DUMPLINGS] and rows[STAG_STEAK] and rows[BRUSCITTI], "a line each")
	check(rows[STAG_STEAK].cols[2].text:find("66dd66"), "the cheapest craft green")
	check(rows[BRUSCITTI].cols[1].text:find("66dd66"), "the cheapest buy green")
	check(rows[STAG_STEAK].cols[3].text:find("93"), "93 you can make")
	check(rows[DUMPLINGS].name.text:find("ffd100"), "the one shown in gold")
	rows[STAG_STEAK]:Click()
	eq(f.id, STAG_STEAK, "switched to the Stag Steak")
	check(f.name.text == "Steaming Stag Steak", "its name on top")

	-- an elixir: no block
	C.Open(13452)
	check(not f.sameTitle:IsShown(), "no block for an elixir")
	local any = false
	for _, b in ipairs(f.same) do any = any or b:IsShown() end
	check(not any, "no line")

	-- at the auction house: the food and the same buff ones searched together
	local searched
	Auctionator.API.v1.MultiSearchAdvanced = function(_, terms) searched = terms end
	WOW.Fire("AUCTION_HOUSE_SHOW"); WOW.Advance(1)
	C.SearchAndOpen(DUMPLINGS)
	local names = {}
	for _, t in ipairs(searched or {}) do names[t.searchString] = true end
	check(names["Smoked Desert Dumplings"] and names["Bear Bruscitti"] and names["Steaming Stag Steak"], "the three foods searched")
	eq(f.id, DUMPLINGS, "the window on it")
	searched = nil
	f.searchItem.scripts.OnEnter(f.searchItem)
	f.searchReagents.scripts.OnEnter(f.searchReagents)
	f.searchItem:Click()
	eq(#searched, #list, "Search the consumable: with the same buff ones")
end
