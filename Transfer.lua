-- ShConsums - Transfer
-- What moves between the bags, the bank and the mail, always from a click of
-- the player and never in combat.
-- MailPrep: preparing for another character, at the mailbox: one click fills a
-- mail to it (name, subject, and what this character's bags hold of what it
-- needs, split to the counts). Sending stays the player's own click.
local _, ns = ...
local L = ns.L -- the client's language (Locales.lua)

local Stock = ns.Stock
local Transfer = {}
ns.Transfer = Transfer
local MailPrep = {}
ns.MailPrep = MailPrep

local STEP = 0.25 -- between two attachments: the bag slot unlocks

local function Container() return C_Container or {} end

local function SlotInfo(bag, slot)
	local C = Container()
	if C.GetContainerItemInfo then
		local info = C.GetContainerItemInfo(bag, slot)
		if info then return info.itemID, info.stackCount or 1, info.isLocked end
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

-- The bag slots to take each item from: whole stacks, the last one split.
local function Steps(plan)
	local steps, max = {}, ATTACHMENTS_MAX_SEND or 12
	for _, item in ipairs(plan) do
		local want, ids = item.n, {}
		for _, i in ipairs(ns.Catalog.Equivalents(item.id)) do ids[i] = true end
		for bag = 0, (NUM_BAG_SLOTS or 4) do
			for slot = 1, NumSlots(bag) do
				if want <= 0 or #steps >= max then break end
				local id, count = SlotInfo(bag, slot)
				if id and ids[id] then
					local take = math.min(want, count)
					steps[#steps + 1] = { id = id, bag = bag, slot = slot, n = take, whole = take == count }
					want = want - take
				end
			end
		end
	end
	return steps
end

local function Pickup(bag, slot) local C = Container(); (C.PickupContainerItem or PickupContainerItem)(bag, slot) end
local function Split(bag, slot, n) local C = Container(); (C.SplitContainerItem or SplitContainerItem)(bag, slot, n) end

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

function MailPrep.Fill()
	local plan, inMail, p, key = MailPrep.Plan()
	if not plan then return end
	local name = ns.db.chars[key] and ns.db.chars[key].name or key
	local recipient = Stock.FullName(key)
	if Attached() then return ns.Print(L["the mail already holds items: send it or take them out first."]) end
	if #plan == 0 then
		if inMail > 0 then return ns.Print(L["%d still in this character's mailbox: take them, then fill the mail."], inMail) end
		return ns.Print(L["nothing in the bags to send to %s."], name)
	end
	if MailFrameTab2 and MailFrameTab2.Click then MailFrameTab2:Click() end
	-- the full name: a first name alone is refused ("please use a full
	-- character name"); unknown until that character logs on once
	if not (ns.db.chars[key] and ns.db.chars[key].fullName) and GetRealmName and GetRealmName() == "" then
		return ns.Print(L["%s's full name is not known yet: log on %s once with the addon."], name, name)
	end
	if SendMailNameEditBox then SendMailNameEditBox:SetText(recipient) end
	if SendMailSubjectEditBox then SendMailSubjectEditBox:SetText(ns.DISPLAY_NAME .. ": " .. p.name) end
	local steps = Steps(plan)
	local i = 0
	local function Next()
		i = i + 1
		local step = steps[i]
		if not step or not (MailFrame and MailFrame:IsShown()) then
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
