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
-- Asked once per item while the window is drawn (the same reagent comes
-- back in several lines: Same buff, the oil and its fish).
local owned -- { [id] = { n, all } } while drawing
function CraftUI.Owned(id)
	if owned and owned[id] then return owned[id][1], owned[id][2] end
	local n, all = CraftUI.CountOwned(id)
	if owned then owned[id] = { n, all } end
	return n, all
end

function CraftUI.CountOwned(id)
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

-- Where your reagents are: { { name, class, bags, bank, mail } } by
-- character (Syndicator), the warband bank's count; nil without Syndicator.
function CraftUI.Where(id)
	local api = Syndicator and Syndicator.API
	if not (api and api.GetInventoryInfoByItemID) then return nil end
	local ok, info = pcall(api.GetInventoryInfoByItemID, id, true, true)
	if not (ok and type(info) == "table") then return nil end
	local out, warband = {}, 0
	for _, c in ipairs(info.characters or {}) do
		local bags, bank, mail = tonumber(c.bags) or 0, tonumber(c.bank) or 0, tonumber(c.mail) or 0
		if bags + bank + mail > 0 then
			out[#out + 1] = { name = c.character or "?", class = c.className, bags = bags, bank = bank, mail = mail }
		end
	end
	table.sort(out, function(a, b) return a.bags + a.bank + a.mail > b.bags + b.bank + b.mail end)
	for _, w in ipairs(info.warband or {}) do warband = warband + (tonumber(w) or 0) end
	return out, warband
end

-- The tooltip of a reagent's line: on which character it is, and where.
local function AddWhere(id)
	local chars, warband = CraftUI.Where(id)
	if not chars then
		local bags = ns.Stock.Count(id, false)
		GameTooltip:AddDoubleLine(L["This character"], L["%d bags, %d bank"]:format(bags, ns.Stock.Count(id, true) - bags), 1, 1, 1, 1, 1, 1)
		return false
	end
	if #chars == 0 and warband == 0 then GameTooltip:AddLine(L["None on your characters."], 0.6, 0.6, 0.6) end
	for _, c in ipairs(chars) do
		local parts = {}
		if c.bags > 0 then parts[#parts + 1] = L["%d bags"]:format(c.bags) end
		if c.bank > 0 then parts[#parts + 1] = L["%d bank"]:format(c.bank) end
		if c.mail > 0 then parts[#parts + 1] = L["%d mail"]:format(c.mail) end
		local color = c.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[c.class]
		local r, g, b = 1, 1, 1
		if color then r, g, b = color.r, color.g, color.b end
		GameTooltip:AddDoubleLine(c.name, table.concat(parts, ", "), r, g, b, 1, 1, 1)
	end
	if warband > 0 then GameTooltip:AddDoubleLine(L["Warband bank"], tostring(warband), 1, 0.82, 0, 1, 1, 1) end
	return true
end

function CraftUI.WhereTooltip(owner, id)
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	GameTooltip:SetText(ns.Catalog.Name(id))
	local all = AddWhere(id)
	-- made itself: where its raw ones are, and what making one costs
	local made = CraftUI.Made(id)
	if made then
		local each, buy = ns.Auction.MadeCost(id), ns.Auction.UnitPrice(id)
		GameTooltip:AddLine(" ")
		GameTooltip:AddDoubleLine(L["Made, each"], each and ns.Auction.Money(each) or "?", 1, 0.82, 0, 1, 1, 1)
		GameTooltip:AddDoubleLine(L["Bought, each"], buy and ns.Auction.Money(buy) or "?", 1, 0.82, 0, 1, 1, 1)
		for _, raw in ipairs(made.raw) do
			GameTooltip:AddLine(L["%d %s for %d:"]:format(raw.count, ns.Catalog.Name(raw.id), made.made), 0.7, 0.7, 0.7)
			AddWhere(raw.id)
		end
	end
	if not all then
		GameTooltip:AddLine(L["Syndicator (with Baganator) counts your other characters too."], 0.6, 0.6, 0.6, true)
	end
	GameTooltip:Show()
end

-- A reagent made itself, from what you have: { canMake (how many your raw
-- ones make), vendorEach (the vendor's part of one, copper), raw = { {
-- id, count } } (not the vendor's), made (per craft) }, or nil.
function CraftUI.Made(id)
	local r = ns.RECIPES and ns.RECIPES[id]
	if not r then return nil end
	local made = r[3] or 1
	local out = { made = made, raw = {}, vendorEach = 0 }
	for i = 1, #r[2], 2 do
		local reagent, count = r[2][i], r[2][i + 1]
		if ns.Auction.FromVendor(reagent) then
			local price = ns.Auction.UnitPrice(reagent)
			out.vendorEach = out.vendorEach and price and out.vendorEach + price * count / made or nil
		else
			table.insert(out.raw, { id = reagent, count = count })
			local makes = math.floor(CraftUI.Owned(reagent) / count) * made
			if not out.canMake or makes < out.canMake then out.canMake = makes end
		end
	end
	out.canMake = out.canMake or 0
	return out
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
		local need = r.count * out.crafts
		local line = { id = r.id, per = r.count, need = need, have = have, price = r.price, viaCraft = r.viaCraft,
			vendor = ns.Auction.FromVendor(r.id) }
		-- made itself (the oil from the fish): what your raw ones make
		local sub = CraftUI.Made(r.id)
		line.sub = sub
		local fromHave = math.min(need, have)
		line.fromRaw = sub and math.min(need - fromHave, sub.canMake) or 0
		line.toBuy = need - fromHave - line.fromRaw
		table.insert(out.reagents, line)
		if market and r.price then market = market + r.price * need else market = nil end
		if pocket and line.fromRaw > 0 then
			-- made from your raw ones: only the vendor's part (the vials)
			pocket = sub.vendorEach and pocket + sub.vendorEach * line.fromRaw or nil
		end
		if pocket and line.toBuy > 0 then
			if r.price then pocket = pocket + r.price * line.toBuy else pocket = nil end
		end
		-- what you have makes: the vendor's reagents never run out
		if not line.vendor then
			local makes = math.floor((have + (sub and sub.canMake or 0)) / r.count) * craft.made
			if not out.canMake or makes < out.canMake then out.canMake, out.limit = makes, r.id end
		end
	end
	out.market, out.pocket = market, pocket
	return out
end

-------------------------------------------------------------------------------
-- The window
-------------------------------------------------------------------------------
-- A price of one: to the copper (12s 87c against 12s 26c); a total:
-- rounded as the editor's costs (no copper; whole gold from 100 gold).
local function Money(copper) return copper and ns.Auction.Money(copper) or "?" end
local function Total(copper) return copper and ns.Auction.ShortMoney(copper) or "?" end

-- What one consumable costs each way, and what you can make: the lines of
-- "Same buff". { id, buy, craft, canMake } (nil when unknown).
function CraftUI.Compare(id)
	local craft = ns.Auction.CraftCost(id)
	local plan = craft and CraftUI.Plan(id, 0)
	return { id = id, buy = ns.Auction.UnitPrice(id), craft = craft and craft.each, canMake = plan and plan.canMake }
end

-- The consumable and the foods giving the same, by name.
function CraftUI.SameBuffList(id)
	local others = ns.Catalog.SameBuff(id)
	if #others == 0 then return {} end
	local list = { id }
	for _, o in ipairs(others) do list[#list + 1] = o end
	table.sort(list, function(a, b) return ns.Catalog.Name(a) < ns.Catalog.Name(b) end)
	return list
end

-- A line: a text on the left, one on the right.
local function Line(f, leftTemplate)
	local l = W.Text(f, leftTemplate or "GameFontHighlight")
	l:SetJustifyH("LEFT")
	local r = W.Text(f, leftTemplate == "GameFontHighlightSmall" and "GameFontHighlightSmall" or "GameFontHighlight")
	r:SetJustifyH("RIGHT")
	return { left = l, right = r }
end

local function SetLine(line, left, right)
	line.left:SetText(left or "")
	line.right:SetText(right or "")
	line.left:SetShown(left ~= nil)
	line.right:SetShown(right ~= nil)
end

local function Place(f, line, y)
	line.right:ClearAllPoints()
	line.right:SetPoint("TOPRIGHT", f, "TOPRIGHT", -18, y)
	line.left:ClearAllPoints()
	line.left:SetPoint("TOPLEFT", f, "TOPLEFT", 18, y)
	-- a long left text cut short rather than under the right one
	if line.right:IsShown() and (line.right:GetText() or "") ~= "" then
		line.left:SetPoint("RIGHT", line.right, "LEFT", -8, 0)
	else
		line.left:SetPoint("RIGHT", f, "RIGHT", -18, 0)
	end
	if line.left.SetWordWrap then line.left:SetWordWrap(false) end
end

-- A section's title with its line, as the editor's.
local function Heading(f, text)
	local h = ns.Skin.Track("heading", W.Heading(f, text))
	h.line:SetPoint("RIGHT", f, "RIGHT", -18, 0)
	return h
end

-- "Same buff": its columns' right edges, from the window's left.
local COL_BUY, COL_CRAFT, COL_MAKE = WIDTH - 18 - 150, WIDTH - 18 - 72, WIDTH - 18

local function SameRow(f, i)
	local b = CreateFrame("Button", nil, f)
	b:SetSize(WIDTH - 30, LINE_H)
	b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	b.name = W.Text(b, "GameFontHighlightSmall")
	b.name:SetPoint("LEFT", b, "LEFT", 6, 0)
	b.name:SetWidth(COL_BUY - 18 - 80)
	b.name:SetJustifyH("LEFT")
	if b.name.SetWordWrap then b.name:SetWordWrap(false) end
	b.cols = {}
	for j, x in ipairs({ COL_BUY, COL_CRAFT, COL_MAKE }) do
		local t = W.Text(b, "GameFontHighlightSmall")
		t:SetPoint("RIGHT", b, "LEFT", x - 12, 0)
		t:SetJustifyH("RIGHT")
		b.cols[j] = t
	end
	-- another one: the window on it
	b:SetScript("OnClick", function(self)
		if self.id and self.id ~= f.id then
			f.id = self.id
			CraftUI.Refresh()
		end
	end)
	b:SetScript("OnEnter", function(self)
		if self.id and self.id ~= f.id then
			W.ItemTooltip(self, self.id, { { L["Click: compare this one"], 0.4, 0.87, 0.4 } })
		end
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	f.same[i] = b
	return b
end

local function Create()
	local f = CreateFrame("Frame", "PreparedCraftOrBuy", UIParent, "ButtonFrameTemplate")
	CraftUI.frame = f
	if ButtonFrameTemplate_HidePortrait then ButtonFrameTemplate_HidePortrait(f) end
	if ButtonFrameTemplate_HideButtonBar then ButtonFrameTemplate_HideButtonBar(f) end
	if f.Inset then f.Inset:Hide() end
	f:SetWidth(WIDTH)
	f:SetFrameStrata("DIALOG")
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	-- dragged: it stays where it is put, from now on (Position in its menu)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		ns.settings.craftPos = { self:GetLeft(), self:GetTop() }
		CraftUI.Place()
	end)
	table.insert(UISpecialFrames, "PreparedCraftOrBuy")
	-- closed by itself (the game's way is refused in combat)
	if f.CloseButton then
		if f.CloseButton.UnregisterAllEvents then f.CloseButton:UnregisterAllEvents() end
		f.CloseButton:SetScript("OnClick", function() f:Hide() end)
	end

	-- the title, as the editor's: the addon's icon and name, then this window
	if f.SetTitle then f:SetTitle(ns.DISPLAY_NAME) end
	local titleText = (f.TitleContainer and f.TitleContainer.TitleText) or f.TitleText
	f.titleIcon = f:CreateTexture(nil, "OVERLAY")
	f.titleIcon:SetSize(16, 16)
	f.titleIcon:SetTexture(ns.ICON)
	f.titleIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	f.titleIcon:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -3)
	if titleText then
		titleText:ClearAllPoints()
		titleText:SetPoint("LEFT", f.titleIcon, "RIGHT", 5, 0)
		if titleText.SetWidth then titleText:SetWidth(0) end
		titleText:SetJustifyH("LEFT")
	end
	f.titleDesc = W.Text(f, "GameFontDisableSmall", L["Craft or buy"])
	f.titleDesc:SetPoint("LEFT", titleText or f.titleIcon, "RIGHT", 8, 0)
	-- its settings, at hand at the auction house: size, position
	f.gear = CreateFrame("Button", nil, f)
	f.gear:SetSize(16, 16)
	f.gear:SetPoint("TOPRIGHT", f, "TOPRIGHT", -28, -3)
	f.gear:SetNormalTexture("Interface\\Buttons\\UI-OptionsButton")
	f.gear:SetScript("OnClick", function(self) W.OpenMenu(self, CraftUI.Menu) end)
	f.gear:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(L["Size and position"])
		GameTooltip:Show()
	end)
	f.gear:SetScript("OnLeave", function() GameTooltip:Hide() end)

	-- the consumable
	f.iconBox = CreateFrame("Frame", nil, f)
	f.iconBox:SetSize(32, 32)
	f.iconBox:SetPoint("TOPLEFT", f, "TOPLEFT", 18, -32)
	f.icon = f.iconBox:CreateTexture(nil, "ARTWORK")
	f.icon:SetAllPoints(f.iconBox)
	f.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	f.iconBox.icon = f.icon
	ns.Skin.Track("icon", f.iconBox)
	f.name = W.Text(f, "GameFontNormalLarge")
	f.name:SetPoint("LEFT", f.iconBox, "RIGHT", 10, 0)
	f.name:SetPoint("RIGHT", f, "RIGHT", -18, 0)
	f.name:SetJustifyH("LEFT")
	if f.name.SetWordWrap then f.name:SetWordWrap(false) end
	f.buyEach, f.craftEach, f.canMake = Line(f), Line(f), Line(f, "GameFontDisable")
	f.age = Line(f, "GameFontDisableSmall")
	f.quest = Line(f, "GameFontDisable")

	-- the foods giving the same: which one to buy or craft
	f.sameTitle = Heading(f, L["Same buff"])
	f.sameHead = {}
	for j, text in ipairs({ L["Buy"], L["Craft"], L["You can make"] }) do
		local t = W.Text(f, "GameFontDisableSmall", text)
		t:SetJustifyH("RIGHT")
		f.sameHead[j] = t
	end
	f.same = {}

	-- the count to craft or buy (in bulk)
	f.bulkTitle = Heading(f, L["In bulk"])
	f.countLabel = W.Text(f, "GameFontNormal", L["Quantity"])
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
	-- the mouse wheel: one more or less, ten with Shift
	f.count:EnableMouseWheel(true)
	f.count:SetScript("OnMouseWheel", function(self, delta)
		local step = (IsShiftKeyDown and IsShiftKeyDown()) and 10 or 1
		self:SetText(tostring(math.max(0, (tonumber(self:GetText()) or 0) + delta * step)))
		CraftUI.Refresh()
	end)
	f.max = W.Button(f, L["All I can make"], 120, 20)
	f.max:SetPoint("LEFT", f.count, "RIGHT", 10, 0)
	f.max:SetScript("OnClick", function()
		local plan = f.id and CraftUI.Plan(f.id, 1)
		if plan and plan.canMake and plan.canMake > 0 then
			f.count:SetText(tostring(plan.canMake))
			CraftUI.Refresh()
		end
	end)

	f.buy, f.market, f.pocket = Line(f), Line(f), Line(f)
	f.reagents = {}
	for i = 1, MAX_REAGENTS do
		local line = Line(f, "GameFontHighlightSmall")
		-- hovered: on which character it is
		line.hit = CreateFrame("Frame", nil, f)
		line.hit:SetSize(WIDTH - 36, LINE_H)
		line.hit:EnableMouse(true)
		line.hit:SetScript("OnEnter", function(self) if self.id then CraftUI.WhereTooltip(self, self.id) end end)
		line.hit:SetScript("OnLeave", function() GameTooltip:Hide() end)
		f.reagents[i] = line
	end
	f.source = W.Text(f, "GameFontDisableSmall")
	f.source:SetJustifyH("LEFT")
	f.source:SetWidth(WIDTH - 36)

	-- the searches, at the auction house
	f.searchItem = W.Button(f, L["Search the consumable"], 170, 22)
	f.searchItem:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 18, 14)
	f.searchItem:SetScript("OnClick", function() CraftUI.SearchItem() end)
	f.searchReagents = W.Button(f, L["Search the reagents"], 170, 22)
	f.searchReagents:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -18, 14)
	f.searchReagents:SetScript("OnClick", function() CraftUI.SearchReagents() end)
	for _, b in ipairs({ f.searchItem, f.searchReagents }) do
		b:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			if not self:IsEnabled() then
				GameTooltip:SetText(L["Open the auction house to search."], 1, 1, 1, 1, true)
			elseif self == f.searchItem and #CraftUI.SameBuffList(f.id) > 0 then
				GameTooltip:SetText(L["With the foods giving the same buff."], 1, 1, 1, 1, true)
			else
				GameTooltip:SetText(L["The ones you lack, with the counts (all of them when none is missing)."], 1, 1, 1, 1, true)
			end
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	end

	-- your reagents change as you buy, take your mail, craft; left open in
	-- a fight (a potion drunk changes the bags), it waits for the end of it
	f:SetScript("OnEvent", function(self, event)
		if not self:IsShown() then return end
		-- opened by a click at the auction house: closed with it
		if event == "AUCTION_HOUSE_CLOSED" and self.fromAuction then return self:Hide() end
		if event ~= "PLAYER_REGEN_ENABLED" and ns.InCombat() then self.stale = true return end
		if event == "PLAYER_REGEN_ENABLED" and not self.stale then return end
		self.stale = nil
		CraftUI.Refresh()
	end)
	f:SetScript("OnShow", function(self)
		for _, e in ipairs({ "BAG_UPDATE_DELAYED", "MAIL_INBOX_UPDATE", "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED",
			"PLAYER_REGEN_ENABLED" }) do
			pcall(self.RegisterEvent, self, e)
		end
	end)
	f:SetScript("OnHide", function(self)
		self:UnregisterAllEvents()
		self.drawnHeight = nil
		-- the tracker gets its room back
		if self.underTracker then ns.TrackerUI.Refresh() end
	end)
	ns.Skin.Track("shell", f)
	f:Hide()
	return f
end

-- How fresh the consumable's auction price is: today's scan, n days ago,
-- none seen lately; without Auctionator, what to do. "" for a quest's
-- hand-in (never sold).
function CraftUI.PriceAgeText(id, quest)
	if quest then return "" end
	if not ns.Auction.Available() then return L["No auction prices: Auctionator scans them at the auction house."] end
	local days = ns.Auction.PriceAge(id)
	if days == nil then return L["Not seen at the auction house lately."] end
	if days == 0 then return L["Auction price: today's scan."] end
	return days == 1 and L["Auction price: yesterday's scan."] or L["Auction price: %d days ago."]:format(days)
end

-- The "Same buff" lines from y down; returns the y under them.
local function DrawSameBuff(f, y)
	local list = CraftUI.SameBuffList(f.id)
	local shown = #list > 0
	f.sameTitle:SetShown(shown)
	f.sameTitle.line:SetShown(shown)
	for _, t in ipairs(f.sameHead) do t:SetShown(shown) end
	for i, b in ipairs(f.same) do if i > #list then b:Hide() end end
	if not shown then return y end
	f.sameTitle:ClearAllPoints()
	f.sameTitle:SetPoint("TOPLEFT", f, "TOPLEFT", 18, y)
	for j, x in ipairs({ COL_BUY, COL_CRAFT, COL_MAKE }) do
		f.sameHead[j]:ClearAllPoints()
		f.sameHead[j]:SetPoint("TOPRIGHT", f, "TOPLEFT", x, y - 2)
	end
	y = y - LINE_H
	-- the best of each column green: the cheapest buy, the cheapest craft,
	-- the most you can make
	local rows, best = {}, {}
	for i, id in ipairs(list) do
		local r = CraftUI.Compare(id)
		rows[i] = r
		if r.buy and (not best.buy or r.buy < best.buy) then best.buy = r.buy end
		if r.craft and (not best.craft or r.craft < best.craft) then best.craft = r.craft end
		if r.canMake and r.canMake > 0 and (not best.make or r.canMake > best.make) then best.make = r.canMake end
	end
	local function Cell(value, isBest, text)
		if value == nil then return W.Color(GREY, "-") end
		return isBest and W.Color(GREEN, text) or text
	end
	for i, r in ipairs(rows) do
		local b = f.same[i] or SameRow(f, i)
		b.id = r.id
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", f, "TOPLEFT", 12, y + 2)
		local name = ns.Catalog.Name(r.id)
		b.name:SetText(r.id == f.id and W.Color(GOLD, name) or name)
		b.cols[1]:SetText(Cell(r.buy, r.buy == best.buy and #rows > 1, Money(r.buy)))
		b.cols[2]:SetText(Cell(r.craft, r.craft == best.craft and #rows > 1, Money(r.craft)))
		b.cols[3]:SetText(Cell(r.canMake, r.canMake == best.make, tostring(r.canMake)))
		b:Show()
		y = y - LINE_H
	end
	return y - 8
end

-- Fills the window for its consumable and the count typed, laid out from
-- the top.
function CraftUI.Refresh()
	local f = CraftUI.frame
	if not (f and f.id) then return end
	owned = {}
	local ok, err = pcall(CraftUI.Draw, f)
	owned = nil
	if not ok then error(err, 0) end
end

function CraftUI.Draw(f)
	local n = tonumber(f.count:GetText()) or 0
	local plan = CraftUI.Plan(f.id, n)
	if not plan then return end
	f.icon:SetTexture(ns.Catalog.Icon(f.id))
	f.name:SetText(ns.Catalog.Name(f.id))
	local y = -32 - 32 - 12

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
	-- handed in, not crafted (the Crystal Charge at Un'Goro's pylons)
	local recipe = ns.RECIPES[f.id]
	SetLine(f.quest, recipe[4] and L["Not crafted: a quest's hand-in, %d each time."]:format(plan.made) or nil)
	-- how fresh the auction prices are (or why there are none)
	SetLine(f.age, CraftUI.PriceAgeText(f.id, recipe[4] ~= nil))
	local lines = { f.buyEach, f.craftEach }
	if f.age.left:GetText() ~= "" then lines[#lines + 1] = f.age end
	lines[#lines + 1] = f.canMake
	if recipe[4] then lines[#lines + 1] = f.quest end
	for _, line in ipairs(lines) do Place(f, line, y); y = y - LINE_H end
	if f.age.left:GetText() == "" then SetLine(f.age, nil) end
	y = DrawSameBuff(f, y - 8)

	-- for the count
	f.bulkTitle:ClearAllPoints()
	f.bulkTitle:SetPoint("TOPLEFT", f, "TOPLEFT", 18, y)
	y = y - LINE_H - 4
	f.countLabel:ClearAllPoints()
	f.countLabel:SetPoint("TOPLEFT", f, "TOPLEFT", 18, y - 3)
	y = y - 30
	SetLine(f.buy, L["Buy %d"]:format(n), Total(plan.buy))
	SetLine(f.market, L["Craft %d, at market prices"]:format(n), Total(plan.market))
	SetLine(f.pocket, W.Color(GOLD, L["Craft %d, out of pocket"]:format(n)), W.Color(GOLD, Total(plan.pocket)))
	for _, line in ipairs({ f.buy, f.market, f.pocket }) do Place(f, line, y); y = y - LINE_H end
	y = y - 4
	for i, line in ipairs(f.reagents) do
		local r = plan.reagents[i]
		if r then
			local right
			if r.vendor and r.toBuy > 0 then
				right = W.Color(GREY, L["%d at a vendor (%s)"]:format(r.toBuy, Total(r.price and r.price * r.toBuy)))
			else
				-- what you have, what your raw ones make (the oil from the
				-- fish), what is left to buy (or to make from bought ones)
				right = L["have %d"]:format(r.have)
				if r.fromRaw > 0 then right = right .. L[", %d to make"]:format(r.fromRaw) end
				if r.toBuy > 0 then
					local cost = Total(r.price and r.price * r.toBuy)
					right = right .. (r.viaCraft and L[", %d to make from bought %s (%s)"]:format(r.toBuy,
						ns.Catalog.Name(r.sub.raw[1] and r.sub.raw[1].id or r.id), cost) or L[", %d to buy (%s)"]:format(r.toBuy, cost))
				end
				right = W.Color(r.toBuy > 0 and ORANGE or GREEN, right)
			end
			SetLine(line, r.need .. " " .. ns.Catalog.Name(r.id), right)
			Place(f, line, y)
			line.hit.id = r.id
			line.hit:ClearAllPoints()
			line.hit:SetPoint("TOPLEFT", f, "TOPLEFT", 18, y + 2)
			line.hit:Show()
			y = y - LINE_H
		else
			SetLine(line, nil, nil)
			line.hit:Hide()
		end
	end
	y = y - 6
	f.source:ClearAllPoints()
	f.source:SetPoint("TOPLEFT", f, "TOPLEFT", 18, y)
	f.source:SetText(plan.all and L["Your reagents: every character's bags, bank and mail (Syndicator)."]
		or L["Your reagents: this character's bags and bank (Syndicator counts all of them)."])
	f:SetHeight(-y + 30 + 14 + 22 + 6)
	-- under the tracker: the tracker's room follows this height
	if f.underTracker and f.drawnHeight ~= f:GetHeight() then
		f.drawnHeight = f:GetHeight()
		ns.TrackerUI.Refresh()
	end
	local open = ns.Auction.IsOpen()
	f.searchItem:SetEnabled(open)
	f.searchReagents:SetEnabled(open)
	f.max:SetEnabled(plan.canMake ~= nil and plan.canMake > 0)
end

-- Searches the consumable at the auction house, with the foods giving the
-- same buff (which one to buy is decided there).
function CraftUI.SearchItem(id, quantity)
	local f = CraftUI.frame
	id = id or (f and f.id)
	if not id then return end
	local list = { { id = id, quantity = quantity } }
	for _, o in ipairs(ns.Catalog.SameBuff(id)) do list[#list + 1] = { id = o } end
	if #list == 1 then return ns.Auction.Search(id) end
	return ns.Auction.SearchMany(list)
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
			if r.viaCraft and r.toBuy > 0 then
				-- cheaper made: its raw ones (the fish), for what is left
				local crafts = math.ceil(r.toBuy / r.sub.made)
				for _, raw in ipairs(r.sub.raw) do list[#list + 1] = { id = raw.id, quantity = raw.count * crafts } end
			else
				list[#list + 1] = { id = r.id, quantity = r.toBuy > 0 and r.toBuy or nil }
			end
		end
	end
	return ns.Auction.SearchMany(list)
end

-- Opens the window on a consumable (count: the one to start with, else
-- what the reagents you have make), beside the tracker unless moved.
function CraftUI.Open(id, count, fromAuction)
	if not (ns.RECIPES and ns.RECIPES[id]) then return false end
	local f = CraftUI.frame or Create()
	f.id = id
	-- opened at the auction house: closed with it; from the editor: stays
	f.fromAuction = fromAuction == true
	local plan = CraftUI.Plan(id, 1)
	local start = count or (plan and plan.canMake and plan.canMake > 0 and plan.canMake) or 20
	f.count:SetText(tostring(start))
	f:Show()
	CraftUI.Place()
	CraftUI.Refresh()
	return true
end

-------------------------------------------------------------------------------
-- Where it sits: under the tracker (the tracker, while preparing at the
-- auction house, then scrolls to leave room: both within the auction
-- house's height), or where the player dragged it (remembered); its size
-------------------------------------------------------------------------------
local SIZES = { 0.8, 0.9, 1, 1.1, 1.2 }

function CraftUI.Place()
	local f = CraftUI.frame
	if not f then return end
	f:SetScale(ns.settings.craftScale or 1)
	f:ClearAllPoints()
	local pos, tracker = ns.settings.craftPos, ns.TrackerUI.frame
	f.underTracker = false
	if pos and pos[1] and pos[2] then
		f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", pos[1], pos[2])
	elseif tracker and tracker:IsVisible() then
		f:SetPoint("TOPLEFT", tracker, "BOTTOMLEFT", 0, -6)
		f.underTracker = true
	else
		f:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
	end
	if ns.TrackerUI.Refresh then ns.TrackerUI.Refresh() end
end

-- The window when it is shown under the tracker (the tracker leaves it
-- room), else nil.
function CraftUI.Docked()
	local f = CraftUI.frame
	return f and f:IsShown() and f.underTracker and f or nil
end

-- Its menu (the cog in its title bar).
function CraftUI.Menu(_, root)
	root:CreateTitle(L["Size"])
	for _, size in ipairs(SIZES) do
		root:CreateRadio(("%d%%"):format(size * 100 + 0.5), function() return math.abs((ns.settings.craftScale or 1) - size) < 0.01 end,
			function()
				ns.settings.craftScale = size ~= 1 and size or nil
				CraftUI.Place()
			end)
	end
	root:CreateDivider()
	root:CreateTitle(L["Position"])
	root:CreateRadio(L["Under the tracker"], function() return ns.settings.craftPos == nil end, function()
		ns.settings.craftPos = nil
		CraftUI.Place()
	end)
	root:CreateRadio(L["Where I drag it"], function() return ns.settings.craftPos ~= nil end, function()
		local f = CraftUI.frame
		ns.settings.craftPos = { f:GetLeft(), f:GetTop() }
		CraftUI.Place()
	end)
end

function CraftUI.Has(id) return ns.RECIPES ~= nil and ns.RECIPES[id] ~= nil end

-- A click on a line being prepared, at the auction house: the consumable
-- and its reagents searched at once, the window opened on it.
function CraftUI.SearchAndOpen(id)
	if not CraftUI.Has(id) then return ns.Auction.Search(id) end
	local list = { { id = id, quantity = ns.Auction.ToBuy(id) } }
	-- the foods giving the same buff: which one to buy is decided there
	for _, o in ipairs(ns.Catalog.SameBuff(id)) do list[#list + 1] = { id = o } end
	for i = 1, #ns.RECIPES[id][2], 2 do
		local reagent = ns.RECIPES[id][2][i]
		if not ns.Auction.FromVendor(reagent) then
			list[#list + 1] = { id = reagent }
			-- made itself: its raw ones too (the fish of the oil)
			local made = CraftUI.Made(reagent)
			for _, raw in ipairs(made and made.raw or {}) do list[#list + 1] = { id = raw.id } end
		end
	end
	ns.Auction.SearchMany(list)
	return CraftUI.Open(id, nil, true)
end
