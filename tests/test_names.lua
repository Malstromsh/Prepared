-- Names the game has not loaded yet: Craft or buy asks for them and is drawn
-- again once when they come; a search or an Auctionator list waits for all
-- of them (2 s at most), never made without one.
local MAJOR, VIAL, SPICES, SANSAM = 13446, 8925, 3713, 13464

function RUN()
	login()
	local ns = ShConsums
	local A, C = ns.Auction, ns.CraftUI
	eq(table.concat(ns.RECIPES[MAJOR][2], ","), VIAL .. ",1," .. SPICES .. ",3," .. SANSAM .. ",1", "Major Healing Potion's recipe")

	local named = { [MAJOR] = "Major Healing Potion", [VIAL] = "Crystal Vial", [SPICES] = "Soothing Spices" }
	local asked = {}
	C_Item.GetItemNameByID = function(id) return named[id] end
	C_Item.RequestLoadItemDataByID = function(id) asked[id] = true end
	local searched, searches = nil, 0
	Auctionator = { API = { v1 = {
		GetAuctionPriceByItemID = function() return 100 end,
		MultiSearchAdvanced = function(_, terms) searched = terms; searches = searches + 1 end,
	} } }
	WOW.Fire("AUCTION_HOUSE_SHOW"); WOW.Advance(1)

	-- the first click: the window says item:id, the search waits
	C.SearchAndOpen(MAJOR)
	local f = C.frame
	check(f:IsShown(), "the window open")
	check(asked[SANSAM], "its name asked for")
	local function Line(id)
		for _, line in ipairs(f.reagents) do
			local t = line.left.text or ""
			if t:find("item:" .. id, 1, true) or (named[id] and t:find(named[id], 1, true)) then return t end
		end
		return ""
	end
	check(Line(SANSAM):find("item:" .. SANSAM, 1, true), "not loaded: item:id (" .. Line(SANSAM) .. ")")
	eq(searches, 0, "no search without its name")
	check(A.Loading(), "waiting for it")
	eq(f.searchItem:GetText(), "Loading...", "Search: Loading...")
	eq(f.searchReagents:GetText(), "Loading...", "Search reagents: Loading...")
	check(not f.searchItem:IsEnabled() and not f.searchReagents:IsEnabled(), "both greyed")

	-- another addon's item, or one the game fails: no redraw
	WOW.Advance(0.5)
	local draws, draw = 0, C.Draw
	C.Draw = function(...) draws = draws + 1; return draw(...) end
	WOW.Fire("GET_ITEM_INFO_RECEIVED", 99999, true); WOW.Advance(0.5)
	eq(draws, 0, "not for another item")
	eq(searches, 0, "still waiting")

	-- it comes: the full search, the window drawn again once
	named[SANSAM] = "Golden Sansam"
	WOW.Fire("GET_ITEM_INFO_RECEIVED", SANSAM, true)
	eq(searches, 1, "searched as it comes")
	local names = {}
	for _, t in ipairs(searched) do names[t.searchString] = true end
	check(names["Major Healing Potion"] and names["Golden Sansam"], "the potion and the sansam searched")
	check(not A.Loading(), "no longer waiting")
	WOW.Fire("GET_ITEM_INFO_RECEIVED", SANSAM, true)
	WOW.Advance(0.5)
	eq(draws, 1, "one redraw for the names")
	check(Line(SANSAM):find("Golden Sansam", 1, true), "its name shown: " .. Line(SANSAM))
	eq(f.searchItem:GetText(), "Search", "Search back")
	check(f.searchItem:IsEnabled(), "and enabled")
	C.Draw = draw

	-- a name that never comes: nothing searched, said once
	named[SANSAM] = nil
	searches = 0
	WOW.chat = {}
	C.SearchReagents()
	eq(searches, 0, "waiting")
	WOW.Advance(2.5)
	eq(searches, 0, "never a search without it")
	check(not A.Loading(), "the wait dropped")
	local said = table.concat(WOW.chat, "\n")
	check(said:find("Names not loaded %(item:" .. SANSAM .. "%): no search made"), "said: " .. said)
	named[SANSAM] = "Golden Sansam"
	WOW.Fire("GET_ITEM_INFO_RECEIVED", SANSAM, true)
	eq(searches, 0, "too late: nothing")

	-- a name the game cannot load: no redraw without end
	C.Open(MAJOR)
	named[SANSAM] = nil
	f.namedFor = nil
	C.Refresh()
	draws = 0
	C.Draw = function(...) draws = draws + 1; return draw(...) end
	for _ = 1, 3 do WOW.Fire("GET_ITEM_INFO_RECEIVED", SANSAM, false); WOW.Advance(0.5) end
	eq(draws, 0, "a failed load: not drawn again")
	C.Draw = draw
	named[SANSAM] = "Golden Sansam"

	-- the tracker's Auctionator list: complete, after its names
	local made
	Auctionator.API.v1.ConvertToSearchString = function(_, term) return term.searchString end
	Auctionator.API.v1.CreateShoppingList = function(_, _, terms) made = terms end
	local raid = ns.Presets.New("Raid")
	ns.Presets.AddItem(raid, MAJOR).want = 10
	named[MAJOR] = nil
	A.ShoppingList(raid)
	eq(made, nil, "the list waits for the potion's name")
	named[MAJOR] = "Major Healing Potion"
	WOW.Fire("GET_ITEM_INFO_RECEIVED", MAJOR, true)
	check(made and made[1] == "Major Healing Potion", "the full list made")
	made = nil
	named[MAJOR] = nil
	WOW.chat = {}
	A.ShoppingList(raid)
	WOW.Advance(2.1)
	eq(made, nil, "no list without it")
	check(table.concat(WOW.chat, "\n"):find("no Auctionator list made"), "said")
	Auctionator = nil
end
