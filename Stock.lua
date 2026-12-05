-- ShConsums - Stock
-- How many of an item the character carries, keeps in the bank and has in
-- its mailbox, and what the other characters of the account (same realm and
-- faction: mail reaches them) have. Each character's bags (char.bags), bank
-- (char.bank, read when open) and mailbox (char.mail, read when open) are
-- remembered for the others. Mail sent to one of them counts in its mailbox
-- until it opens it.
local _, ns = ...

local Stock = { name = "Stock" }
ns.Stock = Stock

local function Count(id, includeBank)
	if C_Item and C_Item.GetItemCount then
		local ok, n = pcall(C_Item.GetItemCount, id, includeBank)
		if ok and type(ns.Public(n)) == "number" then return n end
	end
	if GetItemCount then
		local ok, n = pcall(GetItemCount, id, includeBank)
		if ok and type(ns.Public(n)) == "number" then return n end
	end
	return 0
end

-- Counts add up the ids of one consumable (Catalog.Equivalents).
function Stock.Bags(id)
	local n = 0
	for _, i in ipairs(ns.Catalog.Equivalents(id)) do n = n + Count(i, false) end
	return n
end

function Stock.Bank(id)
	local n = 0
	for _, i in ipairs(ns.Catalog.Equivalents(id)) do
		if Stock.bankOpen then n = n + math.max(0, Count(i, true) - Count(i, false))
		else n = n + (ns.char.bank[i] or 0) end
	end
	return n
end

-- What this character's mailbox holds (read when open, remembered).
function Stock.Mail(id)
	local n = 0
	for _, i in ipairs(ns.Catalog.Equivalents(id)) do n = n + ((ns.char.mail or {})[i] or 0) end
	return n
end

-- The account's other characters that mail reaches: same realm, same faction.
-- Their realm and name are kept (char.realm, char.name), else read from the
-- key "Name-Realm".
function Stock.OtherChars()
	local me, realm = ns.CharKey(), GetRealmName()
	local out = {}
	for key, char in pairs(ns.db.chars or {}) do
		local suffix = "-" .. (realm or "")
		local sameRealm = char.realm and char.realm == realm or (key:sub(-#suffix) == suffix)
		if key ~= me and sameRealm and (not char.faction or not ns.char.faction or char.faction == ns.char.faction) then
			out[#out + 1] = { key = key, name = char.name or key:sub(1, #key - #suffix), char = char }
		end
	end
	table.sort(out, function(a, b) return a.key < b.key end)
	return out
end

-- What another character has of an item, as last seen: bags, bank, mail.
function Stock.Of(key, id)
	local char = ns.db.chars and ns.db.chars[key]
	local bags, bank, mail = 0, 0, 0
	if char then
		for _, i in ipairs(ns.Catalog.Equivalents(id)) do
			bags = bags + ((char.bags or {})[i] or 0)
			bank = bank + ((char.bank or {})[i] or 0)
			mail = mail + ((char.mail or {})[i] or 0)
		end
	end
	return bags, bank, mail
end

-- What the other characters have of an item: { { name, n, bags, bank, mail } },
-- the most first. exclude: a character key left out (the one prepared for).
function Stock.Alts(id, exclude)
	local out = {}
	local ids = ns.Catalog.Equivalents(id)
	for _, o in ipairs(Stock.OtherChars()) do
		if o.key ~= exclude then
			local bags, bank, mail = 0, 0, 0
			for _, i in ipairs(ids) do
				bags = bags + ((o.char.bags or {})[i] or 0)
				bank = bank + ((o.char.bank or {})[i] or 0)
				mail = mail + ((o.char.mail or {})[i] or 0)
			end
			local n = bags + bank + mail
			if n > 0 then out[#out + 1] = { name = o.name, key = o.key, n = n, bags = bags, bank = bank, mail = mail } end
		end
	end
	table.sort(out, function(a, b) return a.n > b.n end)
	return out
end

-- Items worth remembering in the bank: every consumable the data knows and
-- every item of a preset.
local function TrackedIds()
	local ids = {}
	for id in pairs(ns.Catalog.byId) do ids[id] = true end
	for _, p in ipairs(ns.db.presets) do
		for _, e in ipairs(p.items) do ids[e.id] = true end
	end
	return ids
end

function Stock.ScanBank()
	if not Stock.bankOpen then return end
	local bank = {}
	for id in pairs(TrackedIds()) do
		local n = math.max(0, Count(id, true) - Count(id, false))
		if n > 0 then bank[id] = n end
	end
	ns.char.bank = bank
	ns.char.bankSeen = time and time() or nil
	Stock.Changed()
end

-- The bags, for the other characters to see.
function Stock.ScanBags()
	local bags = {}
	for id in pairs(TrackedIds()) do
		local n = Count(id, false)
		if n > 0 then bags[id] = n end
	end
	ns.char.bags = bags
end

-- The mailbox while open: every attachment of a tracked item.
function Stock.ScanMail()
	if not (GetInboxNumItems and GetInboxItem) then return end
	local tracked, mail = TrackedIds(), {}
	for i = 1, (GetInboxNumItems() or 0) do
		for a = 1, (ATTACHMENTS_MAX_RECEIVE or 16) do
			local _, itemID, _, count = GetInboxItem(i, a)
			itemID = tonumber(itemID)
			if itemID and tracked[itemID] then mail[itemID] = (mail[itemID] or 0) + (tonumber(count) or 1) end
		end
	end
	ns.char.mail = mail
	ns.char.mailSeen = time and time() or nil
	Stock.Changed()
end

-- Mail sent to another character of the account: in its mailbox from now.
local sending
function Stock.OnSendMail(recipient)
	sending = nil
	if not (recipient and GetSendMailItem) then return end
	local name, realm = recipient:match("^([^%-]+)%-?(.*)$")
	if not name then return end
	name = name:sub(1, 1):upper() .. name:sub(2):lower()
	local key = name .. "-" .. ((realm and realm ~= "") and realm or (GetRealmName() or "?"))
	if not (ns.db.chars and ns.db.chars[key]) then return end
	local items = {}
	for i = 1, (ATTACHMENTS_MAX_SEND or 12) do
		local _, itemID, _, count = GetSendMailItem(i)
		itemID = tonumber(itemID)
		if itemID then items[itemID] = (items[itemID] or 0) + (tonumber(count) or 1) end
	end
	sending = { key = key, items = items }
end

function Stock.OnMailSent()
	if not sending then return end
	local char = ns.db.chars[sending.key]
	char.mail = char.mail or {}
	for id, n in pairs(sending.items) do char.mail[id] = (char.mail[id] or 0) + n end
	sending = nil
	Stock.Changed()
end

local listeners = {}
function Stock.Listen(fn) table.insert(listeners, fn) end
function Stock.Changed()
	for _, fn in ipairs(listeners) do ns.SafeCall("Stock listener", fn) end
end

-- On opening the bank: what the active preset should take from it.
local function BankReminder()
	local p = ns.Presets.Active()
	if not p then return end
	local parts = {}
	for _, row in ipairs(ns.Presets.Shopping(p)) do
		if row.fromBank > 0 then parts[#parts + 1] = string.format("%dx %s", row.fromBank, ns.Catalog.Name(row.id)) end
	end
	if #parts > 0 then ns.Print("take from the bank for %s: %s", p.name, table.concat(parts, ", ")) end
end

-- Bought at the auction house (a buyout, Auctionator's included): in this
-- character's mailbox from then, until the mailbox is opened and read.
-- The bid is held until the game says the auction is won.
local bought = {}
function Stock.OnBid(listType, index, bid)
	if not GetAuctionItemInfo then return end
	local name, _, count, _, _, _, _, _, _, buyout, _, _, _, _, _, _, itemID = GetAuctionItemInfo(listType, index)
	itemID, buyout = tonumber(itemID), tonumber(buyout) or 0
	if not (name and itemID and buyout > 0 and (tonumber(bid) or 0) >= buyout) then return end
	local now = GetTime()
	for i = #bought, 1, -1 do if now - bought[i].at > 60 then table.remove(bought, i) end end
	bought[#bought + 1] = { name = name, id = itemID, count = tonumber(count) or 1, at = now }
end

function Stock.OnSystemMessage(_, message)
	if not (ERR_AUCTION_WON_S and message) or #bought == 0 then return end
	for i, b in ipairs(bought) do
		-- "You won an auction for Elixir of Greater Defense", some clients
		-- adding the count: " (x2)"
		local won = ERR_AUCTION_WON_S:format(b.name)
		local rest = message:sub(1, #won) == won and message:sub(#won + 1)
		if rest and (rest == "" or rest:match("^ %(x%d+%)$")) then
			table.remove(bought, i)
			if TrackedIds()[b.id] then
				ns.char.mail = ns.char.mail or {}
				ns.char.mail[b.id] = (ns.char.mail[b.id] or 0) + (tonumber(rest:match("%(x(%d+)%)")) or b.count)
				Stock.Changed()
			end
			return
		end
	end
end

function Stock.OnLogin()
	local scan = ns.Debounce(0.5, Stock.ScanBank)
	ns.On("BANKFRAME_OPENED", function()
		Stock.bankOpen = true
		Stock.ScanBank()
		BankReminder()
	end)
	ns.On("BANKFRAME_CLOSED", function()
		Stock.bankOpen = false
		Stock.Changed()
	end)
	ns.On("PLAYERBANKSLOTS_CHANGED", scan)
	local scanBags = ns.Debounce(1, Stock.ScanBags)
	ns.On("BAG_UPDATE_DELAYED", function()
		if Stock.bankOpen then scan() end
		scanBags()
		Stock.Changed()
	end)
	C_Timer.After(3, Stock.ScanBags)
	local scanMail = ns.Debounce(0.3, Stock.ScanMail)
	ns.On("MAIL_SHOW", scanMail)
	ns.On("MAIL_INBOX_UPDATE", scanMail)
	ns.On("MAIL_SEND_SUCCESS", Stock.OnMailSent)
	ns.On("MAIL_FAILED", function() sending = nil end)
	if hooksecurefunc and SendMail then hooksecurefunc("SendMail", Stock.OnSendMail) end
	if hooksecurefunc and PlaceAuctionBid then hooksecurefunc("PlaceAuctionBid", Stock.OnBid) end
	ns.On("CHAT_MSG_SYSTEM", Stock.OnSystemMessage)
end
ns.RegisterModule(Stock)
