-- ShConsums - CraftUI
-- "Craft or buy" for one consumable, in a window that stays open: its price
-- against its reagents', how many the reagents you have make, and for a
-- count of your choosing (crafting in bulk) what buying costs, what crafting
-- costs at market prices and what it costs you (only the reagents you lack).
-- Your reagents: every character's bags, bank and mail through Syndicator
-- (Baganator's), else this character's. Opened by a click on a line being
-- prepared at the auction house (the item and its reagents searched), or
-- from a consumable's menu in the editor.
local _, ns = ...
local L = ns.L -- the client's language (Locales.lua)
local W = ns.Widgets

local CraftUI = { name = "CraftUI" }
ns.CraftUI = CraftUI

local WIDTH, LINE_H, MAX_REAGENTS = 400, 18, 8
local GREEN, ORANGE, GREY, GOLD = "66dd66", "ff9933", "999999", "ffd100"

-------------------------------------------------------------------------------
-- The numbers
-------------------------------------------------------------------------------
-- How many of an item you have: every character's bags, bank and mail (and
-- the warband bank) known to Syndicator, else this character's bags and bank.
function CraftUI.Owned(id)
	local api = Syndicator and Syndicator.API
	if api and api.GetInventoryInfoByItemID then
		local ok, info = pcall(api.GetInventoryInfoByItemID, id, true, true)
		if ok and type(info) == "table" then
			local n = 0
			for _, c in ipairs(info.characters or {}) do
				n = n + (tonumber(c.bags) or 0) + (tonumber(c.bank) or 0) + (tonumber(c.mail) or 0)
			end
			for _, w in ipairs(info.warband or {}) do n = n + (tonumber(w) or 0) end
			return n, true
		end
	end
	return ns.Stock.Count(id, true), false
end

-- For count of a consumable: { crafts, buy, market, pocket (copper, nil when
-- a price is missing), reagents = { { id, need, have, toBuy, price,
-- vendor } }, canMake (with what you have, nil when only vendor reagents),
-- limit (the reagent that runs out first), all (counts from every
-- character) }, or nil without a recipe.
function CraftUI.Plan(id, count)
	local craft = ns.Auction.CraftCost(id)
	if not craft then return nil end
	local out = { count = count, made = craft.made, crafts = math.ceil(count / craft.made), reagents = {}, all = false }
	local buy = ns.Auction.UnitPrice(id)
	out.buy = buy and buy * count
	out.each, out.buyEach = craft.each, buy
	local market, pocket = 0, 0
	for _, r in ipairs(craft.reagents) do
		local have, all = CraftUI.Owned(r.id)
		out.all = out.all or all
		local _, source = ns.Auction.UnitPrice(r.id)
		local need = r.count * out.crafts
		local line = { id = r.id, per = r.count, need = need, have = have, toBuy = math.max(0, need - have),
			price = r.price, vendor = source == "vendor" }
		table.insert(out.reagents, line)
		if market and r.price then market = market + r.price * need else market = nil end
		if line.toBuy > 0 then
			if pocket and r.price then pocket = pocket + r.price * line.toBuy else pocket = nil end
		end
		-- what you have makes: the vendor's reagents never run out
		if not line.vendor then
			local makes = math.floor(have / r.count) * craft.made
			if not out.canMake or makes < out.canMake then out.canMake, out.limit = makes, r.id end
		end
	end
	out.market, out.pocket = market, pocket
	return out
end

-------------------------------------------------------------------------------
-- The window
-------------------------------------------------------------------------------
local function Money(copper) return copper and ns.Auction.Money(copper) or "?" end

-- A line: a text on the left, one on the right.
local function Line(f, y, leftTemplate)
	local l = W.Text(f, leftTemplate or "GameFontHighlight")
	l:SetPoint("TOPLEFT", f, "TOPLEFT", 18, y)
	l:SetJustifyH("LEFT")
	local r = W.Text(f, "GameFontHighlight")
	r:SetPoint("TOPRIGHT", f, "TOPRIGHT", -18, y)
	r:SetJustifyH("RIGHT")
	return { left = l, right = r }
end

local function SetLine(line, left, right)
	line.left:SetText(left or "")
	line.right:SetText(right or "")
	line.left:SetShown(left ~= nil)
	line.right:SetShown(right ~= nil)
end

local function Create()
	local f = CreateFrame("Frame", "PreparedCraftOrBuy", UIParent, "ButtonFrameTemplate")
	CraftUI.frame = f
	if ButtonFrameTemplate_HidePortrait then ButtonFrameTemplate_HidePortrait(f) end
	if ButtonFrameTemplate_HideButtonBar then ButtonFrameTemplate_HideButtonBar(f) end
	if f.Inset then f.Inset:Hide() end
	if f.SetTitle then f:SetTitle(L["Craft or buy"]) end
	f:SetWidth(WIDTH)
	f:SetFrameStrata("DIALOG")
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); self.moved = true end)
	table.insert(UISpecialFrames, "PreparedCraftOrBuy")
	-- closed by itself (the game's way is refused in combat)
	if f.CloseButton then
		if f.CloseButton.UnregisterAllEvents then f.CloseButton:UnregisterAllEvents() end
		f.CloseButton:SetScript("OnClick", function() f:Hide() end)
	end

	-- the consumable
	f.icon = f:CreateTexture(nil, "ARTWORK")
	f.icon:SetSize(32, 32)
	f.icon:SetPoint("TOPLEFT", f, "TOPLEFT", 18, -32)
	f.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	f.name = W.Text(f, "GameFontNormalLarge")
	f.name:SetPoint("LEFT", f.icon, "RIGHT", 10, 0)
	f.name:SetPoint("RIGHT", f, "RIGHT", -18, 0)
	f.name:SetJustifyH("LEFT")
	if f.name.SetWordWrap then f.name:SetWordWrap(false) end

	local y = -32 - 32 - 12
	f.buyEach = Line(f, y); y = y - LINE_H
	f.craftEach = Line(f, y); y = y - LINE_H
	f.canMake = Line(f, y, "GameFontDisable"); y = y - LINE_H - 8

	-- the count to craft or buy (in bulk)
	f.countLabel = W.Text(f, "GameFontNormal", L["Quantity"])
	f.countLabel:SetPoint("TOPLEFT", f, "TOPLEFT", 18, y - 3)
	f.count = ns.Skin.Track("editbox", CreateFrame("EditBox", nil, f, "InputBoxTemplate"))
	f.count:SetSize(54, 20)
	f.count:SetPoint("LEFT", f.countLabel, "RIGHT", 12, 0)
	f.count:SetJustifyH("CENTER")
	f.count:SetAutoFocus(false)
	f.count:SetNumeric(true)
	f.count:SetMaxLetters(4)
	f.count:SetScript("OnTextChanged", function(self, user) if user then CraftUI.Refresh() end end)
	f.count:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	f.count:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	f.max = W.Button(f, L["All I can make"], 120, 20)
	f.max:SetPoint("LEFT", f.count, "RIGHT", 10, 0)
	f.max:SetScript("OnClick", function()
		local plan = f.id and CraftUI.Plan(f.id, 1)
		if plan and plan.canMake and plan.canMake > 0 then
			f.count:SetText(tostring(plan.canMake))
			CraftUI.Refresh()
		end
	end)
	y = y - 30

	f.buy = Line(f, y); y = y - LINE_H
	f.market = Line(f, y); y = y - LINE_H
	f.pocket = Line(f, y); y = y - LINE_H - 4
	f.reagents = {}
	f.reagentTop = y
	for i = 1, MAX_REAGENTS do
		f.reagents[i] = Line(f, y - (i - 1) * LINE_H, "GameFontHighlightSmall")
		f.reagents[i].right:SetFontObject("GameFontHighlightSmall")
	end
	f.source = W.Text(f, "GameFontDisableSmall")
	f.source:SetJustifyH("LEFT")
	f.source:SetWidth(WIDTH - 36)

	-- the searches, at the auction house
	f.searchItem = W.Button(f, L["Search the consumable"], 156, 22)
	f.searchItem:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 18, 14)
	f.searchItem:SetScript("OnClick", function() if f.id then ns.Auction.Search(f.id) end end)
	f.searchReagents = W.Button(f, L["Search the reagents"], 156, 22)
	f.searchReagents:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -18, 14)
	f.searchReagents:SetScript("OnClick", function() CraftUI.SearchReagents() end)
	for _, b in ipairs({ f.searchItem, f.searchReagents }) do
		b:SetScript("OnEnter", function(self)
			if not self:IsEnabled() then
				GameTooltip:SetOwner(self, "ANCHOR_TOP")
				GameTooltip:SetText(L["Open the auction house to search."], 1, 1, 1, true)
				GameTooltip:Show()
			end
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	end

	-- your reagents change as you buy, take your mail, craft
	f:SetScript("OnEvent", function() if f:IsShown() then CraftUI.Refresh() end end)
	f:SetScript("OnShow", function(self)
		for _, e in ipairs({ "BAG_UPDATE_DELAYED", "MAIL_INBOX_UPDATE", "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED" }) do
			pcall(self.RegisterEvent, self, e)
		end
	end)
	f:SetScript("OnHide", function(self) self:UnregisterAllEvents() end)
	ns.Skin.Track("shell", f)
	f:Hide()
	return f
end

-- Fills the window for its consumable and the count typed.
function CraftUI.Refresh()
	local f = CraftUI.frame
	if not (f and f.id) then return end
	local n = tonumber(f.count:GetText()) or 0
	local plan = CraftUI.Plan(f.id, n)
	if not plan then return end
	f.icon:SetTexture(ns.Catalog.Icon(f.id))
	f.name:SetText(ns.Catalog.Name(f.id))

	-- one: the cheaper green
	local cheaper = plan.buyEach and plan.each and (plan.each < plan.buyEach and "craft" or plan.buyEach < plan.each and "buy") or nil
	local function Paint(which, text) return cheaper == which and W.Color(GREEN, text) or text end
	SetLine(f.buyEach, Paint("buy", L["Buy, each"]), Money(plan.buyEach))
	SetLine(f.craftEach, Paint("craft", plan.made > 1 and L["Craft, each (%d per craft)"]:format(plan.made) or L["Craft, each"]),
		Money(plan.each))
	if plan.canMake then
		SetLine(f.canMake, L["With what you have: %d (%s runs out first)"]:format(plan.canMake, ns.Catalog.Name(plan.limit)))
	else
		SetLine(f.canMake, L["Its reagents are sold by vendors."])
	end

	-- for the count
	SetLine(f.buy, L["Buy %d"]:format(n), Money(plan.buy))
	SetLine(f.market, L["Craft %d, at market prices"]:format(n), Money(plan.market))
	SetLine(f.pocket, W.Color(GOLD, L["Craft %d, out of pocket"]:format(n)),
		W.Color(GOLD, Money(plan.pocket)))
	for i, line in ipairs(f.reagents) do
		local r = plan.reagents[i]
		if r then
			local need, toBuy = r.need, r.toBuy
			local right
			if toBuy == 0 then
				right = W.Color(GREEN, L["have %d"]:format(r.have))
			elseif r.vendor then
				right = W.Color(GREY, L["%d at a vendor (%s)"]:format(toBuy, Money(r.price and r.price * toBuy)))
			else
				right = W.Color(ORANGE, L["have %d, %d to buy (%s)"]:format(r.have, toBuy, Money(r.price and r.price * toBuy)))
			end
			SetLine(line, need .. " " .. ns.Catalog.Name(r.id), right)
		else
			SetLine(line, nil, nil)
		end
	end
	local shown = #plan.reagents
	local y = f.reagentTop - shown * LINE_H - 6
	f.source:ClearAllPoints()
	f.source:SetPoint("TOPLEFT", f, "TOPLEFT", 18, y)
	f.source:SetText(plan.all and L["Your reagents: every character's bags, bank and mail (Syndicator)."]
		or L["Your reagents: this character's bags and bank (Syndicator counts all of them)."])
	f:SetHeight(-y + 30 + 14 + 22 + 6)
	local open = ns.Auction.IsOpen()
	f.searchItem:SetEnabled(open)
	f.searchReagents:SetEnabled(open)
	f.max:SetEnabled(plan.canMake ~= nil and plan.canMake > 0)
end

-- Searches the reagents at the auction house, with what is left to buy
-- for the count (all of them when none is missing); the vendors' left out.
function CraftUI.SearchReagents()
	local f = CraftUI.frame
	if not (f and f.id) then return end
	local plan = CraftUI.Plan(f.id, tonumber(f.count:GetText()) or 0)
	if not plan then return end
	local list, missing = {}, false
	for _, r in ipairs(plan.reagents) do
		if not r.vendor and r.toBuy > 0 then missing = true end
	end
	for _, r in ipairs(plan.reagents) do
		if not r.vendor and (r.toBuy > 0 or not missing) then
			list[#list + 1] = { id = r.id, quantity = r.toBuy > 0 and r.toBuy or nil }
		end
	end
	return ns.Auction.SearchMany(list)
end

-- Opens the window on a consumable (count: the one to start with, else
-- what the reagents you have make), beside the tracker unless moved.
function CraftUI.Open(id, count)
	if not (ns.RECIPES and ns.RECIPES[id]) then return false end
	local f = CraftUI.frame or Create()
	f.id = id
	local plan = CraftUI.Plan(id, 1)
	local start = count or (plan and plan.canMake and plan.canMake > 0 and plan.canMake) or 20
	f.count:SetText(tostring(start))
	if not f.moved then
		f:ClearAllPoints()
		local tracker = ns.TrackerUI.frame
		if tracker and tracker:IsVisible() then
			f:SetPoint("TOPLEFT", tracker, "TOPRIGHT", 12, 0)
		else
			f:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
		end
	end
	f:Show()
	CraftUI.Refresh()
	return true
end

function CraftUI.Has(id) return ns.RECIPES ~= nil and ns.RECIPES[id] ~= nil end

-- A click on a line being prepared, at the auction house: the consumable
-- and its reagents searched at once, the window opened on it.
function CraftUI.SearchAndOpen(id)
	if not CraftUI.Has(id) then return ns.Auction.Search(id) end
	local list = { { id = id, quantity = ns.Auction.ToBuy(id) } }
	for i = 1, #ns.RECIPES[id][2], 2 do
		local reagent = ns.RECIPES[id][2][i]
		local _, source = ns.Auction.UnitPrice(reagent)
		if source ~= "vendor" then list[#list + 1] = { id = reagent } end
	end
	ns.Auction.SearchMany(list)
	return CraftUI.Open(id)
end
