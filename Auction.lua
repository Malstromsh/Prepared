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

-- "12g 30s" (the game's coin icons when it has them).
function Auction.Money(copper)
	copper = math.floor((copper or 0) + 0.5)
	if GetCoinTextureString then return GetCoinTextureString(copper) end
	local g, s = math.floor(copper / 10000), math.floor(copper / 100) % 100
	return (g > 0 and (g .. "g ") or "") .. s .. "s"
end

-- The preset's lines left to get as the Auctionator shopping list
-- "Consumables: <preset>" (replaced if there; searched at once at the AH).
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

-- Searches an item at the open auction house: Auctionator's Shopping tab
-- (with the count left to buy, as in the list), else the game's own search.
function Auction.Search(id)
	local canMove, why = ns.Catalog.Tradable(id)
	if canMove == false then
		return ns.Print(L["%s is not sold at the auction house (%s)."], ns.Catalog.Name(id),
			why == "conjured" and L["conjured"] or (why == "quest" and L["a quest item"] or L["binds when picked up"]))
	end
	local name = ns.Catalog.GameName(id)
	if not name then return ns.Print(L["the item's name is not loaded yet: try again in a moment."]) end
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
	local terms, skipped = {}, 0
	for _, r in ipairs(ns.Presets.Shopping(p, forKey)) do
		if r.toGet > 0 and not r.untradable then
			local name = ns.Catalog.GameName(r.id)
			if name then
				terms[#terms + 1] = api.ConvertToSearchString(CALLER, { searchString = name, isExact = true, quantity = r.toGet })
			else
				skipped = skipped + 1 -- not known to the game yet
			end
		end
	end
	if #terms == 0 then
		if skipped > 0 then return ns.Print(L["the items' names are not loaded yet: try again in a moment."]) end
		return ns.Print(L["nothing to buy for %s."], p.name)
	end
	local list = ns.DISPLAY_NAME .. ": " .. p.name
	if forKey then list = list .. " (" .. (ns.db.chars[forKey].name or forKey) .. ")" end
	local ok, err = MakeList(api, list, terms)
	if not ok then return ns.Print(L["Auctionator refused the list: %s"], tostring(err)) end
	ns.char.auctionList = list
	ns.Print(L["Auctionator shopping list \"%s\": %d item%s%s (its Shopping tab, removed when you stop preparing)."], list, #terms, #terms == 1 and "" or "s",
		skipped > 0 and L[", %d not loaded yet: try again"]:format(skipped) or "")
end
