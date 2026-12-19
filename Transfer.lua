-- ShConsums - Transfer
-- What moves between the bags, the bank and the mail, always from a click of
-- the player and never in combat.
-- MailPrep: preparing for another character, at the mailbox: one click fills a
-- mail to it (name, subject, and what this character's bags hold of what it
-- needs, split to the counts). Sending stays the player's own click.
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

-- What to send from the bags: { id, n } per item, and how many wait in
-- this character's own mailbox (bought at the auction house: to take first).
function MailPrep.Plan()
	local p, key = ns.Presets.Preparing(), ns.Presets.PreparingFor()
	if not (p and key) then return nil end
	local out, inMail = {}, 0
	for _, r in ipairs(ns.Presets.Shopping(p, key)) do
		-- what is already attached is not taken again
		local fromBags = math.min(math.max(0, (r.fromHereBags or 0) - ns.Stock.Attached(r.id)), ns.Stock.Bags(r.id))
		if fromBags > 0 then out[#out + 1] = { id = r.id, n = fromBags } end
		inMail = inMail + (r.fromHereMail or 0)
	end
	return out, inMail, p, key
end

-- Preparing for oneself: what the bags hold past the count to keep, { { id, n } },
-- all of it or one item's. Preparing for another character, the counts are its
-- own: nothing here is too many.
function Transfer.ExtraItems(id)
	local p, out = ns.Presets.Preparing(), {}
	if not p or ns.Presets.PreparingFor() then return out end
	for _, r in ipairs(ns.Presets.Shopping(p)) do
		local n = (r.want or 0) > 0 and r.bags - r.want or 0
		if n > 0 and not r.source and (id == nil or r.id == id) and select(2, ns.Catalog.Tradable(r.id)) ~= "conjured" then
			out[#out + 1] = { id = r.id, n = n }
		end
	end
	return out
end

-- What leaves the bags: putting away, all that they hold of the list;
-- preparing, what is past the count.
function Transfer.Leaving(id)
	local p = ns.Presets.PuttingAway()
	if p then return ns.Presets.InBags(p) end
	return Transfer.ExtraItems(id)
end

-- All of that which can be mailed, and to whom: the bank alt, or nil when the
-- player writes the name. nil out of a mode, or preparing for another character.
function MailPrep.PlanAway(id)
	local p = ns.Presets.Mode()
	if not p or ns.Presets.PreparingFor() then return nil end
	return Transfer.Mailable(Transfer.Leaving(id)), 0, p, Stock.BankAlt()
end
function Transfer.Mailable(items)
	local out = {}
	for _, item in ipairs(items) do
		if ns.Catalog.Tradable(item.id) ~= false then out[#out + 1] = item end
	end
	return out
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
-- already attached (locked) nor one bound to the character.
local function Steps(plan)
	local steps, max, more = {}, ATTACHMENTS_MAX_SEND or 12, false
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
			steps[#steps + 1] = { id = stack.id, bag = stack.bag, slot = stack.slot, n = n, whole = n == stack.n }
		end)
	end
	return steps, more
end

local function Pickup(bag, slot) local C = Container(); (C.PickupContainerItem or PickupContainerItem)(bag, slot) end
local function Split(bag, slot, n) local C = Container(); (C.SplitContainerItem or SplitContainerItem)(bag, slot, n) end

-- Whether a plan takes more than one mail, its stacks regrouped first.
function MailPrep.More(plan)
	local stacks = 0
	for _, item in ipairs(plan) do
		local stack = ns.Presets.StackSize(item.id)
		if not stack then return (select(2, Steps(plan))) end
		stacks = stacks + math.ceil(item.n / stack)
	end
	return stacks > (ATTACHMENTS_MAX_SEND or 12)
end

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

-- The Cache of Mau'ari from the open bank to the bags (the tracker's line,
-- while preparing). Out of combat, from the player's click.
function Stock.TakeCache()
	if not Stock.bankOpen or ns.InCombat() or Stock.CacheWhere() ~= "bank" then return end
	for _, bag in ipairs(Stock.BankIds()) do
		for slot = 1, NumSlots(bag) do
			local id, _, locked = SlotInfo(bag, slot)
			if id == ns.Catalog.MAUARI_CACHE then
				if locked then return end -- on its way already
				local toBag, toSlot = EmptySlot()
				if not toBag then return ns.Print(L["no free bag slot for %s."], ns.Catalog.Name(id)) end
				ClearCursor()
				Pickup(bag, slot)
				Pickup(toBag, toSlot)
				if GetCursorInfo() then ClearCursor() end
				return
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

local function Finish(text, ...)
	running = nil
	if text then ns.Print(text, ...) end
	Stock.Changed()
end

-- Starts a transfer: Wait(test, after, id, limit, text) goes on with after()
-- once test() is true, or ends it saying text about the item.
local function Start(open)
	local me = {}
	running = me
	local function Wait(test, after, id, limit, text, waited)
		waited = waited or 0
		if running ~= me then return end
		if ns.InCombat() or not open() then return Finish() end
		if test() then return after() end
		if waited >= limit then return Finish(text, ns.Catalog.Name(id)) end
		C_Timer.After(LAND_POLL, function()
			ns.SafeCall("transfer", Wait, test, after, id, limit, text, waited + LAND_POLL)
		end)
	end
	return Wait
end

local STUCK = L["%s did not move: try again."]
-- after(): once all have landed, not when stopped.
local function Run(moves, open, after)
	if not Ready() then return end
	if #moves == 0 then return after and after() end
	local Wait, i = Start(open), 0
	local function Next()
		i = i + 1
		local m = moves[i]
		if not m then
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
local function Restack(items, open, after) Run(RestackMoves(items), open, after) end

-- What the preparation takes from this character's bank: { { id, n } }, all of
-- it or one item's.
function Transfer.BankItems(id)
	local p, forKey = ns.Presets.Preparing(), ns.Presets.PreparingFor()
	local out = {}
	for _, r in ipairs(p and Stock.bankOpen and ns.Presets.Shopping(p, forKey) or {}) do
		local n = Transfer.HereBank(r, forKey)
		if n > 0 and (id == nil or r.id == id) then out[#out + 1] = { id = r.id, n = n } end
	end
	-- the Cache of Mau'ari too: the preset's Jujus need it, and it is there
	local cache = ns.Catalog.MAUARI_CACHE
	if p and Stock.bankOpen and (id == nil or id == cache) and ns.TrackerUI.CacheMissing(p) and Stock.CacheWhere() == "bank" then
		out[#out + 1] = { id = cache, n = 1 }
	end
	return out
end

function Transfer.PlanBank(id)
	local items = Transfer.BankItems(id)
	local moves, missing = Moves(items, Stock.BankIds(), Bags(), true)
	return moves, missing, items
end

local function BankOpen() return Stock.bankOpen end

-- From the player's click: the exact count, or nothing when it does not fit.
-- Regrouped before, for the room, and after.
function Transfer.TakeFromBank(id)
	if not Ready() then return end
	local _, missing, items = Transfer.PlanBank(id)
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
local function Attachments(id)
	local ids, out = ItemIds(id), {}
	for i = 1, (GetInboxNumItems and GetInboxNumItems() or 0) do
		local cod = GetInboxHeaderInfo and tonumber((select(6, GetInboxHeaderInfo(i)))) or 0
		for a = 1, (cod == 0 and (ATTACHMENTS_MAX_RECEIVE or 16) or 0) do
			local _, itemID, _, count = GetInboxItem(i, a)
			itemID = tonumber(itemID)
			if itemID and ids[itemID] then out[#out + 1] = { i = i, a = a, id = itemID, n = tonumber(count) or 1 } end
		end
	end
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

-- What the preparation takes from this character's mailbox: { { id, n } }, all
-- of it or one item's.
function Transfer.MailItems(id)
	local p, forKey = ns.Presets.Preparing(), ns.Presets.PreparingFor()
	local out = {}
	for _, r in ipairs(p and Stock.mailOpen and ns.Presets.Shopping(p, forKey) or {}) do
		local n = Transfer.HereMail(r, forKey)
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
function Transfer.PlanMail(id)
	local needs = Transfer.MailItems(id)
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

local ARRIVE_WAIT = 5
local function MailOpen() return Stock.mailOpen end

-- From the player's click. The mailbox is read again for each attachment: a
-- mail emptied goes and the others move up, another addon may take some. The
-- goal is a count in the bags, wherever they came from.
function Transfer.TakeFromMail(id)
	if not Ready() then return end
	local list, missing = Transfer.PlanMail(id)
	if missing > 0 then return ns.Print(L["Not enough bag room: %d more free slot(s) needed."], missing) end
	if #list == 0 then return end
	local goals = Transfer.MailItems(id)
	for _, g in ipairs(goals) do g.goal = Stock.Bags(g.id) + g.n end
	local Wait, Begin
	local function Next()
		for _, g in ipairs(goals) do
			local had = Stock.Bags(g.id)
			local att = g.goal > had and Pick(Attachments(g.id), g.goal - had)[1]
			if att then
				if #Room(Bags()).free == 0 then
					-- the stacks just taken, regrouped, may free one
					if #RestackMoves(goals) == 0 then return Finish(L["Not enough bag room: %d more free slot(s) needed."], 1) end
					running = nil
					return Restack(goals, MailOpen, Begin)
				end
				TakeInboxItem(att.i, att.a)
				return Wait(function() return Stock.Bags(g.id) > had end, Next, g.id, ARRIVE_WAIT, L["%s did not arrive from the mail: try again."])
			end
		end
		Finish()
		Restack(goals, MailOpen)
	end
	function Begin()
		Wait = Start(MailOpen)
		Next()
	end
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

-- From the player's click: the mail to the character prepared for or, putting
-- away, to the bank alt, or to nobody yet: the player writes the name. again: the
-- next one, once the last is sent (to: the same name), only what one mail could
-- not hold; it says nothing. id: a single item's surplus.
local batch -- { key, p, id }: the mail filled, when some is left for another
function MailPrep.Fill(again, id, to)
	batch = nil
	if ns.InCombat() or not Stock.mailOpen then return end
	local plan, inMail, p, key = MailPrep.Plan()
	local owed = plan ~= nil -- for another character: to it and no one else
	if not plan then plan, inMail, p, key = MailPrep.PlanAway(id) end
	if not plan or (again and (#plan == 0 or Attached())) then return end
	local name = key and (ns.db.chars[key].name or key)
	local recipient = to or key and Stock.FullName(key)
	if Attached() then return ns.Print(L["the mail already holds items: send it or take them out first."]) end
	if #plan == 0 then
		if inMail > 0 then return ns.Print(L["%d still in this character's mailbox: take them, then fill the mail."], inMail) end
		return name and ns.Print(L["nothing in the bags to send to %s."], name)
	end
	-- the full name: a first name alone is refused ("please use a full
	-- character name"); unknown until that character logs on once
	if key and not to and not ns.db.chars[key].fullName and GetRealmName and GetRealmName() == "" then
		ns.Print(L["%s's full name is not known yet: log on %s once with the addon."], name, name)
		if owed then return end
		recipient = nil -- the items all the same, the name by hand
	end
	-- the stacks regrouped, then attached
	Restack(plan, MailOpen, function()
		if MailFrameTab2 and MailFrameTab2.Click then MailFrameTab2:Click() end
		ns.TransferUI.WriteMail(recipient, ns.DISPLAY_NAME .. ": " .. p.name)
		local steps, more = Steps(plan)
		if more then batch = { key = owed and key, p = p, id = id } end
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
-- elsewhere, the mode changed or the mailbox closed: no more.
local AFTER_SEND, sentTo = 0.5, nil
local function OnSent()
	local last, to = batch, sentTo
	batch, sentTo = nil, nil
	if not last or not to or (last.key and Stock.KeyByName(to) ~= last.key) then return end
	C_Timer.After(AFTER_SEND, function()
		if ns.Presets.Mode() ~= last.p then return end
		ns.SafeCall("next mail", MailPrep.Fill, true, last.id, to)
	end)
end

-- The tracker's footer button (TrackerUI): what it fills.
function MailPrep.Tooltip(owner)
	local plan, inMail, p = MailPrep.Plan()
	ns.Widgets.TooltipAbove(owner)
	GameTooltip:SetText(L["Fill mail"])
	GameTooltip:AddLine(L["To the character you prepare %s for: its name, a subject, and what your bags hold of what it needs. You check, then click Send."]:format(p and p.name or ""), 1, 1, 1, true)
	for _, item in ipairs(plan or {}) do
		GameTooltip:AddLine(item.n .. " " .. ns.Widgets.IconName(item.id), 0.8, 0.8, 0.8)
	end
	if (inMail or 0) > 0 then
		GameTooltip:AddLine(L["%d in your mailbox: take them first."]:format(inMail), 1, 0.6, 0.2, true)
	end
	GameTooltip:Show()
end

-------------------------------------------------------------------------------
-- Putting away: to the bank, and its end.
-------------------------------------------------------------------------------
-- The soulbound items first, else in their order: the bank is their only place,
-- the others can go by mail when it is too full for all. only: them alone.
local function BoundFirst(items, only)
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
	for _, item in ipairs(only and {} or rest) do first[#first + 1] = item end
	return first
end

-- What a click on Store or Store extra moves to the bank (Transfer.Leaving).
-- Returns the moves that fit, how many free slots lack for the rest, the items.
-- bound: the soulbound ones alone (Store soulbound).
function Transfer.PlanStore(id, bound)
	local items = Stock.bankOpen and BoundFirst(Transfer.Leaving(id), bound) or {}
	local all, missing = Moves(items, Stock.BagIds(), Stock.BankIds())
	local moves = {}
	for _, m in ipairs(all) do if not m.to.lost then moves[#moves + 1] = m end end
	return moves, missing, items
end

-- From the player's click. Not all of it fits: asks first.
function Transfer.Store(id, bound)
	if not Ready() then return end
	local moves, missing, items = Transfer.PlanStore(id, bound)
	-- as things are then: the bank may be closed. Regrouped, then stored.
	local function Go()
		if not (Stock.bankOpen and Ready()) then return end
		Restack(items, BankOpen, function() Run((Transfer.PlanStore(id, bound)), BankOpen) end)
	end
	if missing == 0 then return Go() end
	if #moves == 0 then return ns.Print(L["The bank is full: %d more free slot(s) needed."], missing) end
	ns.Widgets.Confirm(L["Not everything fits in the bank: %d more free slot(s) needed. Store what fits?"]:format(missing), Go,
		L["Continue"], CANCEL or L["Cancel"])
end

-- It ends by itself once the bags hold nothing of the list. Not at login, before
-- the bags are known, nor during a move or a fight.
local function EndAway()
	if not Transfer.ready or Transfer.Busy() or ns.InCombat() then return end
	local p = ns.Presets.PuttingAway()
	if p and #ns.Presets.InBags(p) == 0 then ns.Presets.SetPuttingAway(nil) end
end

function Transfer.OnLogin()
	C_Timer.After(3, function()
		Transfer.ready = true
		EndAway()
	end)
	Stock.Listen(EndAway)
	ns.Presets.Listen(EndAway)
	if hooksecurefunc and SendMail then
		hooksecurefunc("SendMail", function(recipient) sentTo = recipient end)
	end
	ns.On("MAIL_SEND_SUCCESS", OnSent)
	ns.On("MAIL_SHOW", function() batch, sentTo = nil, nil end) -- none from the last time
end
ns.RegisterModule(Transfer)
