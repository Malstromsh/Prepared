-- ShConsums - Stock
-- How many of an item the character carries, keeps in the bank and has in
-- its mailbox, and what the other characters of the account (same realm and
-- faction: mail reaches them) have. Each character's bags (char.bags), bank
-- (char.bank, read when open) and mailbox (char.mail, read when open) are
-- remembered for the others. Mail sent to one of them counts in its mailbox
-- until it opens it.
local _, ns = ...
local L = ns.L -- the client's language (Locales.lua)

local Stock = { name = "Stock" }
ns.Stock = Stock

-- Free slots of the ordinary bags (a herb bag, a quiver or a soul bag
-- holds no consumable).
function Stock.FreeSlots()
	local free = 0
	local api = C_Container and C_Container.GetContainerNumFreeSlots or GetContainerNumFreeSlots
	if not api then return nil end
	for bag = 0, (NUM_BAG_SLOTS or 4) do
		local ok, n, family = pcall(api, bag)
		if ok and tonumber(n) and (tonumber(family) or 0) == 0 then free = free + n end
	end
	return free
end

-- The bag room a preset asks for: { extra (slots to fill beyond those its
-- consumables already take), free, items = { { id, want, have, slots,
-- used } }, unknown = { ids without a stack size yet } }. Bags only: what
-- is in the bank or the mail would come to the bags. An item in two entries
-- (a stone for each hand) fills its stacks together.
function Stock.BagRoom(p)
	local out = { extra = 0, free = Stock.FreeSlots(), items = {}, unknown = {} }
	local wants, ids = {}, {}
	for _, e in ipairs(ns.Presets.Enabled(p)) do
		if not wants[e.id] then ids[#ids + 1] = e.id end
		wants[e.id] = (wants[e.id] or 0) + (tonumber(e.want) or 0)
	end
	for _, id in ipairs(ids) do
		local want = wants[id]
		if want > 0 then
			local stack = ns.Presets.StackSize(id)
			if not stack then
				out.unknown[#out.unknown + 1] = id
			else
				local have = Stock.Count(id, false)
				local slots, used = math.ceil(want / stack), math.ceil(have / stack)
				out.extra = out.extra + math.max(0, slots - used)
				out.items[#out.items + 1] = { id = id, want = want, have = have, slots = slots, used = used }
			end
		end
	end
	return out
end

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

Stock.Count = Count

-- Counts add up the ids of one consumable (Catalog.Equivalents).
function Stock.Bags(id)
	local n = 0
	for _, i in ipairs(ns.Catalog.Equivalents(id)) do n = n + Count(i, false) end
	return n
end

-- A Juju that cannot be used: the Cache of Mau'ari is not in the bags.
function Stock.JujuBlocked(id)
	return ns.Catalog.JUJUS[id] == true and Stock.Bags(ns.Catalog.MAUARI_CACHE) == 0
end

-- A Juju in the preset and no Cache of Mau'ari in the bags: it could not be used.
function Stock.CacheMissing(p)
	for _, e in ipairs(ns.Presets.Enabled(p)) do
		if Stock.JujuBlocked(e.id) then return true end
	end
	return false
end

-- Where the Cache of Mau'ari is (bound to the character: its bags or its
-- bank, or thrown away): "bags", "bank", "unknown" (a bank never read, or not
-- since the addon looks for the Cache in it) or "none".
function Stock.CacheWhere()
	local id = ns.Catalog.MAUARI_CACHE
	if Stock.Bags(id) > 0 then return "bags" end
	if Stock.Bank(id) > 0 then return "bank" end
	local char = ns.char
	if Stock.bankOpen or (char.bankSeen and char.bankCacheRead == char.bankSeen) then return "none" end
	return "unknown"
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
-- What the mail being written holds (attached, not sent yet): still here.
function Stock.Attached(id)
	if not (GetSendMailItem and Stock.mailOpen) then return 0 end
	local ids, n = {}, 0
	for _, i in ipairs(ns.Catalog.Equivalents(id)) do ids[i] = true end
	for i = 1, (ATTACHMENTS_MAX_SEND or 12) do
		local _, itemID, _, count = GetSendMailItem(i)
		if ids[tonumber(itemID) or 0] then n = n + (tonumber(count) or 1) end
	end
	return n
end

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
	-- two of the same first name (Solly Shaman, Solly Paladin): their full
	-- name, else their class
	local seen = {}
	for _, o in ipairs(out) do seen[o.name] = (seen[o.name] or 0) + 1 end
	if seen[ns.char.name or ""] then seen[ns.char.name] = seen[ns.char.name] + 1 end
	for _, o in ipairs(out) do
		if seen[o.name] > 1 then
			local class = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[o.char.class or ""] or o.char.class
			o.name = o.char.fullName or (class and (o.name .. " (" .. class .. ")")) or o.name
		end
	end
	table.sort(out, function(a, b) return a.key < b.key end)
	return out
end

-- The bank alt: the character the mails are written to by default when one empties the
-- bags, chosen for each character (char.bankAlt): two of them may not have the
-- same. Returns its key, or nil: none (the player writes the name in the mail),
-- or not known any more.
function Stock.BankAlt()
	local key = ns.char.bankAlt
	return key and key ~= ns.CharKey() and ns.db.chars[key] and key or nil
end
-- name: a favorite instead, a character of another account.
function Stock.SetBankAlt(key, name)
	ns.char.bankAlt, ns.char.bankAltName = key, not key and name or nil
	Stock.Changed()
end
-- Its full name, one of the account's or a favorite; nil: none.
function Stock.BankAltName()
	local key = Stock.BankAlt()
	if key then return Stock.FullName(key) or key end
	return ns.char.bankAltName and Stock.Favorite(ns.char.bankAltName) or nil
end

-- The favorites: names mails go to without a warning (characters of another
-- account, friends), for every character of the account on this realm.
local function Trim(text) return (tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
-- In lower case, the accented capitals too (string.lower leaves them).
function Stock.Fold(text)
	return (tostring(text or ""):gsub("[A-Z]", string.lower):gsub("\195([\128-\158])", function(c) return "\195" .. string.char(c:byte() + 32) end))
end
function Stock.Favorites()
	local all, realm = ns.db.mailFavorites, GetRealmName and GetRealmName() or ""
	return all and all[realm] or {}
end
-- The favorite of that name as it was written, or nil.
function Stock.Favorite(name)
	local wanted = Stock.Fold(Trim(name))
	for _, f in ipairs(Stock.Favorites()) do if Stock.Fold(f) == wanted then return f end end
end
-- Returns its name, nil without one.
function Stock.AddFavorite(name)
	name = Trim(name)
	if name == "" then return nil end
	local known = Stock.Favorite(name)
	if known then return known end
	local realm = GetRealmName and GetRealmName() or ""
	ns.db.mailFavorites = ns.db.mailFavorites or {}
	local list = ns.db.mailFavorites[realm] or {}
	ns.db.mailFavorites[realm] = list
	list[#list + 1] = name
	table.sort(list)
	Stock.Changed()
	return name
end
function Stock.RemoveFavorite(name)
	local list = Stock.Favorites()
	for i = #list, 1, -1 do if list[i] == name then table.remove(list, i) end end
	local classes = ns.db.mailFavoriteClass and ns.db.mailFavoriteClass[GetRealmName and GetRealmName() or ""]
	if classes then classes[name] = nil end
	Stock.Changed()
end

-- The guild's members, { { name (as mail wants it), class } }: the roster the game
-- already holds, maybe partial. Never asked for: C_GuildInfo.GuildRoster shows the
-- "blocked" dialog on Forever. Read when needed, again once it changed.
local guild
function Stock.Guild()
	if guild or ns.InCombat() then return guild or {} end
	guild = {}
	if not (IsInGuild and IsInGuild() and GetNumGuildMembers and GetGuildRosterInfo) then return guild end
	for i = 1, tonumber(ns.Public((GetNumGuildMembers()))) or 0 do
		local name, _, _, _, _, _, _, _, _, _, class = GetGuildRosterInfo(i)
		name, class = ns.Public(name), ns.Public(class)
		if type(name) == "string" and name ~= "" then
			guild[#guild + 1] = { name = Ambiguate and Ambiguate(name, "mail") or name, class = class }
		end
	end
	return guild
end

-- A favorite's class (its file name, "MAGE"), for its color: the guild's roster
-- says it, remembered (db.mailFavoriteClass) for when it does not; nil: unknown.
function Stock.FavoriteClass(name)
	local realm = GetRealmName and GetRealmName() or ""
	local known = ns.db.mailFavoriteClass and ns.db.mailFavoriteClass[realm]
	local wanted = Stock.Fold(name)
	for _, m in ipairs(Stock.Guild()) do
		if m.class and Stock.Fold(m.name) == wanted then
			if not (known and known[name] == m.class) then
				ns.db.mailFavoriteClass = ns.db.mailFavoriteClass or {}
				ns.db.mailFavoriteClass[realm] = ns.db.mailFavoriteClass[realm] or {}
				ns.db.mailFavoriteClass[realm][name] = m.class
			end
			return m.class
		end
	end
	return known and known[name]
end

-- The names that what is typed may begin: the account's characters, the favorites,
-- then the guild, { name, class, from = "char", "favorite" or "guild" }; in each the
-- names it begins, then those with a word it begins (a surname). most: how many.
-- kinds: those kept ({ char = true, ... }; nil: all); all: nothing typed lists them all.
function Stock.Suggest(text, most, kinds, all)
	local wanted, out, seen = Stock.Fold(Trim(text)), {}, {}
	if wanted == "" and not all then return out end
	seen[Stock.Fold(ns.char.fullName or ns.char.name)] = true
	local function Add(list, from)
		local rest = {}
		table.sort(list, function(a, b) return a.name < b.name end)
		for _, c in ipairs(list) do
			local fold = Stock.Fold(c.name)
			local at = not seen[fold] and (wanted == "" and 1 or (" " .. fold):find(" " .. wanted, 1, true))
			if at then
				seen[fold], c.from = true, from
				if at == 1 then out[#out + 1] = c else rest[#rest + 1] = c end
			end
		end
		for _, c in ipairs(rest) do out[#out + 1] = c end
	end
	local chars, favorites, members = {}, {}, {}
	kinds = kinds or { char = true, favorite = true, guild = true }
	-- the account's and the favorites read as known even when not listed
	for _, o in ipairs(Stock.OtherChars()) do chars[#chars + 1] = { name = Stock.FullName(o.key) or o.name, class = o.char.class } end
	for _, name in ipairs(Stock.Favorites()) do favorites[#favorites + 1] = { name = name, class = Stock.FavoriteClass(name) } end
	if kinds.guild then
		for _, m in ipairs(Stock.Guild()) do members[#members + 1] = { name = m.name, class = m.class } end
	end
	Add(chars, "char"); Add(favorites, "favorite"); Add(members, "guild")
	for i = #out, 1, -1 do if not kinds[out[i].from] then table.remove(out, i) end end
	for i = #out, most + 1, -1 do out[i] = nil end
	return out
end

-- Forever: a first name alone is refused by the game, the full one is known once
-- that character logs on.
function Stock.NoFullName(key)
	return not ns.db.chars[key].fullName and GetRealmName ~= nil and GetRealmName() == ""
end

-- Who a name typed is: { name (as the game wants it), key (the account's), noFull,
-- favorite, guild (a member of it), own (the character played) }; nil without a name. A first name that
-- two of the account's characters share is none of them: not guessed.
function Stock.Recipient(text)
	text = Trim(text)
	if text == "" then return nil end
	local Fold = Stock.Fold
	local wanted, me = Fold(text), ns.char
	if wanted == Fold(me.fullName or me.name) or wanted == Fold(ns.CharKey()) then return { name = text, own = true } end
	local function Own(o) return { name = Stock.FullName(o.key) or o.name, key = o.key, noFull = Stock.NoFullName(o.key) } end
	local first, count = nil, 0
	for _, o in ipairs(Stock.OtherChars()) do
		local name = o.char.name or o.key:match("^(.-)%-") or o.key
		if Fold(o.char.fullName) == wanted or Fold(o.key) == wanted then return Own(o) end
		if Fold(name) == wanted then first, count = o, count + 1 end
	end
	local favorite = Stock.Favorite(text)
	if favorite then return { name = favorite, favorite = true } end
	if count == 1 then return Own(first) end
	for _, m in ipairs(Stock.Guild()) do
		if Fold(m.name) == wanted then return { name = m.name, guild = true } end
	end
	return { name = text }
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
-- others: Stock.OtherChars, worked out once for several items.
function Stock.Alts(id, exclude, others)
	local out = {}
	local ids = ns.Catalog.Equivalents(id)
	for _, o in ipairs(others or Stock.OtherChars()) do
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
-- Built once, again when the presets change (not at every scan).
local tracked
local function TrackedIds()
	if tracked then return tracked end
	tracked = {}
	for id in pairs(ns.Catalog.byId) do tracked[id] = true end
	tracked[ns.Catalog.MAUARI_CACHE] = true
	for _, p in ipairs(ns.db.presets) do
		for _, e in ipairs(p.items) do tracked[e.id] = true end
	end
	return tracked
end
function Stock.ForgetTracked() tracked = nil end

-- The containers' slots read one by one (a hundred or so), keeping the
-- tracked items: asking the game for each of the 440 tracked items took
-- some 6 ms at each bag change. nil when the game has no such API.
local function ReadSlots(containers)
	local C = C_Container
	if not (C and C.GetContainerNumSlots and C.GetContainerItemID and C.GetContainerItemInfo) then return nil end
	local tracked, out = TrackedIds(), {}
	for _, bag in ipairs(containers) do
		for slot = 1, (C.GetContainerNumSlots(bag) or 0) do
			local id = C.GetContainerItemID(bag, slot)
			if id and tracked[id] then
				local info = C.GetContainerItemInfo(bag, slot)
				out[id] = (out[id] or 0) + (info and info.stackCount or 1)
			end
		end
	end
	return out
end

-- The containers, numbered as the client does (as Syndicator, Baganator's
-- library, reads them): Forever has a reagent bag (5: crafting reagents go
-- there) and a bank in tabs (CharacterBankTab_N); classic clients a bank
-- (-1) and bank bags after the bags.
local function BagIds()
	local ids = {}
	for bag = 0, (NUM_BAG_SLOTS or 4) do ids[#ids + 1] = bag end
	local reagent = Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag
	if reagent then ids[#ids + 1] = reagent end
	return ids
end

local function BankIds()
	local index = Enum and Enum.BagIndex
	if index and index.CharacterBankTab_1 then
		local ids = {}
		for i = 1, 9 do
			local tab = index["CharacterBankTab_" .. i]
			if tab then ids[#ids + 1] = tab end
		end
		return ids
	end
	local ids = { (index and index.Bank) or BANK_CONTAINER or -1 }
	local first = (NUM_BAG_SLOTS or 4) + 1
	for bag = first, first + (NUM_BANKBAGSLOTS or 6) - 1 do ids[#ids + 1] = bag end
	return ids
end
Stock.BagIds, Stock.BankIds = BagIds, BankIds

-------------------------------------------------------------------------------
-- /cons check: what the addon has kept, against what the game says now.
-- Each part read two ways where it can (slot by slot, and the game's own
-- count): a difference shows a client the addon reads wrong (Forever's
-- reagent bag read as the bank was one). Returns { ok = {...}, bad = {...} }.
-------------------------------------------------------------------------------
local function Compare(label, kept, live, out, ids)
	local wrong = 0
	for id in pairs(ids) do
		local a, b = (kept[id] or 0), (live[id] or 0)
		if a ~= b then
			wrong = wrong + 1
			if wrong <= 5 then
				out.bad[#out.bad + 1] = string.format(L["%s, %s: kept %d, the game %d"], label, ns.Catalog.Name(id), a, b)
			end
		end
	end
	if wrong > 5 then out.bad[#out.bad + 1] = string.format(L["%s: %d more differences"], label, wrong - 5) end
	return wrong == 0
end

local function Union(...)
	local ids = {}
	for _, t in ipairs({ ... }) do for id in pairs(t) do ids[id] = true end end
	return ids
end

function Stock.Check()
	local out = { ok = {}, bad = {} }
	local tracked = TrackedIds()
	-- the bags: slot by slot, the game's count, what is kept
	local slots = ReadSlots(BagIds())
	local counted = {}
	for id in pairs(tracked) do
		local n = Count(id, false)
		if n > 0 then counted[id] = n end
	end
	if slots then
		local ids = Union(slots, counted)
		local same = Compare(L["bags (slots / game)"], slots, counted, out, ids)
		if same then out.ok[#out.ok + 1] = L["bags read right (containers %s)"]:format(table.concat(BagIds(), ",")) end
	end
	if not Compare(L["bags kept"], ns.char.bags or {}, counted, out, Union(ns.char.bags or {}, counted)) then
		out.bad[#out.bad + 1] = L["  (the bags are read again a second after a change: check again)"]
	end
	-- the bank, open
	if Stock.bankOpen then
		local live = {}
		for id in pairs(tracked) do
			local n = math.max(0, Count(id, true) - Count(id, false))
			if n > 0 then live[id] = n end
		end
		local bank = ReadSlots(BankIds())
		local good = true
		if bank then good = Compare(L["bank (slots / game)"], bank, live, out, Union(bank, live)) end
		good = Compare(L["bank kept"], ns.char.bank or {}, live, out, Union(ns.char.bank or {}, live)) and good
		if good then out.ok[#out.ok + 1] = L["bank read right (containers %s)"]:format(table.concat(BankIds(), ",")) end
	else
		out.ok[#out.ok + 1] = L["bank: open it to check it too"]
	end
	-- the mailbox, open
	if Stock.mailOpen then
		local live = Stock.ReadMail() or {}
		if Compare(L["mail kept"], ns.char.mail or {}, live, out, Union(ns.char.mail or {}, live)) then
			out.ok[#out.ok + 1] = L["mailbox read right"]
		end
	else
		out.ok[#out.ok + 1] = L["mailbox: open it to check it too"]
	end
	-- the characters: their full names (mail needs them on Forever)
	local noFull = {}
	local needFull = GetRealmName and GetRealmName() == ""
	for key, c in pairs(ns.db.chars) do
		if not c.demo and needFull and not c.fullName then noFull[#noFull + 1] = c.name or key end
	end
	if #noFull > 0 then
		out.bad[#out.bad + 1] = L["full name unknown (log on them once): %s"]:format(table.concat(noFull, ", "))
	else
		out.ok[#out.ok + 1] = L["characters' names known"]
	end
	-- the presets' items the game has not loaded yet (tradable or not)
	local unknown = 0
	for _, p in ipairs(ns.db.presets) do
		for _, e in ipairs(p.items) do
			if ns.Catalog.Tradable(e.id) == nil then unknown = unknown + 1 end
		end
	end
	if unknown > 0 then out.ok[#out.ok + 1] = L["%d preset items not loaded yet (asked for)"]:format(unknown) end
	return out
end

function Stock.ScanBank()
	if not Stock.bankOpen then return end
	local bank = ReadSlots(BankIds())
	if not bank then
		bank = {}
		for id in pairs(TrackedIds()) do
			local n = math.max(0, Count(id, true) - Count(id, false))
			if n > 0 then bank[id] = n end
		end
	end
	ns.char.bank = bank
	ns.char.bankSeen = time and time() or nil
	ns.char.bankCacheRead = ns.char.bankSeen -- this reading looked for the Cache of Mau'ari too
	Stock.Changed()
end

-- The bags, for the other characters to see.
-- Not in combat (a potion drunk, loot): once out of it.
function Stock.ScanBags()
	if ns.InCombat() then Stock.bagsPending = true return end
	Stock.bagsPending = nil
	local bags = ReadSlots(BagIds())
	if not bags then
		bags = {}
		for id in pairs(TrackedIds()) do
			local n = Count(id, false)
			if n > 0 then bags[id] = n end
		end
	end
	ns.char.bags = bags
end

-- The mailbox while open: every attachment of a tracked item.
-- The mailbox's tracked items, read from the game (nil without the API), and
-- when the first mail holding each expires.
function Stock.ReadMail()
	if not (GetInboxNumItems and GetInboxItem) then return nil end
	local tracked, mail, expires = TrackedIds(), {}, {}
	for i = 1, (GetInboxNumItems() or 0) do
		local days = GetInboxHeaderInfo and tonumber((select(7, GetInboxHeaderInfo(i))))
		local ends = days and time and time() + days * 86400
		for a = 1, (ATTACHMENTS_MAX_RECEIVE or 16) do
			local _, itemID, _, count = GetInboxItem(i, a)
			itemID = tonumber(itemID)
			if itemID and tracked[itemID] then
				mail[itemID] = (mail[itemID] or 0) + (tonumber(count) or 1)
				if ends then expires[itemID] = math.min(expires[itemID] or ends, ends) end
			end
		end
	end
	return mail, expires
end

-- The days left to the first mail holding an item, of a character's mailbox as
-- last read: nil when not known, or already over.
function Stock.MailDays(key, id)
	local char, first = ns.db.chars[key], nil
	for _, i in ipairs(ns.Catalog.Equivalents(id)) do
		local ends = char and char.mailExpires and char.mailExpires[i]
		if ends and ((char.mail or {})[i] or 0) > 0 then first = math.min(first or ends, ends) end
	end
	local days = first and (first - time()) / 86400
	return days and days > 0 and days or nil
end

function Stock.ScanMail()
	local mail, expires = Stock.ReadMail()
	if not mail then return end
	ns.char.mail, ns.char.mailExpires = mail, expires
	ns.char.mailSeen = time and time() or nil
	Stock.Changed()
end

-- Mail sent to another character of the account: in its mailbox from now.
local sending
function Stock.OnSendMail(recipient)
	sending = nil
	if not (recipient and GetSendMailItem) then return end
	local key = Stock.KeyByName(recipient)
	if not key then return end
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

-- A mail returned (a bank alt gives it back this way): in its sender's mailbox
-- from now, when that is one of the account's characters. Read at once: the
-- game still has it until its server answers.
function Stock.OnReturnMail(index)
	if not (GetInboxHeaderInfo and GetInboxItem) then return end
	local key = Stock.KeyByName((select(3, GetInboxHeaderInfo(index))))
	if not key or key == ns.CharKey() then return end
	local char, any = ns.db.chars[key], false
	for a = 1, (ATTACHMENTS_MAX_RECEIVE or 16) do
		local _, itemID, _, count = GetInboxItem(index, a)
		itemID = tonumber(itemID)
		if itemID then
			char.mail = char.mail or {}
			char.mail[itemID] = (char.mail[itemID] or 0) + (tonumber(count) or 1)
			any = true
		end
	end
	if any then Stock.Changed() end
end

local listeners = {}
function Stock.Listen(fn) table.insert(listeners, fn) end
function Stock.Changed()
	for _, fn in ipairs(listeners) do ns.SafeCall("Stock listener", fn) end
end

-- Bought at the auction house: in this character's mailbox from then,
-- until the mailbox is opened and read. From the game's message, "You won
-- an auction for Dense Weightstone (x4)" (the count: some clients), the
-- item found by its name among the presets' items, then the consumables.
local function IdByName(name)
	for _, p in ipairs(ns.db.presets) do
		for _, e in ipairs(p.items) do
			if ns.Catalog.GameName(e.id) == name then return e.id end
		end
	end
	for id in pairs(ns.Catalog.byId) do
		if ns.Catalog.GameName(id) == name then return id end
	end
end

-- The message comes as a system message on some clients; on others (this
-- one) it is only written into the chat windows: read there too, once
-- (several windows, timestamps and colours aside).
local wonPattern, recent = nil, {}
-- Read only around the auction house (open, or closed less than 10 s
-- ago): the chat is not read the rest of the time.
local AFTER_CLOSE = 10
function Stock.AtAuction()
	return Stock.auctionOpen or (Stock.auctionClosedAt ~= nil and GetTime() - Stock.auctionClosedAt < AFTER_CLOSE)
end

function Stock.OnWonText(text)
	if not Stock.AtAuction() then return end
	if not (ERR_AUCTION_WON_S and type(text) == "string") then return end
	wonPattern = wonPattern or (ERR_AUCTION_WON_S:gsub("[%^%$%(%)%.%[%]%*%+%-%?]", "%%%0"):gsub("%%s", "(.+)") .. "$")
	text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	local name = text:match(wonPattern)
	if not name then return end
	local count = 1
	local base, n = name:match("^(.-) %(x(%d+)%)$")
	if base then name, count = base, tonumber(n) end
	-- the same purchase seen again (another window, the event then the line)
	local key, now = name .. "#" .. count, GetTime()
	if recent[key] and now - recent[key] < 1 then return end
	recent[key] = now
	local id = IdByName(name)
	if not id then return end
	ns.char.mail = ns.char.mail or {}
	ns.char.mail[id] = (ns.char.mail[id] or 0) + count
	Stock.Changed()
end

function Stock.OnSystemMessage(_, message) Stock.OnWonText(message) end

local function HookChatFrames()
	for i = 1, (NUM_CHAT_WINDOWS or 10) do
		local cf = _G["ChatFrame" .. i]
		if cf and cf.AddMessage and not cf.shcHooked then
			cf.shcHooked = true
			hooksecurefunc(cf, "AddMessage", function(_, text) pcall(Stock.OnWonText, text) end)
		end
	end
end

-- A character's full name: on some clients (Forever) a first name and a
-- surname ("Chat Bite"), the name mail needs; the game gives only the first
-- name at first, the full one once in the world. Kept per character.
function Stock.LearnFullName()
	-- Forever gives the surname as UnitName's second value (elsewhere the
	-- realm, none for the player), joined as the game does
	local first, surname = (UnitNameUnmodified or UnitName)("player")
	if issecretvalue and (issecretvalue(first) or issecretvalue(surname)) then return end
	if type(first) ~= "string" or type(surname) ~= "string" or surname == "" then return end
	if surname == (GetRealmName and GetRealmName()) then return end
	local sep = Constants and Constants.CharacterNameSeparatorConsts
		and Constants.CharacterNameSeparatorConsts.CHARACTERNAME_SURNAME_SEPARATOR or " "
	local tail = sep .. surname
	ns.char.fullName = first:sub(-#tail) == tail and first or (first .. tail)
end

function Stock.FullName(key)
	local c = ns.db.chars[key]
	return c and (c.fullName or c.name)
end

-- The character of the account a name designates ("Chat Bite", "chat bite",
-- "Chat-Realm", "Chat"), or nil.
function Stock.KeyByName(text)
	if type(text) ~= "string" or text == "" then return nil end
	local wanted = text:lower()
	local first, realm = text:match("^([^%-]+)%-(.+)$")
	local here = (GetRealmName and GetRealmName()) or ""
	for key, c in pairs(ns.db.chars or {}) do
		-- its name: stored, else the key's ("Name-Realm", older versions)
		local name, keyRealm = key:match("^(.-)%-(.*)$")
		name = c.name or name
		local sameRealm = (c.realm or keyRealm or "") == here
		if c.fullName and c.fullName:lower() == wanted then return key end
		if name and sameRealm and name:lower() == wanted then return key end
		if first and name and name:lower() == first:lower() and (c.realm or keyRealm or "") == realm then return key end
	end
end

-- The mailbox or the bank closed. The modern client does not always send
-- MAIL_CLOSED: its interaction manager tells it too.
local function MailClosed()
	if not Stock.mailOpen then return end
	Stock.mailOpen = false
	Stock.Changed()
end
local function BankClosed()
	Stock.bankOpen = false
	Stock.Changed()
end
local function OnInteractionEnd(_, kind)
	local kinds = Enum and Enum.PlayerInteractionType
	if not kinds or kind == nil then return end
	if kind == kinds.MailInfo then MailClosed()
	elseif Stock.bankOpen and (kind == kinds.Banker or kind == kinds.CharacterBanker) then BankClosed() end
end
-- Its window hidden: closed, unless an addon hid it, still at the mailbox.
local function OnMailHidden()
	C_Timer.After(0, function()
		local kinds = Enum and Enum.PlayerInteractionType
		local ask = C_PlayerInteractionManager and C_PlayerInteractionManager.IsInteractingWithNpcOfType
		if ask and kinds and kinds.MailInfo and not ask(kinds.MailInfo) then MailClosed() end
	end)
end

function Stock.OnLogin()
	Stock.LearnFullName()
	ns.On("PLAYER_ENTERING_WORLD", Stock.LearnFullName)
	C_Timer.After(3, Stock.LearnFullName)
	local scan = ns.Debounce(0.5, Stock.ScanBank, "bank read")
	ns.On("BANKFRAME_OPENED", function()
		Stock.bankOpen = true
		Stock.ScanBank()
	end)
	ns.On("BANKFRAME_CLOSED", BankClosed)
	ns.On("PLAYERBANKSLOTS_CHANGED", scan)
	local scanBags = ns.Debounce(1, Stock.ScanBags, "bags read")
	-- the counts change in bursts (looting, a stack split): one redraw
	local changed = ns.Debounce(0.2, Stock.Changed, "bag counts")
	ns.On("BAG_UPDATE_DELAYED", function()
		if Stock.bankOpen then scan() end
		scanBags()
		-- in a fight (a potion, loot, each arrow shot) no count shows: told at
		-- its end. Preparing, they do.
		if ns.InCombat() and not ns.Presets.Preparing() then Stock.countsPending = true
		else changed() end
	end)
	ns.On("PLAYER_REGEN_ENABLED", function()
		if Stock.bagsPending then scanBags() end
		if Stock.countsPending then
			Stock.countsPending = nil
			changed()
		end
	end)
	ns.Presets.Listen(Stock.ForgetTracked)
	C_Timer.After(3, Stock.ScanBags)
	local scanMail = ns.Debounce(0.3, Stock.ScanMail, "mailbox read")
	-- open by the game's events, not by its window: an addon may hide it
	ns.On("MAIL_SHOW", function() Stock.mailOpen = true; scanMail() end)
	ns.On("MAIL_CLOSED", MailClosed)
	ns.On("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", OnInteractionEnd)
	if MailFrame and MailFrame.HookScript then MailFrame:HookScript("OnHide", OnMailHidden) end
	ns.On("MAIL_INBOX_UPDATE", scanMail)
	ns.On("MAIL_SEND_SUCCESS", Stock.OnMailSent)
	ns.On("MAIL_FAILED", function() sending = nil end)
	for _, event in ipairs({ "GUILD_ROSTER_UPDATE", "PLAYER_GUILD_UPDATE" }) do ns.On(event, function() guild = nil end) end
	if hooksecurefunc and SendMail then hooksecurefunc("SendMail", Stock.OnSendMail) end
	if hooksecurefunc and ReturnInboxItem then hooksecurefunc("ReturnInboxItem", Stock.OnReturnMail) end
	ns.On("CHAT_MSG_SYSTEM", Stock.OnSystemMessage)
	ns.On("AUCTION_HOUSE_SHOW", function() Stock.auctionOpen = true end)
	ns.On("AUCTION_HOUSE_CLOSED", function() Stock.auctionOpen, Stock.auctionClosedAt = false, GetTime() end)
	if hooksecurefunc then HookChatFrames() end
end
ns.RegisterModule(Stock)
