-- ShConsums - Auction
-- Auctionator, when installed (its API v1): the price of what is left to get
-- while preparing a preset, and that list as an Auctionator shopping list
-- (its Shopping tab buys it in one go, with the counts).
local _, ns = ...
local L = ns.L -- the client's language (Locales.lua)

local Auction = {}
ns.Auction = Auction

local CALLER = "ShConsums"

local function API() return Auctionator and Auctionator.API and Auctionator.API.v1 end

function Auction.Available() return API() ~= nil end

-- The lowest buyout Auctionator last saw for an item, in copper, or nil.
function Auction.Price(id)
	local api = API()
	if not (api and api.GetAuctionPriceByItemID) then return nil end
	local ok, price = pcall(api.GetAuctionPriceByItemID, CALLER, id)
	return ok and tonumber(price) or nil
end

-- What is left to get for a preset: its cost (copper) and how many of its
-- lines have no price known.
function Auction.Cost(p, forKey)
	local total, unknown = 0, 0
	for _, r in ipairs(ns.Presets.Shopping(p, forKey)) do
		if r.toGet > 0 and not r.untradable then
			local price = Auction.Price(r.id)
			if price then total = total + price * r.toGet else unknown = unknown + 1 end
		end
	end
	return total, unknown
end

-- "12 30 5" with the game's gold, silver and copper coin icons (the
-- empty parts left out; Forever has no GetCoinTextureString).
local COIN = "|TInterface\\MoneyFrame\\UI-%sIcon:%d:%d:2:0|t"
function Auction.Money(copper, size)
	copper = math.floor((copper or 0) + 0.5)
	size = size or 12
	local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
	local parts = {}
	if g > 0 then parts[#parts + 1] = g .. COIN:format("Gold", size, size) end
	if s > 0 then parts[#parts + 1] = s .. COIN:format("Silver", size, size) end
	if c > 0 or #parts == 0 then parts[#parts + 1] = c .. COIN:format("Copper", size, size) end
	return table.concat(parts, " ")
end

-- Days since Auctionator last saw the item at the auction house (0:
-- today), nil when not within 21 days or without Auctionator.
function Auction.PriceAge(id)
	local api = API()
	if not (api and api.GetAuctionAgeByItemID) then return nil end
	local ok, days = pcall(api.GetAuctionAgeByItemID, CALLER, id)
	return ok and tonumber(days) or nil
end

-- Runs fn once the game knows every name of ids: at once when it does,
-- else when the last one comes (GET_ITEM_INFO_RECEIVED), each asked for
-- (Catalog.GameName). One wait at a time: a new one replaces it. Not there
-- after 2 seconds: nothing done, said in the chat (what: "search", "list").
-- Never a search or a list without some of them.
local waiting -- { ids = { [id] = true }, fn, what }
local loadingListeners = {}
local WAIT = 2

function Auction.Loading() return waiting ~= nil end
function Auction.OnLoading(fn) loadingListeners[#loadingListeners + 1] = fn end
local function LoadingChanged()
	for _, fn in ipairs(loadingListeners) do ns.SafeCall("auction names loading", fn) end
end

-- The ids the game has no name for yet (asked for).
local function Unnamed(ids)
	local out = {}
	for id in pairs(ids) do
		if not ns.Catalog.GameName(id) then out[#out + 1] = id end
	end
	table.sort(out)
	return out
end

function Auction.WhenNamed(ids, fn, what)
	local set = {}
	for _, id in ipairs(ids) do set[id] = true end
	if #Unnamed(set) == 0 then
		if waiting then waiting = nil; LoadingChanged() end
		return fn()
	end
	local wait = { ids = set, fn = fn, what = what }
	waiting = wait
	LoadingChanged()
	C_Timer.After(WAIT, function()
		if waiting ~= wait then return end
		waiting = nil
		LoadingChanged()
		local names = {}
		for _, id in ipairs(Unnamed(set)) do names[#names + 1] = "item:" .. id end
		ns.Print(what == "list" and L["Names not loaded (%s): no Auctionator list made."]
			or L["Names not loaded (%s): no search made."], table.concat(names, ", "))
	end)
	return nil
end

function Auction.OnItemInfo(_, id)
	id = tonumber(id)
	local wait = waiting
	if not (wait and id and wait.ids[id]) then return end
	if #Unnamed(wait.ids) > 0 then return end
	waiting = nil
	LoadingChanged()
	wait.fn()
end

local function Ids(list)
	local ids = {}
	for _, it in ipairs(list) do ids[#ids + 1] = it.id end
	return ids
end

-- Searches several items at once (Auctionator's Shopping tab, exact names,
-- the counts given): { { id, quantity }, ... }, once all their names are
-- known. Without Auctionator, the game's search for the first one.
local function SearchNow(list)
	local terms, names = {}, {}
	for _, it in ipairs(list) do
		local name = ns.Catalog.GameName(it.id)
		if name then
			terms[#terms + 1] = { searchString = name, isExact = true, quantity = it.quantity }
			names[#names + 1] = name
		end
	end
	if #terms == 0 then return false end
	local api = API()
	if api and api.MultiSearchAdvanced and pcall(api.MultiSearchAdvanced, CALLER, terms) then return true end
	if api and api.MultiSearchExact and pcall(api.MultiSearchExact, CALLER, names) then return true end
	return Auction.SearchNamed(list[1].id)
end

function Auction.SearchMany(list)
	if #list == 0 then return false end
	return Auction.WhenNamed(Ids(list), function() return SearchNow(list) end, "search")
end

-- The preset's lines left to get as the Auctionator shopping list
-- "Prepared: <preset>" (replaced if there; searched at once at the AH).
-- The auction house's window is open (TrackerUI follows its events).
function Auction.IsOpen() return ns.TrackerUI ~= nil and ns.TrackerUI.auctionOpen == true end

-- How many of an item are left to buy for the preparation, or nil.
local function ToBuy(id)
	local p = ns.Presets.Preparing()
	if not p then return nil end
	for _, r in ipairs(ns.Presets.Shopping(p, ns.Presets.PreparingFor())) do
		if r.id == id and (r.toGet or 0) > 0 then return r.toGet end
	end
end
Auction.ToBuy = ToBuy

-- Searches an item at the open auction house: Auctionator's Shopping tab
-- (with the count left to buy, as in the list), else the game's own search.
function Auction.Search(id)
	local canMove, why = ns.Catalog.Tradable(id)
	if canMove == false then
		return ns.Print(L["%s is not sold at the auction house (%s)."], ns.Catalog.Name(id),
			why == "conjured" and L["conjured"] or (why == "quest" and L["a quest item"] or L["binds when picked up"]))
	end
	return Auction.WhenNamed({ id }, function() return Auction.SearchNamed(id) end, "search")
end

function Auction.SearchNamed(id)
	local name = ns.Catalog.GameName(id)
	if not name then return false end
	local api = API()
	if api and api.MultiSearchAdvanced
		and pcall(api.MultiSearchAdvanced, CALLER, { { searchString = name, isExact = true, quantity = ToBuy(id) } }) then
		return true
	end
	if api and api.MultiSearchExact and pcall(api.MultiSearchExact, CALLER, { name }) then return true end
	local modern = AuctionHouseFrame and AuctionHouseFrame.SearchBar
	if modern and modern.SetSearchText and modern.StartSearch then
		modern:SetSearchText(name)
		return pcall(modern.StartSearch, modern)
	end
	if BrowseName and AuctionFrameBrowse_Search then
		if AuctionFrameTab1 and AuctionFrameTab_OnClick then pcall(AuctionFrameTab_OnClick, AuctionFrameTab1) end
		BrowseName:SetText(name)
		return pcall(AuctionFrameBrowse_Search)
	end
	return false
end

-- The shopping list made for the preparation, removed when it ends (one
-- list at a time, no leftovers in Auctionator).
-- Auctionator's list manager (not its public API, which cannot make a
-- temporary list nor delete one): nil when it is not there as expected.
local function Lists()
	local m = Auctionator and Auctionator.Shopping and Auctionator.Shopping.ListManager
	if m and m.Create and m.GetByName and m.GetIndexForName and m.Delete then return m end
end

function Auction.DropList()
	local list = ns.char.auctionList
	if not list then return end
	ns.char.auctionList = nil
	local m = Lists()
	if m then pcall(function() if m:GetIndexForName(list) then m:Delete(list) end end) end
end

-- A temporary list (Auctionator does not save it: gone at the next
-- reload), else through the public API (saved, replaced each time).
local function MakeList(api, name, terms)
	local m = Lists()
	if m and pcall(function()
		if m:GetIndexForName(name) then m:Delete(name) end
		m:Create(name, true)
		m:GetByName(name):AppendItems(terms)
	end) then
		-- shown in the Shopping tab as the API's lists are
		local bus, events = Auctionator.EventBus, Auctionator.Shopping.Events
		if bus and events and events.ListImportFinished then
			pcall(function()
				bus:RegisterSource(MakeList, "ShConsums list"):Fire(MakeList, events.ListImportFinished, name):UnregisterSource(MakeList)
			end)
		end
		return true
	end
	return pcall(api.CreateShoppingList, CALLER, name, terms)
end

function Auction.ShoppingList(p, forKey)
	local api = API()
	if not (api and api.CreateShoppingList and api.ConvertToSearchString) then
		return ns.Print(L["Auctionator is not installed."])
	end
	local rows = {}
	for _, r in ipairs(ns.Presets.Shopping(p, forKey)) do
		if r.toGet > 0 and not r.untradable then rows[#rows + 1] = r end
	end
	if #rows == 0 then return ns.Print(L["nothing to buy for %s."], p.name) end
	return Auction.WhenNamed(Ids(rows), function()
		local terms = {}
		for _, r in ipairs(rows) do
			terms[#terms + 1] = api.ConvertToSearchString(CALLER, { searchString = ns.Catalog.GameName(r.id), isExact = true, quantity = r.toGet })
		end
		local list = ns.DISPLAY_NAME .. ": " .. p.name
		if forKey then list = list .. " (" .. (ns.db.chars[forKey].name or forKey) .. ")" end
		local ok, err = MakeList(api, list, terms)
		if not ok then return ns.Print(L["Auctionator refused the list: %s"], tostring(err)) end
		ns.char.auctionList = list
	end, "list")
end

-------------------------------------------------------------------------------
-- What a preset costs: a full buff, a death, an hour (farming)
-------------------------------------------------------------------------------
-- Prices: what a vendor sells it for (noted at the vendor: the game only
-- gives the sell price elsewhere), else Auctionator's last scan.
Auction.name = "Auction"

-- Every item a recipe of Recipes.lua uses (the vials, the spices...).
local reagents
local function IsReagent(id)
	if not reagents then
		reagents = {}
		for _, r in pairs(ns.RECIPES or {}) do
			for i = 1, #r[2], 2 do reagents[r[2][i]] = true end
		end
	end
	return reagents[id] == true
end

-- A merchant's line: price, how many for it, how many left (-1: no limit),
-- asks for something else than money. The modern client only has the
-- C_MerchantFrame one.
local function MerchantItem(i)
	if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
		local info = C_MerchantFrame.GetItemInfo(i)
		if not info then return nil end
		return info.price, info.stackCount, info.numAvailable, info.hasExtendedCost
	end
	local _, _, price, quantity, available, _, _, extendedCost = GetMerchantItemInfo(i)
	return price, quantity, available, extendedCost
end

-- What is sold without a stock limit only, as Auctionator does: the few
-- herbs a merchant has do run out.
local function NoteVendorPrices()
	if not (GetMerchantNumItems and GetMerchantItemLink) then return end
	if not (GetMerchantItemInfo or (C_MerchantFrame and C_MerchantFrame.GetItemInfo)) then return end
	ns.db.vendorPrices = ns.db.vendorPrices or {}
	for i = 1, (tonumber(GetMerchantNumItems()) or 0) do
		local link = GetMerchantItemLink(i)
		local id = link and tonumber(link:match("item:(%d+)"))
		if id and (ns.Catalog.Get(id) or IsReagent(id)) then
			local price, quantity, available, extendedCost = MerchantItem(i)
			price, quantity = tonumber(price), tonumber(quantity) or 1
			if price and price > 0 and quantity > 0 and available == -1 and not extendedCost then
				ns.db.vendorPrices[id] = price / quantity
			end
		end
	end
	if ns.ConfigUI and ns.ConfigUI.Refresh then ns.ConfigUI.Refresh() end
end

function Auction.OnLogin()
	-- up to 0.6.0-beta.7 limited stocks were noted too, and nothing tells
	-- them apart: emptied once, noted again at the next merchants
	if not ns.db.vendorPricesUnlimited then
		ns.db.vendorPrices, ns.db.vendorPricesUnlimited = nil, true
	end
	ns.On("MERCHANT_SHOW", function() ns.SafeCall("vendor prices", NoteVendorPrices) end)
	ns.On("MERCHANT_UPDATE", function() ns.SafeCall("vendor prices", NoteVendorPrices) end)
	ns.On("GET_ITEM_INFO_RECEIVED", Auction.OnItemInfo)
end
ns.RegisterModule(Auction)

-- What a vendor sells an item for as Auctionator noted it (it notes every
-- merchant's list), or nil.
local function AuctionatorVendorPrice(id)
	local api = API()
	if not (api and api.GetVendorPriceByItemID) then return nil end
	local ok, price = pcall(api.GetVendorPriceByItemID, CALLER, id)
	price = ok and tonumber(price) or nil
	return price and price > 0 and price or nil
end

-- What vendors sell, even before their price is noted: the vials, the
-- cooking spices, the water, milk and juices (never short in "what you can make",
-- never searched at the auction house, where some sell them dearer). The
-- numbers: the list price (before a reputation discount), used until the
-- vendor's is noted. Only what is sold without a stock limit: not Volatile
-- Rum (9260), a few at a time in Dire Maul.
local VENDOR_SOLD = { [3371] = 4, [3372] = 40, [8925] = 500, [18256] = 6000, [3713] = 160,
	[2678] = true, [2692] = true, [159] = true, [1179] = true, [4536] = true, [2596] = true,
	[1205] = 100, [1708] = 200, [1645] = 400, [8766] = 800, -- Melon Juice, Sweet Nectar, Moonberry Juice, Morning Glory Dew
	[2894] = 50, [17194] = 2, [17196] = 50, -- Rhapsody Malt, Holiday Spices, Holiday Spirits (Winter Veil)
	[2880] = 100, [17034] = 200, [17035] = 400 } -- Weak Flux, Maple Seed, Stranglethorn Seed

-- One item's price (copper): the vendor's when known, else the auction
-- house's; second value: where it comes from ("vendor", "auction").
function Auction.UnitPrice(id)
	local vendor = ns.db and ns.db.vendorPrices and ns.db.vendorPrices[id] or AuctionatorVendorPrice(id)
	if vendor then return vendor, "vendor" end
	if type(VENDOR_SOLD[id]) == "number" then return VENDOR_SOLD[id], "vendor" end
	local ah = Auction.Price(id)
	if ah then return ah, "auction" end
	return nil
end

-- What is bought for its buff, how long that lasts by default (seconds),
-- and whether it stays on through a death (the flask; what is on the
-- weapon).
local COST_KINDS = {
	elixir = { 3600 }, flask = { 7200, true }, food = { 900 }, scroll = { 1800 },
	weapon = { 1800, true }, imbue = { 1800, true }, other = { 1800 },
}
Auction.COST_KINDS = COST_KINDS

-- The buff's length: the one on the character when it is up, else the
-- kind's usual length.
local function BuffLength(c)
	local snap = ns.Tracker and ns.Tracker.snapshot or {}
	local rec = c.k == "food" and snap.wellFed or (c.b and snap.auras and snap.auras[c.b])
	local d = rec and tonumber(rec.duration)
	if d and d > 60 then return d end
	if ns.Catalog.BLASTED_LANDS and ns.Catalog.BLASTED_LANDS[c.id] then return 3600 end -- an hour
	return COST_KINDS[c.k][1]
end

-- What buying one costs (copper) and where ("vendor", "auction"); a quest's
-- hand-in (the Jujus, Blasted Lands' buffs): what its parts cost, bought,
-- though the item itself is not sold ("handin"). nil when no price is known,
-- nil and "untradable" for what is never bought.
function Auction.BuyPrice(id)
	local recipe = ns.RECIPES and ns.RECIPES[id]
	local handIn = recipe and recipe[1] == 0 and Auction.CraftCost(id)
	if ns.Catalog.Tradable(id) == false and not handIn then return nil, "untradable" end
	local price, source = Auction.UnitPrice(id)
	if not price and handIn then return handIn.each, "handin" end
	return price, source
end

-- What a full rebuff uses, for the costs: the entries whose buff is bought, a
-- stone or an oil once for each hand it goes on (the weapons in hand now), and
-- of those that do not stack (two flasks) the first of the preset only. In
-- light mode, those marked Light alone, as the rebuff button.
local function CostEntries(p)
	local out, entries, light = {}, ns.Tracker.Entries(p), ns.Presets.LightMode(p)
	for _, e in ipairs(entries) do
		local c = (e.light or not light) and ns.Catalog.Get(e.id)
		local used = c and COST_KINDS[c.k] ~= nil and not ns.Tracker.Unfit(e, entries)
		for _, o in ipairs(used and out or {}) do
			if ns.Presets.Clash(e, o) then used = false break end
		end
		if used then out[#out + 1] = e end
	end
	return out
end

-- { buff, death, hour (copper), lines = { { id, n (2: one a hand), price (of
-- the n), source, length, stays (on death) } }, unknown = { ids }, untradable =
-- { ids } }: what buying costs (crafting: the Craft or buy window)
function Auction.PresetCost(p)
	local out = { buff = 0, death = 0, hour = 0, lines = {}, unknown = {}, untradable = {} }
	local count, ids = {}, {}
	for _, e in ipairs(CostEntries(p)) do
		if not count[e.id] then ids[#ids + 1] = e.id end
		count[e.id] = (count[e.id] or 0) + 1
	end
	for _, id in ipairs(ids) do
		local c, n = ns.Catalog.Get(id), count[id]
		local each, source = Auction.BuyPrice(id)
		if source == "untradable" then
			table.insert(out.untradable, id)
		elseif not each then
			table.insert(out.unknown, id)
		else
			local price, length, stays = each * n, BuffLength(c), COST_KINDS[c.k][2] == true
			out.buff = out.buff + price
			if not stays then out.death = out.death + price end
			out.hour = out.hour + price * 3600 / length
			table.insert(out.lines, { id = id, n = n, price = price, source = source, length = length, stays = stays })
		end
	end
	return out
end

-- Rounded for a glance, without hiding what matters: whole gold from 100
-- gold, else gold and silver (1g 60s stays 1g 60s, not 2g); no copper.
function Auction.ShortMoney(copper, size)
	copper = copper or 0
	if copper >= 1000000 then copper = math.floor(copper / 10000 + 0.5) * 10000
	else copper = math.max(math.floor(copper / 100 + 0.5), copper > 0 and 1 or 0) * 100 end
	return Auction.Money(copper, size)
end

-------------------------------------------------------------------------------
-- Craft or buy: a consumable made from its reagents (Recipes.lua, from
-- Wowhead's Forever database) against its price
-------------------------------------------------------------------------------
function Auction.FromVendor(id)
	local _, source = Auction.UnitPrice(id)
	return source == "vendor" or VENDOR_SOLD[id] ~= nil
end

-- What the player does for a consumable, kept for each one (all characters):
-- crafts it unless told to buy it. False when it is never sold (bound).
function Auction.CanBuy(id) return ns.Catalog.Tradable(id) ~= false end
function Auction.Buying(id)
	return ns.settings.craftBuy ~= nil and ns.settings.craftBuy[id] == true and Auction.CanBuy(id)
end
function Auction.SetBuying(id, buy)
	local set = ns.settings.craftBuy or {}
	set[id] = buy and true or nil
	ns.settings.craftBuy = next(set) and set or nil
end

-- A reagent the player may make or buy ready made (the vendors' are bought).
function Auction.Makeable(id)
	return ns.RECIPES ~= nil and ns.RECIPES[id] ~= nil and not Auction.FromVendor(id)
end
-- The choice for such a reagent, kept for it in every recipe: "make", "buy",
-- or nil (the cheaper).
function Auction.ReagentWay(id) return ns.settings.reagentWays and ns.settings.reagentWays[id] or nil end
function Auction.SetReagentWay(id, way)
	local set = ns.settings.reagentWays or {}
	set[id] = way
	ns.settings.reagentWays = next(set) and set or nil
end

-- A reagent that is made itself (Blackmouth Oil from Oily Blackmouth): what
-- making one costs, each of its own reagents bought or made in turn (the
-- bomb's casing from bars, the bars from ore), or nil. path: the recipes
-- being followed, so that none is followed twice; MAX_DEPTH recipes at most
-- (the deepest chain of Recipes.lua has 4).
Auction.MAX_DEPTH = 6
local ReagentPrice

local function MadeCost(id, path)
	local r = ns.RECIPES and ns.RECIPES[id]
	if not r or path[id] or path.n >= Auction.MAX_DEPTH then return nil end
	path[id], path.n = true, path.n + 1
	local total = 0
	for i = 1, #r[2], 2 do
		local price = ReagentPrice(r[2][i], path)
		if not price then total = nil break end
		total = total + price * r[2][i + 1]
	end
	path[id], path.n = nil, path.n - 1
	return total and total / (r[3] or 1)
end
function Auction.MadeCost(id) return MadeCost(id, { n = 0 }) end

-- A reagent's price: bought, or made when that is cheaper, unless the player
-- chose; second value: true when made.
function ReagentPrice(id, path)
	local buy, way = Auction.UnitPrice(id), Auction.ReagentWay(id)
	if way == "buy" then return buy, false end
	local made = MadeCost(id, path)
	-- (a recipe already being followed cannot be: bought)
	if way == "make" and ns.RECIPES[id] and not path[id] and path.n < Auction.MAX_DEPTH then return made, true end
	if made and (not buy or made < buy) then return made, true end
	return buy, false
end
function Auction.ReagentPrice(id) return ReagentPrice(id, { n = 0 }) end

-- { each = copper for one (nil when a reagent has no price), made = made
-- per craft, reagents = { { id, count, price, viaCraft } }, missing = {
-- ids without a price } }, or nil when no profession makes it.
function Auction.CraftCost(id)
	local r = ns.RECIPES and ns.RECIPES[id]
	if not r then return nil end
	local out = { made = r[3] or 1, reagents = {}, missing = {} }
	local total = 0
	local path = { n = 1, [id] = true }
	for i = 1, #r[2], 2 do
		local reagent, count = r[2][i], r[2][i + 1]
		local price, viaCraft = ReagentPrice(reagent, path)
		table.insert(out.reagents, { id = reagent, count = count, price = price, viaCraft = viaCraft })
		if price then total = total + price * count else table.insert(out.missing, reagent) end
	end
	if #out.missing == 0 then out.each = total / out.made end
	return out
end

-- The tooltip lines of craft or buy ({ text, r, g, b, right }), empty when
-- no profession makes it or no price is known at all. Its reagents: in the Craft
-- or buy window.
function Auction.CraftLines(id)
	local craft = Auction.CraftCost(id)
	if not craft then return {} end
	local buy = Auction.UnitPrice(id)
	local known = buy ~= nil
	-- a vial's list price alone says nothing: a price of its own or of a
	-- reagent from the auction house
	for _, r in ipairs(craft.reagents) do known = known or (r.price ~= nil and not Auction.FromVendor(r.id)) end
	if not known then return {} end
	local lines = { { " " }, { L["Craft or buy"], 1, 0.82, 0 } }
	local cheaper = buy and craft.each and (craft.each < buy and "craft" or buy < craft.each and "buy") or nil
	local GREEN, WHITE = { 0.4, 0.87, 0.4 }, { 1, 1, 1 }
	local function Line(label, copper, which)
		local c = cheaper == which and GREEN or WHITE
		lines[#lines + 1] = { label, c[1], c[2], c[3], copper and Auction.Money(copper) or "?" }
	end
	Line(L["Buy"], buy, "buy")
	Line(craft.made > 1 and L["Craft (%d per craft)"]:format(craft.made) or L["Craft"], craft.each, "craft")
	if ns.RECIPES[id][4] then
		lines[#lines + 1] = { L["Not crafted: a quest's hand-in, %d each time."]:format(craft.made), 0.6, 0.6, 0.6 }
	end
	if #craft.missing > 0 then
		local names = {}
		for _, m in ipairs(craft.missing) do names[#names + 1] = ns.Catalog.Name(m) end
		lines[#lines + 1] = { L["No price for %s"]:format(table.concat(names, ", ")), 1, 0.6, 0.2 }
	elseif cheaper then
		local text = cheaper == "craft" and L["Crafting saves %s each"] or L["Buying saves %s each"]
		lines[#lines + 1] = { text:format(Auction.Money(math.abs(buy - craft.each))), GREEN[1], GREEN[2], GREEN[3] }
	end
	-- a food giving the same buff for less
	local mine = math.min(buy or math.huge, craft.each or math.huge)
	local bestId, bestPrice, bestCraft
	for _, o in ipairs(ns.Catalog.SameBuff(id)) do
		local oBuy, oCraft = Auction.UnitPrice(o), Auction.CraftCost(o)
		oCraft = oCraft and oCraft.each
		local price = math.min(oBuy or math.huge, oCraft or math.huge)
		if price < mine and (not bestPrice or price < bestPrice) then
			bestId, bestPrice, bestCraft = o, price, oCraft == price
		end
	end
	if bestId then
		local how = bestCraft and L["craft %s"] or L["buy %s"]
		lines[#lines + 1] = { L["Cheaper, same buff: %s (%s)"]:format(ns.Catalog.Name(bestId), how:format(Auction.Money(bestPrice))),
			GREEN[1], GREEN[2], GREEN[3] }
	end
	return lines
end
