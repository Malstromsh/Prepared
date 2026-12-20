-- ShConsums - Transfer
-- What moves between the bags, the bank and the mail, always from a click of
-- the player and never in combat.
-- MailPrep: preparing for another character, at the mailbox: one click fills a
-- mail to it (name, subject, and what this character's bags hold of what it
-- needs, split to the counts). SendAll: the mails of a summary the player has just
-- confirmed (SendUI), one after the other; nothing else is ever sent.
local _, ns = ...
local L = ns.L -- the client's language (Locales.lua)

local Stock = ns.Stock
local Transfer = { name = "Transfer" }
ns.Transfer = Transfer
local MailPrep = {}
ns.MailPrep = MailPrep

local STEP = 0.25 -- between two attachments: the bag slot unlocks

local function Container() return C_Container or {} end

local function SlotInfo(bag, slot)
	local C = Container()
	if C.GetContainerItemInfo then
		local info = C.GetContainerItemInfo(bag, slot)
		if info then return info.itemID, info.stackCount or 1, info.isLocked, info.isBound end
		return nil
	end
	if GetContainerItemInfo then
		local _, count, locked, _, _, _, _, _, _, itemID = GetContainerItemInfo(bag, slot)
		return itemID, count or 1, locked
	end
end

local function NumSlots(bag)
	local C = Container()
	if C.GetContainerNumSlots then return C.GetContainerNumSlots(bag) or 0 end
	return GetContainerNumSlots and GetContainerNumSlots(bag) or 0
end

local function FreeAttachment()
	for i = 1, (ATTACHMENTS_MAX_SEND or 12) do
		if not GetSendMailItem(i) then return i end
	end
end

local function Attached()
	for i = 1, (ATTACHMENTS_MAX_SEND or 12) do
		if GetSendMailItem(i) then return true end
	end
	return false
end

-- What everything below is asked for: choice = { p, forKey }, a preset and, when
-- it is prepared for another of the account's characters, that one's key.

-- What the bags hold past the count to keep, { { id, n } }, all of it or one
-- item's. For another character, the counts are its own: nothing here is too many.
function Transfer.ExtraItems(choice, id)
	local out = {}
	if choice.forKey then return out end
	for _, r in ipairs(ns.Presets.Shopping(choice.p)) do
		local n = (r.want or 0) > 0 and r.bags - r.want or 0
		if n > 0 and not r.source and (id == nil or r.id == id) and select(2, ns.Catalog.Tradable(r.id)) ~= "conjured" then
			out[#out + 1] = { id = r.id, n = n }
		end
	end
	return out
end

-- What leaves the bags: all that they hold of the preset's list, or what is past
-- the counts.
function Transfer.Leaving(choice, all, id)
	if not all then return Transfer.ExtraItems(choice, id) end
	local out = {}
	for _, item in ipairs(choice.forKey and {} or ns.Presets.InBags(choice.p)) do
		if id == nil or item.id == id then out[#out + 1] = item end
	end
	return out
end

-- Those that can be mailed.
function Transfer.Mailable(items)
	local out = {}
	for _, item in ipairs(items) do
		if ns.Catalog.Tradable(item.id) ~= false then out[#out + 1] = item end
	end
	return out
end

-- What goes in a mail, { { id, n } }, and to whom (a character's key, or nil: the
-- player writes the name). For another character: what the bags hold of what it
-- needs, and how many wait in this one's own mailbox (bought at the auction
-- house: to take first). Else what leaves the bags, to the bank alt if any.
function MailPrep.Plan(choice, all, id)
	if not choice.forKey then
		return Transfer.Mailable(Transfer.Leaving(choice, all, id)), Stock.BankAlt(), 0
	end
	local out, inMail = {}, 0
	for _, r in ipairs(ns.Presets.Shopping(choice.p, choice.forKey)) do
		-- what is already attached is not taken again
		local fromBags = math.min(math.max(0, (r.fromHereBags or 0) - ns.Stock.Attached(r.id)), ns.Stock.Bags(r.id))
		if fromBags > 0 then out[#out + 1] = { id = r.id, n = fromBags } end
		inMail = inMail + (r.fromHereMail or 0)
	end
	return out, choice.forKey, inMail
end

-- The stacks to take a count from: whole ones, the largest first, then a part
-- of the smallest left. take(stack, n) for each.
local function Draw(stacks, want, take)
	table.sort(stacks, function(a, b)
		if a.n ~= b.n then return a.n > b.n end
		return a.bag < b.bag or (a.bag == b.bag and a.slot < b.slot)
	end)
	while want > 0 and #stacks > 0 do
		local at = #stacks
		for i, s in ipairs(stacks) do if s.n <= want then at = i break end end
		local s = table.remove(stacks, at)
		local n = math.min(want, s.n)
		want = want - n
		take(s, n)
	end
end

-- The bag slots to take each item from: whole stacks, the last one split. What
-- one mail holds, and whether some is left for the next one. Neither a stack
-- already attached (locked) nor one bound to the character. max: instead of one mail.
local function Steps(plan, max)
	local steps, more = {}, false
	max = max or ATTACHMENTS_MAX_SEND or 12
	for _, item in ipairs(plan) do
		local stacks, ids = {}, {}
		for _, i in ipairs(ns.Catalog.Equivalents(item.id)) do ids[i] = true end
		for bag = 0, (NUM_BAG_SLOTS or 4) do
			for slot = 1, NumSlots(bag) do
				local id, count, locked, bound = SlotInfo(bag, slot)
				if id and ids[id] and not locked and not bound then
					stacks[#stacks + 1] = { id = id, bag = bag, slot = slot, n = count }
				end
			end
		end
		Draw(stacks, item.n, function(stack, n)
			if #steps >= max then more = true return end
			steps[#steps + 1] = { item = item, id = stack.id, bag = stack.bag, slot = stack.slot, n = n, whole = n == stack.n }
		end)
	end
	return steps, more
end

local function Pickup(bag, slot) local C = Container(); (C.PickupContainerItem or PickupContainerItem)(bag, slot) end
local function Split(bag, slot, n) local C = Container(); (C.SplitContainerItem or SplitContainerItem)(bag, slot, n) end

-- How many mails a plan takes and how many stacks, regrouped first.
function MailPrep.Mails(plan)
	local stacks = 0
	for _, item in ipairs(plan) do
		stacks = stacks + math.ceil(item.n / (ns.Presets.StackSize(item.id) or 1))
	end
	return math.ceil(stacks / (ATTACHMENTS_MAX_SEND or 12)), stacks
end
-- How many mails for what the bags hold now, stack by stack.
local function Parts(plan) return math.ceil(#Steps(plan, math.huge) / (ATTACHMENTS_MAX_SEND or 12)) end

-- A mail's subject. Several: " [2/3]" at its end, the same before it, by which Kerzo
-- Postal Suite shows them as one. The game takes 64 characters.
local SUBJECT_MOST = 64
local function Subject(p, part, total)
	local text = ns.DISPLAY_NAME .. ": " .. p.name
	local tail = total > 1 and part <= total and (" [%d/%d]"):format(part, total) or ""
	local most = SUBJECT_MOST - #(" [99/99]") -- the same cut for every part
	if #text > most then
		while most > 0 and (text:byte(most + 1) or 0) >= 128 and text:byte(most + 1) < 192 do most = most - 1 end -- not inside an accent
		text = text:sub(1, most)
	end
	return text .. tail
end
local POSTAGE = 30 -- copper, for each attachment
function MailPrep.Postage(stacks) return stacks * POSTAGE end

-- An empty slot of an ordinary bag (not a quiver, a soul or herb bag).
local function EmptySlot()
	local C = Container()
	for bag = 0, (NUM_BAG_SLOTS or 4) do
		local free, kind = 1, 0
		if C.GetContainerNumFreeSlots then free, kind = C.GetContainerNumFreeSlots(bag) end
		if (free or 0) > 0 and (kind or 0) == 0 then
			for slot = 1, NumSlots(bag) do
				if not SlotInfo(bag, slot) then return bag, slot end
			end
		end
	end
end

-------------------------------------------------------------------------------
-- Moves from slot to slot, between the bags and the bank. Worked out whole
-- before the first one: each stack's place, and how many free slots lack.
-------------------------------------------------------------------------------
local function ItemIds(id)
	local ids = {}
	for _, i in ipairs(ns.Catalog.Equivalents(id)) do ids[i] = true end
	return ids
end

-- Regrouping the incomplete stacks of one item: the largest filled with the
-- smallest (the game does not: 15 and 10 stay so). move(from, to, n) for each;
-- their n follow, 0 for a stack emptied.
local function Regroup(stacks, stack, move)
	local parts = {}
	for _, s in ipairs(stacks) do if s.n < stack then parts[#parts + 1] = s end end
	table.sort(parts, function(a, b)
		if a.n ~= b.n then return a.n > b.n end
		return a.bag < b.bag or (a.bag == b.bag and a.slot < b.slot)
	end)
	local i, j = 1, #parts
	while i < j do
		local to, from = parts[i], parts[j]
		local n = math.min(stack - to.n, from.n)
		to.n, from.n = to.n + n, from.n - n
		move(from, to, n)
		if to.n == stack then i = i + 1 end
		if from.n == 0 then j = j - 1 end
	end
end

-- The room of containers: the stacks to complete by item, the free slots
-- (none in a herb, quiver or soul bag). items: those that will be regrouped
-- first ({ { id } }), counted as if they were.
local function Room(bags, items)
	local C, room = Container(), { stacks = {}, free = {} }
	for _, bag in ipairs(bags) do
		local _, family
		if C.GetContainerNumFreeSlots then _, family = C.GetContainerNumFreeSlots(bag) end
		if (tonumber(family) or 0) == 0 then
			for slot = 1, NumSlots(bag) do
				local id, count = SlotInfo(bag, slot)
				if not id then
					room.free[#room.free + 1] = { bag = bag, slot = slot, n = 0 }
				else
					local list = room.stacks[id] or {}
					room.stacks[id] = list
					list[#list + 1] = { bag = bag, slot = slot, n = count }
				end
			end
		end
	end
	for _, item in ipairs(items or {}) do
		for id in pairs(ItemIds(item.id)) do
			local list, stack = room.stacks[id], ns.Presets.StackSize(id)
			if list and stack then
				Regroup(list, stack, function(from)
					if from.n == 0 then room.free[#room.free + 1] = from end
				end)
				for i = #list, 1, -1 do if list[i].n == 0 then table.remove(list, i) end end
			end
		end
	end
	return room
end

-- Where n of an item go: the stacks it completes first (an equivalent item has
-- its own), then free slots. Past them, places without a slot (lost).
local function Place(room, id, n, put)
	local stack = ns.Presets.StackSize(id) -- nil, not loaded yet: a slot for each part
	local list = room.stacks[id] or {}
	room.stacks[id] = list
	for _, s in ipairs(stack and list or {}) do
		local take = math.min(n, stack - s.n)
		if take > 0 then
			s.n, n = s.n + take, n - take
			put(s, take)
		end
	end
	while n > 0 do
		local s = table.remove(room.free, 1)
		if not s then
			s = { lost = true, n = 0 }
			room.missing = (room.missing or 0) + 1
		end
		local take = math.min(n, stack or n)
		s.n, n = take, n - take
		list[#list + 1] = s
		put(s, take)
	end
end

-- items: { { id, n } }. Returns the moves { id, from, to, n } and how many free
-- slots lack for all of it. regrouped: toBags counted as Restack leaves them.
local function Moves(items, fromBags, toBags, regrouped)
	if #items == 0 then return {}, 0 end
	local room, moves = Room(toBags, regrouped and items), {}
	for _, item in ipairs(items) do
		local ids, stacks = ItemIds(item.id), {}
		for _, bag in ipairs(fromBags) do
			for slot = 1, NumSlots(bag) do
				local id, count = SlotInfo(bag, slot)
				if id and ids[id] then stacks[#stacks + 1] = { id = id, bag = bag, slot = slot, n = count } end
			end
		end
		Draw(stacks, item.n, function(from, n)
			Place(room, from.id, n, function(to, part)
				moves[#moves + 1] = { id = from.id, from = from, to = to, n = part }
			end)
		end)
	end
	return moves, room.missing or 0
end

-- One move at a time, each checked just before and waited for: the game locks
-- the slots until its server answers. open(): false stops it (the window
-- closed), as a fight does.
local LAND_WAIT, LAND_POLL = 3, 0.1
local running
function Transfer.Busy() return running ~= nil end

-- An item already on the cursor is the player's: nothing starts over it.
local function Ready() return not running and not ns.InCombat() and not GetCursorInfo() end

-- running.ended(): whatever the reason.
local function Finish(text, ...)
	local ended = running and running.ended
	running = nil
	if text then ns.Print(text, ...) end
	if ended then ended() end
	Stock.Changed()
end

-- Starts a transfer: Wait(test, after, id, limit, text) goes on with after()
-- once test(seconds waited) is true, or ends it saying text about the item.
-- Tested every LAND_POLL, and as soon as the bags or the mailbox change (Wake).
local function Start(open, ended)
	local me = { ended = ended }
	running = me
	return function(test, after, id, limit, text)
		local from = GetTime()
		local function Check()
			if running ~= me or me.check ~= Check then return end
			if ns.InCombat() or not open() then return Finish() end
			local waited = GetTime() - from
			if test(waited) then
				me.check = nil
				return after()
			end
			if waited >= limit then return Finish(text, ns.Catalog.Name(id)) end
		end
		local function Poll()
			Check()
			if running == me and me.check == Check then
				C_Timer.After(LAND_POLL, function() ns.SafeCall("transfer", Poll) end)
			end
		end
		me.check = Check
		Poll()
	end
end

-- The next frame, once for a burst of events: the game has then updated it all.
local waking = false
local function Wake()
	if waking or not (running and running.check) then return end
	waking = true
	C_Timer.After(0, function()
		waking = false
		if running and running.check then ns.SafeCall("transfer", running.check) end
	end)
end

local STUCK = L["%s did not move: try again."]
-- after(): once all have landed, not when stopped: stopped() then.
local function Run(moves, open, after, stopped)
	if not Ready() then return stopped and stopped() end
	if #moves == 0 then return after and after() end
	local Wait, i = Start(open, stopped), 0
	local function Next()
		i = i + 1
		local m = moves[i]
		if not m then
			running.ended = nil
			Finish()
			return after and after()
		end
		Wait(function()
			local _, _, fromLocked = SlotInfo(m.from.bag, m.from.slot)
			local _, _, toLocked = SlotInfo(m.to.bag, m.to.slot)
			return not fromLocked and not toLocked
		end, function()
			local id, count = SlotInfo(m.from.bag, m.from.slot)
			local there, n = SlotInfo(m.to.bag, m.to.slot)
			local stack = ns.Presets.StackSize(m.id)
			local before = there and n or 0
			-- moved by the player or another addon since: not guessed again
			if id ~= m.id or count < m.n or (there and (there ~= m.id or not stack or n + m.n > stack)) or GetCursorInfo() then
				return Finish(STUCK, ns.Catalog.Name(m.id))
			end
			if count == m.n then Pickup(m.from.bag, m.from.slot) else Split(m.from.bag, m.from.slot, m.n) end
			Pickup(m.to.bag, m.to.slot)
			if GetCursorInfo() then ClearCursor() end
			Wait(function()
				local now, total, locked = SlotInfo(m.to.bag, m.to.slot)
				return now == m.id and total >= before + m.n and not locked
			end, Next, m.id, LAND_WAIT, STUCK)
		end, m.id, LAND_WAIT, STUCK)
	end
	Next()
end

-- The ordinary bags: where what is taken goes.
local function Bags()
	local out = {}
	for bag = 0, (NUM_BAG_SLOTS or 4) do out[#out + 1] = bag end
	return out
end

-- The moves that regroup the stacks of items ({ { id } }) in the bags. Not a
-- stack locked: attached to a mail, on its way.
local function RestackMoves(items)
	local moves, stacks, order = {}, {}, {}
	for _, item in ipairs(items) do
		for id in pairs(ItemIds(item.id)) do
			if not stacks[id] then stacks[id], order[#order + 1] = {}, id end
		end
	end
	table.sort(order)
	for _, bag in ipairs(Bags()) do
		for slot = 1, NumSlots(bag) do
			local id, count, locked = SlotInfo(bag, slot)
			if id and stacks[id] and not locked then
				local list = stacks[id]
				list[#list + 1] = { bag = bag, slot = slot, n = count }
			end
		end
	end
	for _, id in ipairs(order) do
		local stack = ns.Presets.StackSize(id)
		if stack then
			Regroup(stacks[id], stack, function(from, to, n) moves[#moves + 1] = { id = id, from = from, to = to, n = n } end)
		end
	end
	return moves
end

-- Regroups them, then after() (at once when there is nothing to).
local function Restack(items, open, after, stopped) Run(RestackMoves(items), open, after, stopped) end

-- What is missing that this character's bank has: { { id, n } }, all of it or
-- one item's.
function Transfer.BankItems(choice, id)
	local out = {}
	if not Stock.bankOpen then return out end
	for _, r in ipairs(ns.Presets.Shopping(choice.p, choice.forKey)) do
		local n = Transfer.HereBank(r, choice.forKey)
		if n > 0 and (id == nil or r.id == id) then out[#out + 1] = { id = r.id, n = n } end
	end
	-- the Cache of Mau'ari too: the preset's Jujus need it, and it is there
	local cache = ns.Catalog.MAUARI_CACHE
	if not choice.forKey and (id == nil or id == cache) and Stock.CacheMissing(choice.p) and Stock.CacheWhere() == "bank" then
		out[#out + 1] = { id = cache, n = 1 }
	end
	return out
end

function Transfer.PlanBank(choice, id)
	local items = Transfer.BankItems(choice, id)
	local moves, missing = Moves(items, Stock.BankIds(), Bags(), true)
	return moves, missing, items
end

local function BankOpen() return Stock.bankOpen end

-- From the player's click: the exact count, or nothing when it does not fit.
-- Regrouped before, for the room, and after.
function Transfer.TakeFromBank(choice, id)
	if not Ready() then return end
	local _, missing, items = Transfer.PlanBank(choice, id)
	if missing > 0 then return ns.Print(L["Not enough bag room: %d more free slot(s) needed."], missing) end
	Restack(items, BankOpen, function()
		Run((Moves(items, Stock.BankIds(), Bags())), BankOpen, function() Restack(items, BankOpen) end)
	end)
end

-------------------------------------------------------------------------------
-- The mailbox: whole attachments only, the game gives no part of one.
-------------------------------------------------------------------------------
-- The attachments of an item { i, a, id, n } (its mail, its place in it).
-- Never those of a mail with cash on delivery: taking them pays it.
-- The mailbox is read once a frame: fifty mails of sixteen places, asked for by
-- each line of the window and each button.
local inbox = { at = nil, list = nil }
local function Inbox()
	local now, count = GetTime(), GetInboxNumItems and GetInboxNumItems() or 0
	if inbox.at == now and inbox.count == count then return inbox.list end
	local list = {}
	for i = 1, count do
		local cod, _, items
		if GetInboxHeaderInfo then cod, _, items = select(6, GetInboxHeaderInfo(i)) end
		-- (a mail without any attachment: no place read)
		for a = 1, ((tonumber(cod) or 0) == 0 and items ~= 0 and (ATTACHMENTS_MAX_RECEIVE or 16) or 0) do
			local _, itemID, _, n = GetInboxItem(i, a)
			itemID = tonumber(itemID)
			if itemID then list[#list + 1] = { i = i, a = a, id = itemID, n = tonumber(n) or 1 } end
		end
	end
	inbox.at, inbox.count, inbox.list = now, count, list
	return list
end
local function Attachments(id)
	local ids, out = ItemIds(id), {}
	for _, att in ipairs(Inbox()) do if ids[att.id] then out[#out + 1] = att end end
	return out
end

-- Those to take for a count: its exact total when some make it, else the
-- smallest that passes it (all of them when none reaches it); as few as
-- possible. Returns them and their total.
local function Pick(list, need)
	local most = 0
	for _, att in ipairs(list) do most = math.max(most, att.n) end
	local top = need + most
	local best = { [0] = { k = 0 } } -- [total] = { k = how many, att, from = the total before }
	for _, att in ipairs(list) do
		for total = top, att.n, -1 do
			local from = best[total - att.n]
			if from and (not best[total] or from.k + 1 < best[total].k) then
				best[total] = { k = from.k + 1, att = att, from = from }
			end
		end
	end
	local found
	for total = need, top do if best[total] then found = total break end end
	if not found then for total = need, 0, -1 do if best[total] then found = total break end end end
	local out, node = {}, best[found]
	while node.att do
		out[#out + 1] = node.att
		node = node.from
	end
	return out, found
end

-- What is missing that this character's mailbox has: { { id, n } }, all of it or
-- one item's.
function Transfer.MailItems(choice, id)
	local out = {}
	if not Stock.mailOpen then return out end
	for _, r in ipairs(ns.Presets.Shopping(choice.p, choice.forKey)) do
		local n = Transfer.HereMail(r, choice.forKey)
		if n > 0 and (id == nil or r.id == id) then out[#out + 1] = { id = r.id, n = n } end
	end
	return out
end

-- A shopping row's part in this character's own bank and mailbox.
function Transfer.HereBank(r, forKey) return (forKey and r.fromHereBank or not forKey and r.fromBank) or 0 end
function Transfer.HereMail(r, forKey) return (forKey and r.fromHereMail or not forKey and r.fromMail) or 0 end

-- What taking n of an item from the open mailbox gives, past it if it must:
-- the total, and how many too many.
function Transfer.MailTotal(id, n)
	local _, total = Pick(Attachments(id), n)
	return total, math.max(0, total - n)
end

-- The attachments to take, how many free bag slots lack, the surplus by item
-- { { id, n } } and all of it.
function Transfer.PlanMail(choice, id)
	local needs = Transfer.MailItems(choice, id)
	local room, list, extras, missing, extra = Room(Bags(), needs), {}, {}, 0, 0
	for _, item in ipairs(needs) do
		local picked, total = Pick(Attachments(item.id), item.n)
		for _, att in ipairs(picked) do
			list[#list + 1] = att
			-- it lands in a free slot, then completes the others (TakeFromMail)
			if #room.free == 0 then
				missing = missing + 1
				room.free[1] = { n = 0 }
			end
			Place(room, att.id, att.n, function() end)
		end
		if total > item.n then
			extras[#extras + 1] = { id = item.id, n = total - item.n }
			extra = extra + total - item.n
		end
	end
	return list, missing, extras, extra
end

local ARRIVE_WAIT, CONFIRM_WAIT = 5, 1
local function MailOpen() return Stock.mailOpen end

-- How many of an item the mailbox still holds.
local function InMail(id)
	local n = 0
	for _, att in ipairs(Attachments(id)) do n = n + att.n end
	return n
end
-- The game refuses a take before the last one is answered.
local function MailPending()
	return C_Mail and C_Mail.IsCommandPending and C_Mail.IsCommandPending() == true
end

-- From the player's click. The mailbox is read again for each attachment: a
-- mail emptied goes and the others move up, another addon may take some. The
-- goal is a count in the bags, wherever they came from. The next one is taken
-- once the mailbox no longer holds the last: the bags show it a little later,
-- it is counted until then (g.taken).
function Transfer.TakeFromMail(choice, id)
	if not Ready() then return end
	local list, missing = Transfer.PlanMail(choice, id)
	if missing > 0 then return ns.Print(L["Not enough bag room: %d more free slot(s) needed."], missing) end
	if #list == 0 then return end
	local goals = Transfer.MailItems(choice, id)
	for _, g in ipairs(goals) do
		g.from, g.taken = Stock.Bags(g.id), 0
		g.goal = g.from + g.n
	end
	local Wait, Begin
	local flying = 0 -- attachments taken, maybe not in the bags yet: a free slot each
	local function Late(g) return Stock.Bags(g.id) < g.from + g.taken end
	local LOST = L["%s did not arrive from the mail: try again."]
	-- after(): once all that was taken is in the bags
	local function Arrived(after)
		for _, g in ipairs(goals) do
			if Late(g) then
				return Wait(function() return not Late(g) end, function() Arrived(after) end, g.id, ARRIVE_WAIT, LOST)
			end
		end
		flying = 0
		after()
	end
	local function Next()
		for _, g in ipairs(goals) do
			local had = math.max(Stock.Bags(g.id), g.from + g.taken)
			local att = g.goal > had and Pick(Attachments(g.id), g.goal - had)[1]
			if att then
				local free = #Room(Bags()).free
				if free <= flying and flying > 0 then return Arrived(Next) end
				if free == 0 then
					-- the stacks just taken, regrouped, may free one
					if #RestackMoves(goals) == 0 then return Finish(L["Not enough bag room: %d more free slot(s) needed."], 1) end
					running = nil
					return Restack(goals, MailOpen, Begin)
				end
				local before = InMail(g.id)
				flying = flying + 1
				TakeInboxItem(att.i, att.a)
				return Wait(function(waited)
					local left = InMail(g.id)
					if left < before and not MailPending() then
						g.taken = g.taken + before - left
						return true
					end
					-- the mailbox not told: the bags alone, as they show it
					return waited >= CONFIRM_WAIT and Stock.Bags(g.id) > had
				end, Next, g.id, ARRIVE_WAIT, LOST)
			end
		end
		Arrived(function()
			Finish()
			Restack(goals, MailOpen)
		end)
	end
	function Begin()
		Wait = Start(MailOpen)
		Next()
	end
	-- a slot for each to land in: regrouped at the end only
	if #Room(Bags()).free >= #list then return Begin() end
	Restack(goals, MailOpen, Begin)
end

-- A whole stack: picked up, attached.
local function AttachSlot(bag, slot)
	local free = FreeAttachment()
	if not free then return false end
	ClearCursor()
	Pickup(bag, slot)
	ClickSendMailItemButton(free)
	if GetCursorInfo() then ClearCursor() end
	return true
end

-- Part of a stack: the mail takes no split stack from the cursor (it takes
-- the whole one), so the part is put in an empty bag slot first, then
-- attached once it is there. done() when over, either way.
local SPLIT_WAIT, SPLIT_POLL = 3, 0.1
local function AttachPart(step, done)
	local bag, slot = EmptySlot()
	if not bag then
		ns.Print(L["no free bag slot to split %s: attach %d by hand."], ns.Catalog.Name(step.id or 0), step.n)
		return done()
	end
	ClearCursor()
	Split(step.bag, step.slot, step.n)
	Pickup(bag, slot)
	if GetCursorInfo() then ClearCursor() end
	local waited = 0
	local function Landed()
		local id, count, locked = SlotInfo(bag, slot)
		if id and count == step.n and not locked then
			AttachSlot(bag, slot)
			return done()
		end
		waited = waited + SPLIT_POLL
		if waited >= SPLIT_WAIT then
			ns.Print(L["the split of %s did not land: attach it by hand."], ns.Catalog.Name(step.id or 0))
			return done()
		end
		C_Timer.After(SPLIT_POLL, Landed)
	end
	C_Timer.After(SPLIT_POLL, Landed)
end

-- Whether a mail can be filled with something; says why not.
function MailPrep.Ready(choice, all, id)
	if ns.InCombat() or not Stock.mailOpen then return false end
	if Attached() then return ns.Print(L["the mail already holds items: send it or take them out first."]) end
	local plan, key, inMail = MailPrep.Plan(choice, all, id)
	if #plan > 0 then return true end
	if inMail > 0 then return ns.Print(L["%d still in this character's mailbox: take them, then fill the mail."], inMail) end
	if key then ns.Print(L["nothing in the bags to send to %s."], ns.db.chars[key].name or key) end
	return false
end

-- From the player's click: MailPrep.Plan's mail. again: the next one, once the
-- last is sent (again: its batch, to: the same name), only what one mail could not hold; it says
-- nothing.
local batch -- { choice, all, id, part, total }: the mail filled, when some is left for another
function MailPrep.Forget() batch = nil end
function MailPrep.Fill(choice, all, id, again, to)
	batch = nil
	if ns.InCombat() or not Stock.mailOpen then return end
	local plan, key = MailPrep.Plan(choice, all, id)
	local owed, p = choice.forKey ~= nil, choice.p -- for another character: to it and no one else
	if again and (#plan == 0 or Attached()) then return end
	local name = key and (ns.db.chars[key].name or key)
	local recipient = to or key and Stock.FullName(key)
	if not MailPrep.Ready(choice, all, id) then return end
	-- the full name: a first name alone is refused ("please use a full
	-- character name"); unknown until that character logs on once
	if key and not to and Stock.NoFullName(key) then
		ns.Print(L["%s's full name is not known yet: log on %s once with the addon."], name, name)
		if owed then return end
		recipient = nil -- the items all the same, the name by hand
	end
	-- the stacks regrouped, then attached
	Restack(plan, MailOpen, function()
		if MailFrameTab2 and MailFrameTab2.Click then MailFrameTab2:Click() end
		local part, total = again and again.part + 1 or 1, again and again.total or Parts(plan)
		ns.TransferUI.WriteMail(recipient, Subject(p, part, total))
		local steps, more = Steps(plan)
		if more then batch = { choice = choice, all = all, id = id, part = part, total = total } end
		local i = 0
		local function Next()
			i = i + 1
			local step = steps[i]
			if not step or not Stock.mailOpen or ns.InCombat() then
				return -- what still waits in the mailbox: the button's tooltip
			end
			if step.whole then
				AttachSlot(step.bag, step.slot)
				C_Timer.After(STEP, Next)
			else
				AttachPart(step, function() C_Timer.After(STEP, Next) end)
			end
		end
		Next()
	end)
end

-- The player sent it: the next one filled a moment later, once the game has
-- emptied the mail, to whom this one went. Filled for another character and sent
-- elsewhere, another preset chosen (MailPrep.Forget) or the mailbox closed: no more.
local AFTER_SEND, sentTo = 0.5, nil
local function OnSent()
	local last, to = batch, sentTo
	sentTo = nil
	local forKey = last and last.choice.forKey
	if not last or not to or (forKey and Stock.KeyByName(to) ~= forKey) then batch = nil return end
	C_Timer.After(AFTER_SEND, function()
		if batch ~= last then return end
		ns.SafeCall("next mail", MailPrep.Fill, last.choice, last.all, last.id, last, to)
	end)
end

-------------------------------------------------------------------------------
-- The mails of a summary, sent one after the other from the player's one click.
-- Only that plan: what is in the mail is compared with it before each one goes.
-------------------------------------------------------------------------------
local ATTACH_WAIT, RESULT_WAIT = 4, 10
local job -- { to, sent, total, part (of the mail under way, 0 to 1), stop (asked), flying (one sent, not answered), result }
function MailPrep.Sending() return job end
function MailPrep.Stop()
	if not job then return end
	job.stop = true -- before the next mail, not in the middle of one being sent
	Stock.Changed()
end

-- The mail being written holds these steps, each at its place, and nothing else:
-- no money, no cash on delivery.
local function Holds(steps)
	for i = 1, (ATTACHMENTS_MAX_SEND or 12) do
		local name, id, _, n = GetSendMailItem(i)
		local step = steps[i]
		if step and not (tonumber(id) == step.id and tonumber(n) == step.n) or not step and (name or id) then return false end
	end
	return not (GetSendMailMoney and (tonumber(GetSendMailMoney()) or 0) > 0)
		and not (GetSendMailCOD and (tonumber(GetSendMailCOD()) or 0) > 0)
end

-- plan { { id, n } } to a name; progress(): after each mail and at the end;
-- progress(true): a stack more in the mail under way (job.part).
function MailPrep.SendAll(choice, plan, to, progress)
	if job or not Stock.mailOpen or Attached() or not Ready() or #plan == 0 or (to or "") == "" then return end
	batch = nil
	local me = { to = to, sent = 0, part = 0, total = (MailPrep.Mails(plan)) }
	local left = {}
	for i, item in ipairs(plan) do left[i] = { id = item.id, n = item.n } end
	job = me
	local function Ended()
		if job ~= me then return end
		job = nil
		-- not sent: back in the bags
		if not me.flying and Attached() and ClearSendMail then ClearSendMail() end
		if #left == 0 then ns.Print(L["%d mail(s) sent to %s."], me.sent, to)
		else
			ns.Print(L["Stopped: %d of %d mail(s) sent to %s."], me.sent, me.total, to)
			if me.flying then ns.Print(L["No answer for one more: check whether it left your bags."]) end
		end
		progress()
	end
	local Wait, NextMail
	local function Send(steps)
		if me.stop then return Finish() end
		if not Holds(steps) then return Finish(L["The mail does not hold what was listed: not sent."]) end
		local price = GetSendMailPrice and tonumber(GetSendMailPrice()) or 0
		if GetMoney and price > (tonumber(GetMoney()) or price) then return Finish(L["Not enough money for the postage."]) end
		me.flying, me.result = true, nil
		SendMail(to, Subject(choice.p, me.sent + 1, me.parts), "")
		Wait(function() return me.result == "failed" or (me.result == "sent" and not Attached()) end, function()
			me.flying = false
			if me.result == "failed" then return Finish(L["The game refused this mail."]) end
			me.sent, me.part = me.sent + 1, 0
			me.total = math.max(me.total, me.sent)
			for _, step in ipairs(steps) do step.item.n = step.item.n - step.n end
			for i = #left, 1, -1 do if left[i].n <= 0 then table.remove(left, i) end end
			if #left == 0 then return Finish() end
			me.total = math.max(me.total, me.sent + 1)
			progress()
			Wait(function(waited) return waited >= AFTER_SEND end, NextMail, left[1].id, RESULT_WAIT)
		end, steps[1].id, RESULT_WAIT)
	end
	function NextMail()
		if me.stop then return Finish() end
		local steps = Steps(left)
		if #steps == 0 then return Finish(L["%s is no longer in the bags."], ns.Catalog.Name(left[1].id)) end
		local i, mine = 0, running
		local function Attach()
			if running ~= mine then return end
			if me.stop or ns.InCombat() or not Stock.mailOpen then return Finish() end
			i = i + 1
			local step = steps[i]
			-- the last part: the game's answer
			me.part = (i - 1) / (#steps + 1)
			progress(true)
			if not step then return Send(steps) end
			local function There()
				if running ~= mine then return end
				Wait(function()
					local _, id, _, n = GetSendMailItem(i)
					return tonumber(id) == step.id and tonumber(n) == step.n
				end, Attach, step.id, ATTACH_WAIT, L["%s could not be attached."])
			end
			if not step.whole then return AttachPart(step, There) end
			AttachSlot(step.bag, step.slot)
			There()
		end
		Attach()
	end
	Restack(plan, MailOpen, function()
		Wait = Start(MailOpen, Ended)
		me.parts = Parts(plan)
		me.total = math.max(1, me.parts)
		if MailFrameTab2 and MailFrameTab2.Click then MailFrameTab2:Click() end
		NextMail()
	end, Ended)
end

-- The game's answer. MAIL_SUCCESS tells other things too (an item taken): the mail
-- emptied is asked for with it.
local function OnAnswer(event)
	if job and job.flying then job.result = event == "MAIL_FAILED" and "failed" or "sent" end
	Wake()
end

-------------------------------------------------------------------------------
-- To the bank: the surplus, or all.
-------------------------------------------------------------------------------
-- The soulbound items first, else in their order: the bank is their only place,
-- the others can go by mail when it is too full for all.
local function BoundFirst(items)
	local first, rest = {}, {}
	for _, item in ipairs(items) do
		local bound, ids = ns.Catalog.Tradable(item.id) == false, ItemIds(item.id)
		for _, bag in ipairs(bound and {} or Stock.BagIds()) do
			for slot = 1, NumSlots(bag) do
				local id, _, _, isBound = SlotInfo(bag, slot)
				if id and ids[id] and isBound then bound = true end
			end
		end
		table.insert(bound and first or rest, item)
	end
	for _, item in ipairs(rest) do first[#first + 1] = item end
	return first
end

-- What a click puts in the bank, in this order: Transfer.Leaving and, when all the
-- Jujus of the bags go with it, the Cache of Mau'ari, of no use without them (taken
-- back with them: Transfer.BankItems). Last: its slot is theirs first.
function Transfer.StoreItems(choice, all, id)
	local items, cache = BoundFirst(Transfer.Leaving(choice, all, id)), ns.Catalog.MAUARI_CACHE
	if not all or id or Stock.CacheWhere() ~= "bags" then return items end
	local going, jujus = {}, false
	for _, item in ipairs(items) do
		going[item.id] = true
		jujus = jujus or ns.Catalog.JUJUS[item.id] == true
	end
	if not jujus or going[cache] then return items end
	for juju in pairs(ns.Catalog.JUJUS) do
		if not going[juju] and Stock.Bags(juju) > 0 then return items end
	end
	items[#items + 1] = { id = cache, n = Stock.Bags(cache) }
	return items
end

-- What a click moves to the bank.
-- Returns the moves that fit, how many free slots lack for the rest, the items.
function Transfer.PlanStore(choice, all, id)
	local items = Stock.bankOpen and Transfer.StoreItems(choice, all, id) or {}
	local every, missing = Moves(items, Stock.BagIds(), Stock.BankIds())
	local moves = {}
	for _, m in ipairs(every) do if not m.to.lost then moves[#moves + 1] = m end end
	return moves, missing, items
end

-- From the player's click. Not all of it fits: asks first.
function Transfer.Store(choice, all, id)
	if not Ready() then return end
	local moves, missing, items = Transfer.PlanStore(choice, all, id)
	-- as things are then: the bank may be closed. Regrouped, then stored.
	local function Go()
		if not (Stock.bankOpen and Ready()) then return end
		Restack(items, BankOpen, function() Run((Transfer.PlanStore(choice, all, id)), BankOpen) end)
	end
	if missing == 0 then return Go() end
	if #moves == 0 then return ns.Print(L["The bank is full: %d more free slot(s) needed."], missing) end
	ns.Widgets.Confirm(L["Not everything fits in the bank: %d more free slot(s) needed. Store what fits?"]:format(missing), Go,
		L["Continue"], CANCEL or L["Cancel"])
end

function Transfer.OnLogin()
	if hooksecurefunc and SendMail then
		hooksecurefunc("SendMail", function(recipient) sentTo = recipient end)
	end
	ns.On("MAIL_SEND_SUCCESS", OnSent)
	for _, event in ipairs({ "MAIL_SUCCESS", "MAIL_SEND_SUCCESS", "MAIL_FAILED" }) do ns.On(event, OnAnswer) end
	ns.On("MAIL_INBOX_UPDATE", function()
		inbox.at = nil -- read again, even in this frame
		Wake()
	end)
	ns.On("BAG_UPDATE_DELAYED", Wake)
	ns.On("MAIL_SHOW", function() batch, sentTo = nil, nil end) -- none from the last time
end
ns.RegisterModule(Transfer)
