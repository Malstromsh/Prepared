-- ShConsums - CraftUI
-- "Craft or buy" for one consumable, in a window that stays open: its price
-- against its reagents', how many the reagents you have make, and for a
-- count of your choosing (crafting in bulk) what buying it, crafting it and
-- crafting its reagents too cost at market prices, with how many crafts; the
-- way chosen (kept for each consumable: Auction.CraftMode) sets the reagents
-- listed, the searches and what you spend (only what you lack).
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
-- One price among several: the cheapest, the dearest, or between (as is).
local function Ranked(price, low, high, text, plain)
	if not price or low == high or (price > low and price < high) then return text end
	local arrow, color = DOWN, GREEN
	if price == high then arrow, color = UP, RED end
	return (plain and "" or arrow) .. W.Color(color, text)
end
-- One at a time: a flask, a unique one (R.O.I.D.S.), the Blasted Lands' buffs
-- (more may be typed, for the next raids).
local function Single(id)
	local c = ns.Catalog.Get(id)
	return (c and c.k == "flask") or ns.Catalog.UniqueCount(id) or ns.Catalog.BLASTED_LANDS[id]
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

-- A reagent made itself: { raw = { { id, count } } (not the vendor's),
-- made (per craft) }, or nil.
function CraftUI.Made(id)
	local r = ns.RECIPES and ns.RECIPES[id]
	if not r then return nil end
	local out = { made = r[3] or 1, raw = {} }
	for i = 1, #r[2], 2 do
		if not ns.Auction.FromVendor(r[2][i]) then table.insert(out.raw, { id = r[2][i], count = r[2][i + 1] }) end
	end
	return out
end

-- Crafting simulated on a store: what you have of each item, taken from as
-- the crafts go (a bar used for the bomb is not there for its bolts) and
-- given what a craft makes beyond the need. Whole crafts only.
-- { pool = { [id] = left }, buy = { [id] = bought }, order = { ids bought },
-- crafts (done so far, at every level), counts, prices (looked up once,
-- shared by the copies) }
local NONE = math.huge -- the cost of what has no price

local function NewStore(stocked) return { pool = {}, buy = {}, order = {}, crafts = 0, counts = {}, prices = {}, stocked = stocked } end

local function CopyStore(s)
	local c = { pool = {}, buy = {}, order = {}, crafts = s.crafts, counts = s.counts, prices = s.prices, stocked = s.stocked }
	for id, n in pairs(s.pool) do c.pool[id] = n end
	for id, n in pairs(s.buy) do c.buy[id] = n end
	for i, id in ipairs(s.order) do c.order[i] = id end
	return c
end

local function Adopt(s, trial) s.pool, s.buy, s.order, s.crafts = trial.pool, trial.buy, trial.order, trial.crafts end

local function Left(s, id)
	if not s.pool[id] then
		if not s.counts[id] then s.counts[id] = s.stocked and CraftUI.Owned(id) or 0 end
		s.pool[id] = s.counts[id]
	end
	return s.pool[id]
end

-- Takes up to n from the store; returns how many are still needed.
local function Take(s, id, n)
	local taken = math.min(n, Left(s, id))
	s.pool[id] = s.pool[id] - taken
	return n - taken
end

local function BuyCost(s, id, n)
	if n <= 0 then return 0 end
	if s.prices[id] == nil then s.prices[id] = ns.Auction.UnitPrice(id) or NONE end
	return s.prices[id] * n
end

local function Buy(s, id, n)
	if n <= 0 then return 0 end
	if not s.buy[id] then s.order[#s.order + 1] = id end
	s.buy[id] = (s.buy[id] or 0) + n
	return BuyCost(s, id, n)
end

-- The recipe to follow for an item, unless already being followed (path) or
-- too deep (as Auction.MadeCost; path.max 1: no reagent made).
local function Recipe(id, path)
	local r = ns.RECIPES and ns.RECIPES[id]
	if r and not path[id] and path.n < (path.max or ns.Auction.MAX_DEPTH) then return r, r[3] or 1 end
end

-- What a recipe's crafts still need once the reagents you have are taken:
-- all of them first, before any is used to make another one.
local function TakeReagents(s, r, crafts)
	local short = {}
	for i = 1, #r[2], 2 do short[i] = Take(s, r[2][i], r[2][i + 1] * crafts) end
	return short
end

-- Whether the store makes these crafts, nothing bought but from vendors;
-- else false and the reagent that runs out.
local function CanCraft(s, id, crafts, path)
	local r = Recipe(id, path)
	if not r then return false end
	path[id], path.n = true, path.n + 1
	local short, out = TakeReagents(s, r, crafts), nil
	for i = 1, #r[2], 2 do
		local reagent = r[2][i]
		local need = Take(s, reagent, short[i])
		if need > 0 and not ns.Auction.FromVendor(reagent) then
			local sub, made = Recipe(reagent, path)
			local n = sub and math.ceil(need / made)
			if not (sub and CanCraft(s, reagent, n, path)) then out = reagent break end
			s.pool[reagent] = Left(s, reagent) + n * made - need
		end
	end
	path[id], path.n = nil, path.n - 1
	return out == nil, out
end

-- The most crafts, up to max, that the store makes.
local function MostCrafts(s, id, max, path)
	if CanCraft(CopyStore(s), id, max, path) then return max end
	local low, high = 0, max
	while high - low > 1 do
		local mid = math.floor((low + high) / 2)
		if CanCraft(CopyStore(s), id, mid, path) then low = mid else high = mid end
	end
	return low
end

local Craft

-- Gets n of an item the cheapest way: from the store, made from what it
-- holds, then bought, made from bought reagents, or both (whole crafts, the
-- rest bought). Returns the cost and how: { fromRaw, rawCost, crafted,
-- craftCost, bought, buyCost, from = { ids bought to make it } }.
local function Obtain(s, id, n, path)
	local how = { fromRaw = 0, rawCost = 0, crafted = 0, craftCost = 0, bought = 0, buyCost = 0, from = {} }
	n = Take(s, id, n)
	if n <= 0 then return 0, how end
	local r, made = Recipe(id, path)
	if r then
		-- from what you have: only the vendor's part is paid
		local crafts = MostCrafts(s, id, math.ceil(n / made), path)
		if crafts > 0 then
			local got = math.min(n, crafts * made)
			local trial = CopyStore(s)
			local cost = Craft(trial, id, crafts, got, path)
			if cost <= BuyCost(s, id, got) then
				Adopt(s, trial)
				how.fromRaw, how.rawCost = got, cost
				n = n - got
			end
		end
	end
	if n > 0 then
		local best, bestCost, bestMade, bestCraft = nil, BuyCost(s, id, n), 0, 0
		local full, whole = r and math.ceil(n / made) or 0, r and math.floor(n / made) or 0
		for _, crafts in ipairs(full == whole and { full } or { full, whole }) do
			if crafts > 0 then
				local got = math.min(n, crafts * made)
				local trial = CopyStore(s)
				local cost = Craft(trial, id, crafts, got, path)
				local total = cost + BuyCost(s, id, n - got)
				if total < bestCost then best, bestCost, bestMade, bestCraft = trial, total, got, cost end
			end
		end
		if best then
			for _, b in ipairs(best.order) do
				if b ~= id and best.buy[b] > (s.buy[b] or 0) and not ns.Auction.FromVendor(b) then how.from[#how.from + 1] = b end
			end
			Adopt(s, best)
		end
		how.crafted, how.craftCost = bestMade, bestCraft
		how.bought = n - bestMade
		how.buyCost = Buy(s, id, how.bought)
	end
	return how.rawCost + how.craftCost + how.buyCost, how
end

-- Makes an item, these crafts; what they make beyond wanted goes to the
-- store. Returns the cost; lines: filled with each reagent's { cost, how }.
function Craft(s, id, crafts, wanted, path, lines)
	local r, made = Recipe(id, path)
	path[id], path.n = true, path.n + 1
	s.crafts = s.crafts + crafts
	local short, total = TakeReagents(s, r, crafts), 0
	for i = 1, #r[2], 2 do
		local cost, how = Obtain(s, r[2][i], short[i], path)
		total = total + cost
		if lines then lines[#lines + 1] = { cost = cost, how = how } end
	end
	path[id], path.n = nil, path.n - 1
	if crafts * made > wanted then s.pool[id] = Left(s, id) + crafts * made - wanted end
	return total
end

-- How many of an item what you have makes (the vendors' reagents never run
-- out), and the reagent that runs out first; nil when all come from vendors.
-- mode "craft": from its own reagents only, none of them made.
local MOST = 65536
local function NewPath(mode) return { n = 0, max = mode == "craft" and 1 or nil } end
function CraftUI.CanMake(id, mode)
	local r = ns.RECIPES and ns.RECIPES[id]
	if not r then return nil end
	local s, path = NewStore(true), NewPath(mode)
	local high = 1
	while high < MOST and CanCraft(CopyStore(s), id, high, path) do high = high * 2 end
	if high >= MOST then return nil end
	local crafts = MostCrafts(s, id, high, path)
	local _, limit = CanCraft(CopyStore(s), id, crafts + 1, path)
	return crafts * (r[3] or 1), limit
end

-- For count of a consumable, in whole crafts, the way given (mode "craft":
-- its reagents bought ready made; "buy": bought itself; else the cheaper at
-- every level): { crafts (of it), allCrafts (its reagents' too, with what
-- you have), buy, market (all the reagents paid), pocket (only what you lack: the sum of the lines' spend;
-- copper, nil when a price is missing), reagents = { { id, need, have,
-- fromRaw (made from what you have), rawCost, crafted (made from bought
-- ones: from), craftCost, bought, buyCost, toBuy (crafted + bought), spend,
-- price (of one), vendor } }, shopping = { { id, quantity, vendor } } (what
-- is really bought, the fish rather than the oil), canMake, limit
-- (CraftUI.CanMake), all (counts from every character) }, or nil without a
-- recipe.
function CraftUI.Plan(id, count, mode)
	local craft = ns.Auction.CraftCost(id, mode)
	if not craft then return nil end
	if mode == "buy" then
		local price = ns.Auction.UnitPrice(id)
		local cost = price and price * count
		return { count = count, made = craft.made, crafts = 0, allCrafts = 0, buy = cost, pocket = cost, buyEach = price,
			reagents = {}, shopping = { { id = id, quantity = count } }, all = false }
	end
	local function Known(cost) return cost < NONE and cost or nil end
	local out = { count = count, made = craft.made, crafts = math.ceil(count / craft.made), reagents = {}, shopping = {}, all = false }
	local buy = ns.Auction.UnitPrice(id)
	out.buy = buy and buy * count
	out.each, out.buyEach = craft.each, buy
	out.canMake, out.limit = CraftUI.CanMake(id, mode)
	local wanted = out.crafts * out.made
	out.market = Known(Craft(NewStore(false), id, out.crafts, wanted, NewPath(mode)))
	local s, lines = NewStore(true), {}
	out.pocket = Known(Craft(s, id, out.crafts, wanted, NewPath(mode), lines))
	out.allCrafts = s.crafts
	for i, r in ipairs(craft.reagents) do
		local have, all = CraftUI.Owned(r.id)
		out.all = out.all or all
		local how = lines[i].how
		table.insert(out.reagents, { id = r.id, per = r.count, need = r.count * out.crafts, have = have, price = r.price,
			vendor = ns.Auction.FromVendor(r.id), spend = Known(lines[i].cost),
			fromRaw = how.fromRaw, rawCost = Known(how.rawCost), crafted = how.crafted, craftCost = Known(how.craftCost),
			bought = how.bought, buyCost = Known(how.buyCost), toBuy = how.crafted + how.bought, from = how.from })
	end
	for _, b in ipairs(s.order) do
		table.insert(out.shopping, { id = b, quantity = s.buy[b], vendor = ns.Auction.FromVendor(b) })
	end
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

-- What one consumable costs each way, and what you can make (crafted the way
-- chosen for it): the lines of "Same buff". { id, buy, craft, canMake } (nil
-- when unknown).
function CraftUI.Compare(id)
	local mode = ns.Auction.ReagentMode(id)
	local craft = ns.Auction.CraftCost(id, mode)
	return { id = id, buy = ns.Auction.UnitPrice(id), craft = craft and craft.each, canMake = (CraftUI.CanMake(id, mode)) }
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

local function SmallFonts(b)
	if b.SetNormalFontObject then b:SetNormalFontObject("GameFontNormalSmall") end
	if b.SetHighlightFontObject then b:SetHighlightFontObject("GameFontHighlightSmall") end
	if b.SetDisabledFontObject then b:SetDisabledFontObject("GameFontDisableSmall") end
	return b
end

local function SmallButton(f, text, width) return SmallFonts(W.Button(f, text, width, 18)) end

local COUNT_W = 44
local function CraftsText(n) return n == 1 and L["1 craft"] or L["%d crafts"]:format(n) end

-- Over the selector: the three ways, their price, their crafts.
local function ChoiceTooltip(owner)
	local f = CraftUI.frame
	local plans = f.plans
	if not plans then return end
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	GameTooltip:SetText(L["Buy or craft it"])
	local function Way(label, price, plan, text)
		GameTooltip:AddLine(" ")
		local right = Total(price)
		if plan ~= plans.buy then right = right .. "  ·  " .. CraftsText(plan.allCrafts) end
		GameTooltip:AddDoubleLine(label, right, 1, 0.82, 0, 1, 1, 1)
		GameTooltip:AddLine(text, 0.7, 0.7, 0.7, true)
		if plan ~= plans.buy then GameTooltip:AddLine(L["you spend %s"]:format(Total(plan.pocket)), 1, 1, 1) end
	end
	Way(L["Buy"], plans.buy.buy, plans.buy, ns.Auction.CanBuy(f.id) and L["Bought ready made."] or L["Never sold: it cannot be bought."])
	Way(L["Craft"], plans.craft.market, plans.craft, L["Crafted, its reagents bought ready made."])
	Way(L["Craft all"], plans.all.market, plans.all, ns.Auction.Layered(f.id)
		and L["Crafted, its reagents made too when that is cheaper, at every level."] or L["None of its reagents is made itself: the same as Craft."])
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine(L["Prices: all the reagents bought. Crafts and what you spend: with what you have."], 0.6, 0.6, 0.6, true)
	GameTooltip:AddLine(L["Kept for this consumable."], 0.6, 0.6, 0.6)
	GameTooltip:Show()
end

-- The quantity's right-click: all that what you have makes (crafting only).
function CraftUI.CountMenu(_, root)
	local f = CraftUI.frame
	local plan = f.plans and f.plans[ns.Auction.CraftMode(f.id)]
	local most = plan and plan.canMake or 0
	local b = root:CreateButton(L["All I can make (%d)"]:format(most), function()
		if most <= 0 then return end
		f.count:SetText(tostring(most))
		CraftUI.Refresh()
	end)
	if b and b.SetEnabled then b:SetEnabled(most > 0) end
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
	f.count:SetSize(COUNT_W, 18)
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
		self:SetText(tostring(math.max(1, now + delta * crafts) * made))
		CraftUI.Refresh()
	end)
	f.count:SetScript("OnMouseUp", function(self, button)
		if button == "RightButton" and ns.Auction.CraftMode(f.id) ~= "buy" then W.OpenMenu(self, CraftUI.CountMenu) end
	end)
	f.count:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(L["Quantity"])
		GameTooltip:AddLine(L["Mouse wheel: a craft more or less, 10 with Shift."], 1, 1, 1, true)
		if ns.Auction.CraftMode(f.id) ~= "buy" then GameTooltip:AddLine(L["Right-click: all I can make."], 1, 1, 1, true) end
		GameTooltip:Show()
	end)
	f.count:SetScript("OnLeave", function() GameTooltip:Hide() end)
	-- what the player does: all that is under it follows
	f.choice = W.Segmented(f, { { key = "buy", label = L["Buy"] }, { key = "craft", label = L["Craft"] }, { key = "all", label = L["Craft all"] } },
		180, 18, function(mode)
			ns.Auction.SetCraftMode(f.id, mode)
			CraftUI.Refresh()
		end)
	for _, b in ipairs(f.choice.buttons) do
		SmallFonts(b)
		if b.SetMotionScriptsWhileDisabled then b:SetMotionScriptsWhileDisabled(true) end
		b:SetScript("OnEnter", ChoiceTooltip)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	end
	-- for that count, each way: its price on the market, its crafts
	f.totHead, f.totals, f.crafts = {}, {}, {}
	for j, text in ipairs({ L["Buy"], L["Craft"], L["Craft all"] }) do
		f.totHead[j] = Text(f, "GameFontDisableSmall", "RIGHT")
		f.totHead[j]:SetText(text)
		f.totals[j] = Text(f, "GameFontHighlightSmall", "RIGHT")
		f.crafts[j] = Text(f, "GameFontDisableSmall", "RIGHT")
	end
	-- the way chosen: what you spend
	f.spend = Line(f, "GameFontNormalSmall")
	f.totals.buy, f.totals.craft, f.totals.all, f.totals.pocket = f.totals[1], f.totals[2], f.totals[3], f.spend.right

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

-- Where the three ways' columns end: a third of the width each, or as wide
-- as their texts ask; nil when they do not fit.
local function WaysColumns(f, width)
	local room, w, sum, fits = width - 2 * PAD, {}, 0, true
	for j = 1, 3 do
		w[j] = math.max(W.TextWidth(f.totHead[j]), W.TextWidth(f.totals[j]), W.TextWidth(f.crafts[j]))
		sum = sum + w[j]
		fits = fits and w[j] <= room / 3 - COL_GAP
	end
	if fits then return PAD + room / 3, PAD + 2 * room / 3, width - PAD end
	local free = (room - sum - 2 * COL_GAP) / 3
	if free < 0 then return nil end
	local first = PAD + w[1] + free
	return first, first + COL_GAP + w[2] + free, width - PAD
end

-- The three ways for the count, from y down: prices, crafts; returns the y
-- under them.
local function DrawWays(f, y, width)
	local plans = f.plans
	local prices = { plans.buy.buy or false, plans.craft.market or false, plans.all.market or false }
	local low, high
	for _, p in ipairs(prices) do
		if p then low, high = math.min(low or p, p), math.max(high or p, p) end
	end
	local function Prices(plain)
		for j, p in ipairs(prices) do f.totals[j]:SetText(Ranked(p, low, high, Total(p or nil), plain)) end
	end
	Prices(false)
	f.crafts[1]:SetText("")
	f.crafts[2]:SetText(CraftsText(plans.craft.allCrafts))
	f.crafts[3]:SetText(CraftsText(plans.all.allCrafts))
	local x1, x2, x3 = WaysColumns(f, width)
	if not x1 then
		-- too narrow: the colors alone say which is the cheapest
		Prices(true)
		x1, x2, x3 = WaysColumns(f, width)
		if not x1 then x1, x2, x3 = PAD + (width - 2 * PAD) / 3, PAD + 2 * (width - 2 * PAD) / 3, width - PAD end
	end
	PlaceColumns(f, f.totHead, y, x1, x2, x3)
	PlaceColumns(f, f.totals, y - LH + 2, x1, x2, x3)
	PlaceColumns(f, f.crafts, y - 2 * LH + 2, x1, x2, x3)
	return y - 3 * LH
end

-- Quantity [n] [Buy | Craft | Craft all], on one line whatever the font:
-- without its label when the three do not fit beside it.
local function DrawChoice(f, y, width, mode)
	f.choice:SetValue(mode)
	local canBuy = ns.Auction.CanBuy(f.id)
	f.choice.buy:SetEnabled(canBuy)
	f.choice.buy:SetAlpha(canBuy and 1 or 0.5)
	local x = PAD + W.TextWidth(f.countLabel) + 10
	local labelled = f.choice:Fit(width - PAD - (x + COUNT_W + 8))
	if not labelled then
		x = PAD + 6 -- the box's art starts a little before it
		f.choice:Fit(width - PAD - (x + COUNT_W + 8), true)
	end
	f.countLabel:SetShown(labelled)
	f.countLabel:ClearAllPoints()
	f.countLabel:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, y - 3)
	f.count:ClearAllPoints()
	f.count:SetPoint("TOPLEFT", f, "TOPLEFT", x, y)
	f.choice:ClearAllPoints()
	f.choice:SetPoint("TOPLEFT", f, "TOPLEFT", x + COUNT_W + 8, y)
	return y - 22
end

function CraftUI.Draw(f)
	local n = tonumber(f.count:GetText()) or 0
	if not CraftUI.Has(f.id) then return end
	local mode, craftMode = ns.Auction.CraftMode(f.id), ns.Auction.ReagentMode(f.id)
	local buying = mode == "buy"
	-- the three ways, compared; the same plan twice when no reagent is made
	local all = CraftUI.Plan(f.id, n, "all")
	f.plans = { buy = CraftUI.Plan(f.id, n, "buy"), all = all, craft = ns.Auction.Layered(f.id) and CraftUI.Plan(f.id, n, "craft") or all }
	local plan, crafted = f.plans[mode], f.plans[craftMode]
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
	local cheaper = Cheaper(crafted.buyEach, crafted.each)
	local function Each(money, way)
		SetLine(f.each, L["Each"], Versus("buy", cheaper, L["buy %s"]:format(money(crafted.buyEach))) .. W.Color(GREY, "  ·  ")
			.. Versus("craft", cheaper, ns.Auction.CraftText(f.id, way, money(crafted.each))))
	end
	local function TooLong() return W.TextWidth(f.each.left) + 8 + W.TextWidth(f.each.right) > width - 2 * PAD end
	Each(Money, craftMode)
	-- too long with the copper: rounded, then "craft" for both ways
	if TooLong() then Each(Total, craftMode) end
	if TooLong() then Each(Total, "craft") end
	Place(f, f.each, y)
	y = y - LH
	-- what you can make with what you have; a quest's hand-in, several a craft
	if buying then
		SetLine(f.canMake, nil, nil)
	else
		local can = plan.canMake and L["You can make %d (%s runs out first)"]:format(plan.canMake, ns.Catalog.Name(plan.limit))
			or L["Its reagents are sold by vendors."]
		if recipe[4] then
			can = can .. " · " .. L["a quest's hand-in, %d each time"]:format(plan.made)
		elseif plan.made > 1 then
			can = can .. " · " .. L["%d per craft"]:format(plan.made)
		end
		SetLine(f.canMake, can)
		Place(f, f.canMake, y)
		y = y - LH
	end
	y = DrawSameBuff(f, y - 6, width)

	-- the count and what the player does; each way's price and crafts; what
	-- the one chosen costs
	y = DrawChoice(f, y, width, mode)
	y = DrawWays(f, y, width)
	SetLine(f.spend, L["You spend"], W.Color(GOLD, Total(plan.pocket)))
	Place(f, f.spend, y)
	y = y - LH - 4

	-- the reagents for that count (none when it is bought)
	for i, line in ipairs(f.reagents) do
		local r = plan.reagents[i]
		if r then
			local right
			local note = {} -- made itself: how many from what
			if r.vendor and r.toBuy > 0 then
				right = W.Color(GREY, L["%d at a vendor (%s)"]:format(r.toBuy, Total(r.spend)))
			else
				-- what you have, what is left to buy; under it, what your raw
				-- ones make (the oil from the fish), what bought ones would
				right = L["have %d"]:format(r.have)
				if r.fromRaw > 0 then
					-- the vendor's part (the vials) is in what you spend
					note[1] = r.rawCost == 0 and L["%d to make"]:format(r.fromRaw)
						or L["%d to make (%s)"]:format(r.fromRaw, Total(r.rawCost))
				end
				if r.crafted > 0 then
					local names = {}
					for _, b in ipairs(r.from) do names[#names + 1] = ns.Catalog.Name(b) end
					note[#note + 1] = L["%d to make from bought %s (%s)"]:format(r.crafted,
						#names > 0 and table.concat(names, ", ") or ns.Catalog.Name(r.id), Total(r.craftCost))
				end
				if r.bought > 0 then right = right .. L[", %d to buy (%s)"]:format(r.bought, Total(r.buyCost)) end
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
	f.searchReagents:SetShown(open and not buying)
	f.searchItem:SetEnabled(open)
	f.searchReagents:SetEnabled(open)
	if open then
		y = y - 4
		-- half each, unless a text needs more: the other one gets the rest
		-- (W.Button: never narrower than its text)
		local room = width - 2 * PAD - 6
		f.searchReagents:SetWidth(room / 2)
		f.searchItem:SetWidth(buying and room + 6 or room - math.max(room / 2, tonumber(f.searchReagents:GetWidth()) or 0))
		f.searchItem:ClearAllPoints()
		f.searchItem:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, y)
		f.searchReagents:ClearAllPoints()
		f.searchReagents:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, y)
		y = y - 18
	end
	f:SetHeight(-y + PAD)
	-- under the tracker: the tracker's room follows this height
	if f.underTracker and f.drawnHeight ~= f:GetHeight() then
		f.drawnHeight = f:GetHeight()
		ns.TrackerUI.Refresh()
	end
end

-- Searches the consumable at the auction house, with the foods giving the
-- same buff (which one to buy is decided there); bought: with the count.
function CraftUI.SearchItem(id, quantity)
	local f = CraftUI.frame
	id = id or (f and f.id)
	if not id then return end
	if not quantity and f and id == f.id and ns.Auction.CraftMode(id) == "buy" then quantity = tonumber(f.count:GetText()) end
	if quantity == 0 then quantity = nil end
	local list = { { id = id, quantity = quantity } }
	for _, o in ipairs(ns.Catalog.SameBuff(id)) do list[#list + 1] = { id = o } end
	if #list == 1 and not quantity then return ns.Auction.Search(id) end
	return ns.Auction.SearchMany(list)
end

-- Searches the reagents at the auction house, with what is left to buy
-- for the count (all of them when none is missing); the vendors' left out.
-- The way chosen: the oil, or its fish when making it is cheaper.
function CraftUI.SearchReagents()
	local f = CraftUI.frame
	if not (f and f.id) then return end
	local mode = ns.Auction.CraftMode(f.id)
	if mode == "buy" then return CraftUI.SearchItem() end
	local plan = CraftUI.Plan(f.id, tonumber(f.count:GetText()) or 0, mode)
	if not plan then return end
	local list = {}
	-- an oil cheaper made: its raw ones (the fish), for what is left
	for _, b in ipairs(plan.shopping) do
		if not b.vendor then list[#list + 1] = { id = b.id, quantity = b.quantity } end
	end
	if #list == 0 then
		for _, r in ipairs(plan.reagents) do
			if not r.vendor then list[#list + 1] = { id = r.id } end
		end
	end
	return ns.Auction.SearchMany(list)
end

-- Where the quantity starts: what is left to get for the preset being
-- prepared, else for the active one; nothing missing: a stack, or one
-- (Single). On the multiples of what a craft makes (21 for a Juju, 3 a
-- hand-in), never 0.
function CraftUI.DefaultCount(id)
	local P = ns.Presets
	local function Missing(p, forKey)
		for _, r in ipairs(p and P.Shopping(p, forKey) or {}) do
			if r.id == id and (r.toGet or 0) > 0 then return r.toGet end
		end
	end
	local n = Missing(P.Preparing(), P.PreparingFor()) or Missing((P.Active()))
	if not n then
		local c = ns.Catalog.Get(id)
		-- the stack not known yet: the count by kind a preset uses
		n = Single(id) and 1 or P.StackSize(id) or P.DEFAULT_WANT[c and c.k or "other"] or 1
	end
	local made = ns.RECIPES[id] and ns.RECIPES[id][3] or 1
	return math.max(1, math.ceil(n / made)) * made
end

-- Opens the window on a consumable (count: the one to start with, else
-- CraftUI.DefaultCount), beside the tracker unless moved.
function CraftUI.Open(id, count, fromAuction)
	if not (ns.RECIPES and ns.RECIPES[id]) then return false end
	local f = CraftUI.frame or Create()
	f.id = id
	-- opened at the auction house: closed with it; from the editor: stays
	f.fromAuction = fromAuction == true
	local made = ns.RECIPES[id][3] or 1
	f.count:SetText(tostring(count and math.ceil(count / made) * made or CraftUI.DefaultCount(id)))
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
-- and its reagents searched at once (what the way chosen for it needs: it
-- alone when bought, its own reagents, or theirs too), the window opened on
-- it.
function CraftUI.SearchAndOpen(id)
	if not CraftUI.Has(id) then return ns.Auction.Search(id) end
	local mode = ns.Auction.CraftMode(id)
	local count = CraftUI.DefaultCount(id) -- the window's
	if mode == "buy" then
		CraftUI.SearchItem(id, count)
		return CraftUI.Open(id, count, true)
	end
	local missing = ns.Auction.ToBuy(id) or 0
	local list = { { id = id, quantity = missing > 0 and missing or nil } }
	-- the foods giving the same buff: which one to buy is decided there
	for _, o in ipairs(ns.Catalog.SameBuff(id)) do list[#list + 1] = { id = o } end
	-- the reagents, with what crafting the missing ones would need beyond
	-- what you have
	local plan = missing > 0 and CraftUI.Plan(id, count, mode) or nil
	local toBuy, seen = {}, {}
	for _, b in ipairs(plan and plan.shopping or {}) do toBuy[b.id] = b.quantity end
	-- a reagent made itself: its raw ones too, at every level (the fish of
	-- the oil; the bars of the bolts, their ore)
	local function AddRaw(item)
		for _, raw in ipairs(CraftUI.Made(item).raw) do
			if not seen[raw.id] then
				seen[raw.id] = true
				list[#list + 1] = { id = raw.id, quantity = toBuy[raw.id] }
				if mode == "all" and CraftUI.Has(raw.id) then AddRaw(raw.id) end
			end
		end
	end
	AddRaw(id)
	ns.Auction.SearchMany(list)
	return CraftUI.Open(id, count, true)
end
