-- Preparing for another character, at the mailbox: the mail filled in one
-- click (MailPrep.lua); sending stays the player's.
local MONGOOSE, TITANS = 13452, 13510

function SETUP()
	-- the bags by slot: { itemID, count }
	WOW.slots = { [0] = { [1] = { MONGOOSE, 2 }, [2] = { TITANS, 1 } }, [1] = { [3] = { MONGOOSE, 5 } } }
	C_Container.GetContainerNumSlots = function(bag) return WOW.slots[bag] and 16 or 0 end
	C_Container.GetContainerItemInfo = function(bag, slot)
		local s = WOW.slots[bag] and WOW.slots[bag][slot]
		if s then return { itemID = s[1], stackCount = s[2], isLocked = false } end
	end
	C_Container.PickupContainerItem = function(bag, slot)
		local s = WOW.slots[bag][slot]
		WOW.cursorItem, WOW.cursorCount = s[1], s[2]
	end
	C_Container.SplitContainerItem = function(bag, slot, n)
		local s = WOW.slots[bag][slot]
		WOW.cursorItem, WOW.cursorCount = s[1], n
	end
	function ClickSendMailItemButton(i)
		WOW.sendMail[i] = { WOW.cursorItem, WOW.cursorCount }
		WOW.cursorItem = nil
	end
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
	ns.db.chars["Jaina-Bite"] = { name = "Jaina", realm = "Bite", faction = ns.char.faction, class = "WARRIOR", classID = 1,
		bags = { [MONGOOSE] = 10 }, bank = {}, mail = {} }
	local raid = { id = 900, name = "Warrior raid", class = "WARRIOR", auto = true, cond = {}, items = {
		{ id = MONGOOSE, want = 15 }, { id = TITANS, want = 2 } }, creator = "Jaina-Bite" }
	table.insert(ns.db.presets, raid)
	-- this character's bags: 7 Mongoose (2 + 5), 1 Titans
	WOW.state.bags[MONGOOSE] = 7
	WOW.state.bags[TITANS] = 1
	WOW.sendMail = {}

	-- not preparing for anyone: no button
	MailFrame:Show()
	WOW.Fire("MAIL_SHOW")
	WOW.Advance(0.5)
	check(not (ns.MailPrep.button and ns.MailPrep.button:IsShown()), "no button without a preparation for another")

	P.SetPreparing(900, "Jaina-Bite")
	WOW.Advance(0.5)
	local b = ns.MailPrep.button
	check(b and b:IsShown() and b.text:find("Fill mail to Jaina"), "the button: " .. tostring(b and b.text))

	-- Jaina needs 5 Mongoose and 2 Titans: 5 (2 + 3 split from the 5) and 1 here
	b:Click()
	WOW.Advance(2)
	eq(SendMailNameEditBox:GetText(), "Jaina", "to Jaina")
	check(SendMailSubjectEditBox:GetText():find("Warrior raid"), "the subject")
	local sent = {}
	for _, a in pairs(WOW.sendMail) do sent[a[1]] = (sent[a[1]] or 0) + a[2] end
	eq(sent[MONGOOSE], 5, "5 Mongoose attached (a stack and a split)")
	eq(sent[TITANS], 1, "the Titans attached")
	check(WOW.cursorItem == nil, "nothing left on the cursor")

	-- a second click with items attached: nothing more
	local n = 0
	for _ in pairs(WOW.sendMail) do n = n + 1 end
	b:Click()
	WOW.Advance(2)
	local m = 0
	for _ in pairs(WOW.sendMail) do m = m + 1 end
	eq(m, n, "the mail already holds items: left as it is")
	check(chatContains("already holds items"), "said so")

	-- the mailbox closed: no button
	MailFrame:Hide()
	WOW.Fire("MAIL_CLOSED")
	check(not b:IsShown(), "hidden with the mailbox")
end
