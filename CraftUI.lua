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

local MAX_REAGENTS = 8
local GREEN, ORANGE, GREY, GOLD, RED = "66dd66", "ff9933", "999999", "ffd100", "ff5555"
-- buy against craft, as prices: the cheaper green with an arrow down, the
-- dearer red with an arrow up (ItemRackSmartQueue's arrows, tinted; their
-- drawing sits low for the up one, high for the down one: moved to the
-- text's middle)
local UP = "|TInterface\\Buttons\\Arrow-Up-Up:12:12:0:3:16:16:0:16:0:16:255:77:77|t"
local DOWN = "|TInterface\\Buttons\\Arrow-Down-Up:12:12:0:-3:16:16:0:16:0:16:77:255:77|t"
local function Versus(which, cheaper, text)
	if not cheaper then return text end
	if cheaper == which then return DOWN .. W.Color(GREEN, text) end
	return UP .. W.Color(RED, text)
end
-- How many one may carry (R.O.I.D.S. and the Blasted Lands' buffs: one),
-- nil when not unique: where the quantity starts (more may be planned, for
-- the next raids).
local function Carry(id)
	local n = ns.Catalog.UniqueCount(id)
	if n then return n end
	if ns.Catalog.BLASTED_LANDS[id] then return 1 end
end
-- an item's icon before its name, cropped as the editor's
local function Icon(id) return "|T" .. ns.Catalog.Icon(id) .. ":13:13:0:0:64:64:5:59:5:59|t " end
local function Cheaper(buy, craft)
	if not buy or not craft or buy == craft then return nil end
	return craft < buy and "craft" or "buy"
end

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
-- The window: the tracker's look (its backdrop, colors and fonts; its width
-- under it), kept small: a title (the consumable; Prepared, the feature and
-- how fresh the prices are under it), one line a piece, three columns where
-- three numbers go side by side
-------------------------------------------------------------------------------
-- A price of one: to the copper (12s 87c against 12s 26c); a total:
-- rounded as the editor's costs (no copper; whole gold from 100 gold).
local function Money(copper) return copper and ns.Auction.Money(copper) or "?" end
local function Total(copper) return copper and ns.Auction.ShortMoney(copper) or "?" end

local PAD, LH, FREE_W, MIN_W = 10, 15, 330, 300
local COL_GAP, NOTE_INDENT = 12, 18 -- between two columns; a note under its reagent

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

local function Text(parent, template, justify)
	local t = W.Text(parent, template or "GameFontHighlightSmall")
	t:SetJustifyH(justify or "LEFT")
	if t.SetWordWrap then t:SetWordWrap(false) end
	return t
end

-- A line: a text on the left, one on the right.
local function Line(f, template)
	return { left = Text(f, template), right = Text(f, "GameFontHighlightSmall", "RIGHT") }
end

local function SetLine(line, left, right)
	line.left:SetText(left or "")
	line.right:SetText(right or "")
	line.left:SetShown(left ~= nil)
	line.right:SetShown(right ~= nil)
end

local function Place(f, line, y)
	line.right:ClearAllPoints()
	line.right:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, y)
	line.left:ClearAllPoints()
	line.left:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, y)
	-- a long left text cut short rather than under the right one
	if line.right:IsShown() and (line.right:GetText() or "") ~= "" then
		line.left:SetPoint("RIGHT", line.right, "LEFT", -8, 0)
	else
		line.left:SetPoint("RIGHT", f, "RIGHT", -PAD, 0)
	end
end

-- Three texts side by side, right-aligned on columns ending at x1, x2, x3
-- (from the window's left).
local function PlaceColumns(f, texts, y, x1, x2, x3)
	for j, x in ipairs({ x1, x2, x3 }) do
		texts[j]:ClearAllPoints()
		texts[j]:SetPoint("TOPRIGHT", f, "TOPLEFT", x, y)
	end
end

-- How fresh the consumable's auction price is, short (the title's second
-- line); nil for a quest's hand-in (never sold).
function CraftUI.PriceAgeText(id, quest)
	if quest then return nil end
	if not ns.Auction.Available() then return L["no auction prices (Auctionator)"] end
	local days = ns.Auction.PriceAge(id)
	if days == nil then return L["no recent auction price"] end
	if days == 0 then return L["prices from today"] end
	return days == 1 and L["prices from yesterday"] or L["prices %d days old"]:format(days)
end

local function SameRow(f, i)
	local b = CreateFrame("Button", nil, f)
	b:SetHeight(LH)
	b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	b.name = Text(b)
	b.name:SetPoint("LEFT", b, "LEFT", 0, 0)
	b.cols = {}
	for j = 1, 3 do b.cols[j] = Text(b, "GameFontHighlightSmall", "RIGHT") end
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

local function SmallButton(f, text, width)
	local b = W.Button(f, text, width, 18)
	if b.SetNormalFontObject then b:SetNormalFontObject("GameFontNormalSmall") end
	if b.SetHighlightFontObject then b:SetHighlightFontObject("GameFontHighlightSmall") end
	if b.SetDisabledFontObject then b:SetDisabledFontObject("GameFontDisableSmall") end
	return b
end

local function Create()
	local f = CreateFrame("Frame", "PreparedCraftOrBuy", UIParent, "BackdropTemplate")
	CraftUI.frame = f
	ns.Skin.Track("frame", f)
	if f.SetBackdrop then
		f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
	end
	f:SetSize(FREE_W, 100)
	-- with the tracker, under the game's own windows
	f:SetFrameStrata("MEDIUM")
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	-- dragged: it stays where it is put, from now on (Placement in its menu)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		ns.settings.craftPos = { self:GetLeft(), self:GetTop() }
		CraftUI.Place()
		if ns.ConfigUI.RefreshSettings then ns.ConfigUI.RefreshSettings() end
	end)
	table.insert(UISpecialFrames, "PreparedCraftOrBuy")

	-- the title, as the tracker's: the consumable's icon and name; under
	-- it the addon, the feature, how fresh the prices are
	f.titleIcon = f:CreateTexture(nil, "ARTWORK")
	f.titleIcon:SetSize(14, 14)
	f.titleIcon:SetPoint("TOPLEFT", PAD, -PAD + 1)
	f.titleIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	f.name = Text(f, "GameFontNormal")
	f.name:SetPoint("TOPLEFT", PAD + 18, -PAD)
	f.name:SetPoint("RIGHT", f, "RIGHT", -46, 0)
	f.sub = Text(f, "GameFontDisableSmall")
	f.sub:SetPoint("TOPLEFT", f.name, "BOTTOMLEFT", 0, -2)
	f.sub:SetPoint("RIGHT", f, "RIGHT", -PAD, 0)
	f.titleDesc = f.sub
	-- closed by itself (the game's way is refused in combat)
	f.close = ns.Skin.Track("close", CreateFrame("Button", nil, f, "UIPanelCloseButton"))
	f.close:SetSize(20, 20)
	f.close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -2, -2)
	f.close:SetScript("OnClick", function() f:Hide() end)
	f.CloseButton = f.close
	-- its settings, at hand at the auction house: size, position
	f.gear = CreateFrame("Button", nil, f)
	f.gear:SetSize(14, 14)
	f.gear:SetPoint("RIGHT", f.close, "LEFT", -2, 0)
	f.gear:SetNormalTexture("Interface\\Buttons\\UI-OptionsButton")
	f.gear:SetScript("OnClick", function(self) W.OpenMenu(self, CraftUI.Menu) end)
	f.gear:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(L["Settings"])
		GameTooltip:Show()
	end)
	f.gear:SetScript("OnLeave", function() GameTooltip:Hide() end)

	-- one of it: bought, crafted; what you can make
	f.each = Line(f)
	f.canMake = Line(f, "GameFontDisableSmall")

	-- the foods giving the same: which one to buy or craft
	f.sameTitle = Text(f, "GameFontNormalSmall")
	f.sameTitle:SetText(L["Same buff"])
	f.sameHead = {}
	for j, text in ipairs({ L["Buy"], L["Craft"], L["You can make"] }) do
		f.sameHead[j] = Text(f, "GameFontDisableSmall", "RIGHT")
		f.sameHead[j]:SetText(text)
	end
	f.same = {}

	-- a count of your choosing (in bulk)
	f.countLabel = Text(f, "GameFontNormalSmall")
	f.countLabel:SetText(L["Quantity"])
	f.count = ns.Skin.Track("editbox", CreateFrame("EditBox", nil, f, "InputBoxTemplate"))
	f.count:SetSize(44, 18)
	f.count:SetPoint("LEFT", f.countLabel, "RIGHT", 10, 0)
	f.count:SetJustifyH("CENTER")
	f.count:SetAutoFocus(false)
	f.count:SetNumeric(true)
	f.count:SetMaxLetters(4)
	if f.count.SetFontObject then f.count:SetFontObject("GameFontHighlightSmall") end
	f.count:SetScript("OnTextChanged", function(self, user) if user then CraftUI.Refresh() end end)
	f.count:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	f.count:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	-- the mouse wheel: a craft more or less (3 for a Juju's hand-in, 1 for
	-- most), ten with Shift; on the multiples of what one makes
	f.count:EnableMouseWheel(true)
	f.count:SetScript("OnMouseWheel", function(self, delta)
		local recipe = f.id and ns.RECIPES[f.id]
		local made = recipe and recipe[3] or 1
		local crafts = (IsShiftKeyDown and IsShiftKeyDown()) and 10 or 1
		local now = (tonumber(self:GetText()) or 0) / made
		now = delta > 0 and math.floor(now) or math.ceil(now)
		self:SetText(tostring(math.max(0, (now + delta * crafts) * made)))
		CraftUI.Refresh()
	end)
	f.max = SmallButton(f, L["Max"], 50)
	f.max:SetPoint("LEFT", f.count, "RIGHT", 8, 0)
	f.max:SetScript("OnClick", function()
		local plan = f.id and CraftUI.Plan(f.id, 1)
		if plan and plan.canMake and plan.canMake > 0 then
			f.count:SetText(tostring(plan.canMake))
			CraftUI.Refresh()
		end
	end)
	f.max:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(L["All I can make"])
		GameTooltip:Show()
	end)
	f.max:SetScript("OnLeave", function() GameTooltip:Hide() end)
	-- for that count: buying, crafting at market prices, what you spend
	f.totHead, f.totals = {}, {}
	for j, text in ipairs({ L["Buy"], L["Craft"], L["You spend"] }) do
		f.totHead[j] = Text(f, "GameFontDisableSmall", "RIGHT")
		f.totHead[j]:SetText(j == 3 and W.Color(GOLD, text) or text)
		f.totals[j] = Text(f, "GameFontHighlightSmall", "RIGHT")
	end
	f.totals.buy, f.totals.craft, f.totals.pocket = f.totals[1], f.totals[2], f.totals[3]

	f.reagents = {}
	for i = 1, MAX_REAGENTS do
		local line = Line(f)
		-- made itself: how, on lines of its own under it
		line.note = Text(f, "GameFontDisableSmall")
		if line.note.SetWordWrap then line.note:SetWordWrap(true) end
		if line.note.SetNonSpaceWrap then line.note:SetNonSpaceWrap(false) end
		-- hovered: on which character it is
		line.hit = CreateFrame("Frame", nil, f)
		line.hit:SetHeight(LH)
		line.hit:EnableMouse(true)
		line.hit:SetScript("OnEnter", function(self) if self.id then CraftUI.WhereTooltip(self, self.id) end end)
		line.hit:SetScript("OnLeave", function() GameTooltip:Hide() end)
		f.reagents[i] = line
	end

	-- the searches, shown at the auction house only
	f.searchItem = SmallButton(f, L["Search it"], 100)
	f.searchItem:SetScript("OnClick", function() CraftUI.SearchItem() end)
	f.searchReagents = SmallButton(f, L["Search reagents"], 100)
	f.searchReagents:SetScript("OnClick", function() CraftUI.SearchReagents() end)
	for _, b in ipairs({ f.searchItem, f.searchReagents }) do
		b:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			if self == f.searchItem then
				GameTooltip:SetText(#CraftUI.SameBuffList(f.id) > 0 and L["With the foods giving the same buff."]
					or L["Search it at the auction house"], 1, 1, 1, 1, true)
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
	f:Hide()
	return f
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

-- The "Same buff" lines from y down; returns the y under them.
local function DrawSameBuff(f, y, width)
	local list = CraftUI.SameBuffList(f.id)
	local shown = #list > 0
	f.sameTitle:SetShown(shown)
	for _, t in ipairs(f.sameHead) do t:SetShown(shown) end
	for i, b in ipairs(f.same) do if i > #list then b:Hide() end end
	if not shown then return y end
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
		b.cols[1]:SetText(Cell(r.buy, r.buy == best.buy and #rows > 1, Money(r.buy)))
		b.cols[2]:SetText(Cell(r.craft, r.craft == best.craft and #rows > 1, Money(r.craft)))
		b.cols[3]:SetText(Cell(r.canMake, r.canMake == best.make, tostring(r.canMake)))
	end
	-- each column as wide as its header and its numbers, from the right; the
	-- name gets what is left, cut short (the numbers never are)
	local ends, x = {}, width - PAD
	for j = 3, 1, -1 do
		ends[j] = x
		local w = W.TextWidth(f.sameHead[j])
		for i = 1, #rows do w = math.max(w, W.TextWidth(f.same[i].cols[j])) end
		x = x - w - COL_GAP
	end
	PlaceColumns(f, f.sameHead, y, ends[1], ends[2], ends[3])
	f.sameTitle:ClearAllPoints()
	f.sameTitle:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, y)
	f.sameTitle:SetPoint("TOPRIGHT", f, "TOPLEFT", x, y)
	y = y - LH
	for i, r in ipairs(rows) do
		local b = f.same[i]
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, y)
		b:SetPoint("RIGHT", f, "RIGHT", -PAD, 0)
		b.name:SetPoint("RIGHT", b, "LEFT", x - PAD, 0)
		for j = 1, 3 do
			b.cols[j]:ClearAllPoints()
			b.cols[j]:SetPoint("RIGHT", b, "LEFT", ends[j] - PAD, 0)
		end
		local name = ns.Catalog.Name(r.id)
		b.name:SetText(Icon(r.id) .. (r.id == f.id and W.Color(GOLD, name) or name))
		b:Show()
		y = y - LH
	end
	return y - 6
end

function CraftUI.Draw(f)
	local n = tonumber(f.count:GetText()) or 0
	local plan = CraftUI.Plan(f.id, n)
	if not plan then return end
	local recipe = ns.RECIPES[f.id]
	local width = f:GetWidth() or FREE_W
	ns.TrackerUI.PaintLike(f)

	-- the title: the consumable; Prepared, the feature, the prices' age
	f.titleIcon:SetTexture(ns.Catalog.Icon(f.id))
	f.name:SetText(ns.Catalog.Name(f.id))
	local age = CraftUI.PriceAgeText(f.id, recipe[4] ~= nil)
	f.sub:SetText(ns.DISPLAY_NAME .. " · " .. L["Craft or buy"] .. (age and (" · " .. age) or ""))
	local y = -PAD - 14 - 14 - 6

	-- one: bought, crafted (the cheaper green, the dearer red)
	local cheaper = Cheaper(plan.buyEach, plan.each)
	SetLine(f.each, L["Each"], Versus("buy", cheaper, L["buy %s"]:format(Money(plan.buyEach))) .. W.Color(GREY, "  ·  ")
		.. Versus("craft", cheaper, L["craft %s"]:format(Money(plan.each))))
	Place(f, f.each, y)
	y = y - LH
	-- what you can make with what you have; a quest's hand-in, several a craft
	local can = plan.canMake and L["You can make %d (%s runs out first)"]:format(plan.canMake, ns.Catalog.Name(plan.limit))
		or L["Its reagents are sold by vendors."]
	if recipe[4] then
		can = can .. " · " .. L["a quest's hand-in, %d each time"]:format(plan.made)
	elseif plan.made > 1 then
		can = can .. " · " .. L["%d per craft"]:format(plan.made)
	end
	SetLine(f.canMake, can)
	Place(f, f.canMake, y)
	y = y - LH - 6
	y = DrawSameBuff(f, y, width)

	-- the count: Quantity [n] Max
	f.countLabel:ClearAllPoints()
	f.countLabel:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, y - 3)
	y = y - 22
	-- for it: buy, craft, what you spend (three columns)
	local third = (width - 2 * PAD) / 3
	PlaceColumns(f, f.totHead, y, PAD + third, PAD + 2 * third, width - PAD)
	y = y - LH + 2
	local cheaperAll = Cheaper(plan.buy, plan.market)
	f.totals.buy:SetText(Versus("buy", cheaperAll, Total(plan.buy)))
	f.totals.craft:SetText(Versus("craft", cheaperAll, Total(plan.market)))
	f.totals.pocket:SetText(W.Color(GOLD, Total(plan.pocket)))
	PlaceColumns(f, f.totals, y, PAD + third, PAD + 2 * third, width - PAD)
	y = y - LH - 4

	-- the reagents for that count
	for i, line in ipairs(f.reagents) do
		local r = plan.reagents[i]
		if r then
			local right
			local note = {} -- made itself: how many from what
			if r.vendor and r.toBuy > 0 then
				right = W.Color(GREY, L["%d at a vendor (%s)"]:format(r.toBuy, Total(r.price and r.price * r.toBuy)))
			else
				-- what you have, what is left to buy; under it, what your raw
				-- ones make (the oil from the fish), what bought ones would
				right = L["have %d"]:format(r.have)
				if r.fromRaw > 0 then note[1] = L["%d to make"]:format(r.fromRaw) end
				if r.toBuy > 0 then
					local cost = Total(r.price and r.price * r.toBuy)
					if r.viaCraft then
						note[#note + 1] = L["%d to make from bought %s (%s)"]:format(r.toBuy,
							ns.Catalog.Name(r.sub.raw[1] and r.sub.raw[1].id or r.id), cost)
					else
						right = right .. L[", %d to buy (%s)"]:format(r.toBuy, cost)
					end
				end
				right = W.Color(r.toBuy > 0 and ORANGE or GREEN, right)
			end
			SetLine(line, r.need .. " " .. Icon(r.id) .. ns.Catalog.Name(r.id), right)
			Place(f, line, y)
			local h = LH
			line.note:SetShown(#note > 0)
			if #note > 0 then
				line.note:ClearAllPoints()
				line.note:SetPoint("TOPLEFT", f, "TOPLEFT", PAD + NOTE_INDENT, y - LH)
				-- a width of its own: wrapped in it, its height then known
				line.note:SetWidth(width - 2 * PAD - NOTE_INDENT)
				line.note:SetText(W.Color(r.toBuy > 0 and ORANGE or GREEN, table.concat(note, ", ")))
				h = h + math.max(LH, math.ceil(tonumber(line.note:GetStringHeight()) or 0) + 4)
			end
			line.hit:SetHeight(h)
			line.hit.id = r.id
			line.hit:ClearAllPoints()
			line.hit:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, y + 1)
			line.hit:SetPoint("RIGHT", f, "RIGHT", -PAD, 0)
			line.hit:Show()
			y = y - h
		else
			SetLine(line, nil, nil)
			line.note:Hide()
			line.hit:Hide()
		end
	end

	-- the searches, at the auction house
	local open = ns.Auction.IsOpen()
	f.searchItem:SetShown(open)
	f.searchReagents:SetShown(open)
	f.searchItem:SetEnabled(open)
	f.searchReagents:SetEnabled(open)
	if open then
		y = y - 4
		-- half each, unless a text needs more: the other one gets the rest
		-- (W.Button: never narrower than its text)
		local room = width - 2 * PAD - 6
		f.searchReagents:SetWidth(room / 2)
		f.searchItem:SetWidth(room - math.max(room / 2, tonumber(f.searchReagents:GetWidth()) or 0))
		f.searchItem:ClearAllPoints()
		f.searchItem:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, y)
		f.searchReagents:ClearAllPoints()
		f.searchReagents:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, y)
		y = y - 18
	end
	f.max:SetEnabled(plan.canMake ~= nil and plan.canMake > 0)
	f:SetHeight(-y + PAD)
	-- under the tracker: the tracker's room follows this height
	if f.underTracker and f.drawnHeight ~= f:GetHeight() then
		f.drawnHeight = f:GetHeight()
		ns.TrackerUI.Refresh()
	end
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
	-- what one can make, else 20 (on the multiples of what one makes: 21 for
	-- a Juju, 3 a hand-in); a unique one: what one may carry (1), more typed
	-- or scrolled for the next raids
	local made = ns.RECIPES[id][3] or 1
	local carry = not count and Carry(id)
	local start = count or carry or (plan and plan.canMake and plan.canMake > 0 and plan.canMake) or 20
	start = math.ceil(start / made) * made
	f.count:SetText(tostring(start))
	f:Show()
	CraftUI.Place() -- drawn there
	return true
end

-------------------------------------------------------------------------------
-- Where it sits: under the tracker (the tracker, while preparing at the
-- auction house, then scrolls to leave room: both within the auction
-- house's height), or where the player dragged it (remembered); its size
-------------------------------------------------------------------------------
function CraftUI.Place()
	local f = CraftUI.frame
	if not f then return end
	f:SetScale(ns.settings.craftScale or 1)
	f:ClearAllPoints()
	local pos, tracker = ns.settings.craftPos, ns.TrackerUI.frame
	f.underTracker = false
	local width = FREE_W
	if pos and pos[1] and pos[2] then
		f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", pos[1], pos[2])
	elseif pos == nil and tracker and tracker:IsVisible() then
		-- under it, as wide as it (in this window's own size)
		f:SetPoint("TOPLEFT", tracker, "BOTTOMLEFT", 0, -4)
		f.underTracker = true
		local tw = tonumber(tracker:GetWidth())
		local ts, fs = tonumber(tracker:GetEffectiveScale()) or 1, tonumber(f:GetEffectiveScale()) or 1
		if tw then width = math.max(MIN_W, tw * ts / fs) end
	else
		f:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
	end
	f:SetWidth(width)
	if f:IsShown() and f.id then CraftUI.Refresh() end
	if ns.TrackerUI.Refresh then ns.TrackerUI.Refresh() end
end

-- The window when it is shown under the tracker (the tracker leaves it
-- room), else nil.
function CraftUI.Docked()
	local f = CraftUI.frame
	return f and f:IsShown() and f.underTracker and f or nil
end

-- Its menu (the cog in its title bar).
-- Its settings, here and in the Settings tab (same values, same words).
function CraftUI.GetScale() return ns.settings.craftScale or 1 end
function CraftUI.SetScale(v)
	ns.settings.craftScale = math.abs(v - 1) > 0.001 and v or nil
	CraftUI.Place()
	if ns.ConfigUI.RefreshSettings then ns.ConfigUI.RefreshSettings() end
end
-- Under the tracker, or free: where it is now (centered until dragged when
-- it is not shown).
function CraftUI.SetFree(free)
	local f = CraftUI.frame
	if not free then
		ns.settings.craftPos = nil
	elseif ns.settings.craftPos == nil then
		local left, top = f and f:IsShown() and f:GetLeft(), f and f:IsShown() and f:GetTop()
		ns.settings.craftPos = left and top and { left, top } or {}
	end
	CraftUI.Place()
	if ns.ConfigUI.RefreshSettings then ns.ConfigUI.RefreshSettings() end
end
function CraftUI.PlacementMenu(_, root)
	root:CreateRadio(L["Under the tracker"], function() return ns.settings.craftPos == nil end, function() CraftUI.SetFree(false) end)
	root:CreateRadio(L["Where I drag it"], function() return ns.settings.craftPos ~= nil end, function() CraftUI.SetFree(true) end)
end

-- Its menu (the cog in its title bar), as the tracker's: placement, size,
-- then all the settings.
function CraftUI.Menu(_, root)
	root:CreateTitle(L["Placement"])
	CraftUI.PlacementMenu(_, root)
	root:CreateTitle(L["Size"])
	W.SizeRadios(root, CraftUI.GetScale, CraftUI.SetScale)
	root:CreateDivider()
	root:CreateButton(L["All settings..."], function() ns.ConfigUI.OpenSettings() end)
end

function CraftUI.Has(id) return ns.RECIPES ~= nil and ns.RECIPES[id] ~= nil end

-- A click on a line being prepared, at the auction house: the consumable
-- and its reagents searched at once, the window opened on it.
function CraftUI.SearchAndOpen(id)
	if not CraftUI.Has(id) then return ns.Auction.Search(id) end
	local missing = ns.Auction.ToBuy(id) or 0
	local list = { { id = id, quantity = missing > 0 and missing or nil } }
	-- the foods giving the same buff: which one to buy is decided there
	for _, o in ipairs(ns.Catalog.SameBuff(id)) do list[#list + 1] = { id = o } end
	-- the reagents, with what crafting the missing ones would need beyond
	-- what you have
	local plan = missing > 0 and CraftUI.Plan(id, missing) or nil
	local toBuy = {}
	for _, r in ipairs(plan and plan.reagents or {}) do toBuy[r.id] = r.toBuy end
	for i = 1, #ns.RECIPES[id][2], 2 do
		local reagent = ns.RECIPES[id][2][i]
		if not ns.Auction.FromVendor(reagent) then
			local n = toBuy[reagent]
			list[#list + 1] = { id = reagent, quantity = n and n > 0 and n or nil }
			-- made itself: its raw ones too (the fish of the oil)
			local made = CraftUI.Made(reagent)
			for _, raw in ipairs(made and made.raw or {}) do list[#list + 1] = { id = raw.id } end
		end
	end
	ns.Auction.SearchMany(list)
	return CraftUI.Open(id, nil, true)
end
