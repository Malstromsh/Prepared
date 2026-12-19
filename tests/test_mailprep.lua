-- Preparing for another character, at the mailbox: the mail filled in one
-- click (Transfer.lua); sending stays the player's.
local MONGOOSE, TITANS = 13452, 13510

function SETUP()
	-- the bags by slot: { itemID, count }
	WOW.slots = { [0] = { [1] = { MONGOOSE, 2 }, [2] = { TITANS, 1 } }, [1] = { [3] = { MONGOOSE, 5 } } }
	C_Container.GetContainerNumSlots = function(bag) return WOW.slots[bag] and 16 or 0 end
	C_Container.GetContainerItemInfo = function(bag, slot)
		local s = WOW.slots[bag] and WOW.slots[bag][slot]
		if s then return { itemID = s[1], stackCount = s[2], isLocked = false } end
	end
	-- the cursor: { id, n, bag, slot } picked up (whole) or split off
	C_Container.PickupContainerItem = function(bag, slot)
		WOW.slots[bag] = WOW.slots[bag] or {}
		local s = WOW.slots[bag][slot]
		local c = WOW.cursor
		if c and not s then
			-- put down in an empty slot: the split lands there
			WOW.slots[bag][slot] = { c.id, c.n }
			local src = WOW.slots[c.bag][c.slot]
			src[2] = src[2] - c.n
			WOW.cursor, WOW.cursorItem = nil, nil
		elseif s and not c then
			WOW.cursor = { id = s[1], n = s[2], bag = bag, slot = slot, whole = true }
			WOW.cursorItem = s[1]
		end
	end
	C_Container.SplitContainerItem = function(bag, slot, n)
		local s = WOW.slots[bag][slot]
		WOW.cursor = { id = s[1], n = n, bag = bag, slot = slot }
		WOW.cursorItem = s[1]
	end
	C_Container.GetContainerNumFreeSlots = function(bag) return WOW.slots[bag] and 10 or 0, 0 end
	function ClickSendMailItemButton(i)
		local c = WOW.cursor
		if not c then return end
		-- the mail takes the whole stack the cursor came from (not a split)
		local src = WOW.slots[c.bag][c.slot]
		WOW.sendMail[i] = { src[1], src[2] }
		WOW.slots[c.bag][c.slot] = nil
		WOW.cursor, WOW.cursorItem = nil, nil
	end
	ClearCursor = function() WOW.cursor, WOW.cursorItem = nil, nil end
	GetCursorInfo = function() if WOW.cursor then return "item", WOW.cursor.id end end
	MailFrame = CreateFrame("Frame", "MailFrame")
	MailFrame.shown = false
	MailFrameTab2 = CreateFrame("Button", "MailFrameTab2")
	SendMailNameEditBox = CreateFrame("EditBox", "SendMailNameEditBox")
	SendMailSubjectEditBox = CreateFrame("EditBox", "SendMailSubjectEditBox")
end

function RUN()
	login()
	local ns = ShConsums
	local P = ns.Presets
	ns.db.chars["Garrosh-Bite"] = { name = "Garrosh", realm = "Bite", faction = ns.char.faction, class = "WARRIOR", classID = 1,
		bags = { [MONGOOSE] = 10 }, bank = {}, mail = {} }
	local raid = { id = 900, name = "Warrior raid", class = "WARRIOR", auto = true, cond = {}, items = {
		{ id = MONGOOSE, want = 14 }, { id = TITANS, want = 2 } }, creator = "Garrosh-Bite" }
	table.insert(ns.db.presets, raid)
	-- this character's bags: 7 Mongoose (2 + 5), 1 Titans
	WOW.state.bags[MONGOOSE] = 7
	WOW.state.bags[TITANS] = 1
	WOW.sendMail = {}

	ns.settings.placement = "float"; ns.TrackerUI.Place()
	local t = ShConsumsTracker

	-- not preparing for anyone: no button, the tracker where it is
	MailFrame:Show()
	WOW.Fire("MAIL_SHOW")
	WOW.Advance(0.5)
	check(t.point[2] ~= MailFrame, "no docking without a preparation")

	-- preparing for Garrosh: beside the mailbox, the Mail window under it
	P.SetPreparing(900, "Garrosh-Bite")
	WOW.Advance(0.5)
	ns.TrackerUI.Refresh()
	check(t.point[1] == "TOPLEFT" and t.point[2] == MailFrame, "the tracker beside the mailbox")
	local b = ns.TransferUI.frame.extra
	check(b:IsVisible() and b.text == "Fill mail to Garrosh" and t.sub.text:find("Garrosh"), "its button, the name under the tracker's title: " .. tostring(b.text))
	-- dragged elsewhere beside the mailbox (another addon's panel there):
	-- kept, relative to it, the next time
	function MailFrame:GetRight() return 400 end
	function MailFrame:GetTop() return 700 end
	function MailFrame:GetEffectiveScale() return 1 end
	function t:GetLeft() return 420 end
	function t:GetTop() return 500 end
	function t:GetEffectiveScale() return 1 end
	t.scripts.OnDragStart(t)
	t.scripts.OnDragStop(t)
	local off = ns.settings.dockOffsets and ns.settings.dockOffsets.mail
	check(off and off[1] == 20 and off[2] == -200, "the place beside the mailbox kept")
	check(t.point[2] == MailFrame and t.point[4] == 20 and t.point[5] == -200, "anchored there")
	check(ns.settings.trackerPos == nil or ns.settings.trackerPos[3] ~= 420, "its own place untouched")

	-- a mail being read opens on the right: beside that one
	OpenMailFrame = CreateFrame("Frame", "OpenMailFrame")
	OpenMailFrame:Show()
	ns.TrackerUI.Refresh()
	check(t.point[2] == OpenMailFrame, "beside the mail being read")
	OpenMailFrame:Hide()
	WOW.Advance(0.1)
	check(t.point[2] == MailFrame, "back beside the mailbox")

	-- Forever: no realm, a first name and a surname; a first name alone is
	-- refused by the game, so not filled
	local realm = GetRealmName
	GetRealmName = function() return "" end
	ns.MailPrep.Fill({ p = raid, forKey = "Garrosh-Bite" })
	check(chatContains("full name is not known yet") and next(WOW.sendMail) == nil, "no full name yet: nothing filled")
	ns.db.chars["Garrosh-Bite"].fullName = "Garrosh Hurlenfer"

	-- Garrosh needs 4 Mongoose and 2 Titans: 4 (2 + 2 split from the 5) and 1 here
	b:Click()
	WOW.Advance(2)
	eq(SendMailNameEditBox:GetText(), "Garrosh Hurlenfer", "to Garrosh, by its full name")
	GetRealmName = realm
	eq(ns.Stock.KeyByName("garrosh hurlenfer"), "Garrosh-Bite", "the full name finds the character (mail sent)")
	check(SendMailSubjectEditBox:GetText():find("Warrior raid"), "the subject")
	local sent = {}
	for _, a in pairs(WOW.sendMail) do sent[a[1]] = (sent[a[1]] or 0) + a[2] end
	eq(sent[MONGOOSE], 4, "4 Mongoose attached (a stack, and 2 split off the 5 into a free slot)")
	eq(WOW.slots[1][3][2], 3, "the rest of that stack stays in the bags")
	eq(sent[TITANS], 1, "the Titans attached")
	check(WOW.cursorItem == nil, "nothing left on the cursor")
	-- attached, not sent: still here, not to buy
	WOW.state.bags[MONGOOSE], WOW.state.bags[TITANS] = 3, 0
	local rows = {}
	for _, r in ipairs(P.Shopping(raid, "Garrosh-Bite")) do rows[r.id] = r end
	check(rows[MONGOOSE].fromHere == 4 and rows[MONGOOSE].toGet == 0, "the attached Mongoose count as here")
	check(rows[TITANS].fromHere == 1 and rows[TITANS].toGet == 1, "the attached Titans too")
	local plan = ns.MailPrep.Plan({ p = raid, forKey = "Garrosh-Bite" })
	eq(#plan, 0, "nothing more to attach")

	-- a second click with items attached: nothing more
	local n = 0
	for _ in pairs(WOW.sendMail) do n = n + 1 end
	ns.MailPrep.Fill({ p = raid, forKey = "Garrosh-Bite" })
	WOW.Advance(2)
	local m = 0
	for _ in pairs(WOW.sendMail) do m = m + 1 end
	eq(m, n, "the mail already holds items: left as it is")

	-- the mailbox's window hidden: back to its place at once, before the
	-- event (an addon may hide that window: test_windows.lua)
	MailFrame:Hide()
	WOW.Advance(0.1)
	check(t.point[2] ~= MailFrame, "its place again at once")
	WOW.Fire("MAIL_CLOSED"); WOW.Advance(0.1)
	check(not b:IsVisible(), "closed: no button")
end
