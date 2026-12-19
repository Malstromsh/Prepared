-- The windows of the bank and of the mail, the game's or another addon's:
-- the one in sight (TransferUI.Window), open by the game's events.
function RUN()
	MailFrame = CreateFrame("Frame", "MailFrame"); MailFrame:Hide()
	BankFrame = CreateFrame("Frame", "BankFrame"); BankFrame:Hide()
	login()
	local ns = ShConsums
	local P, t = ns.Presets, ShConsumsTracker
	local Window = ns.TransferUI.Window
	ns.settings.placement = "float"; ns.TrackerUI.Place()
	ns.db.chars["Mule-Bite"] = { faction = ns.char.faction, realm = "Bite", name = "Mule", class = "DRUID", classID = 11, bags = {}, bank = {}, mail = {} }
	local p = P.New("Raid")
	P.AddItem(p, 13452).want = 5
	WOW.state.bags[13452] = 5
	P.SetPreparing(p.id, "Mule-Bite"); WOW.Advance(1)

	-- shown but the mailbox closed: none
	MailFrame:Show()
	eq(Window("mail"), nil, "no event: not open")
	WOW.Fire("MAIL_SHOW"); WOW.Advance(1)
	local U = ns.TransferUI
	check(Window("mail") == MailFrame and U.frame.point[2] == MailFrame and t.point[2] ~= MailFrame, "the game's mailbox: the Mail window beside it, the tracker at its place")
	-- Kerzo: the game's one shown at alpha 0, its own over it
	WOW.Fire("MAIL_CLOSED"); MailFrame:SetAlpha(0)
	local kerzo = CreateFrame("Frame", "KPE_BandejaEntrada")
	WOW.Fire("MAIL_SHOW"); WOW.Advance(1)
	check(Window("mail") == kerzo and U.frame.point[2] == kerzo, "Kerzo's window: beside it")
	check(U.frame:IsVisible() and U.frame:GetParent() == kerzo, "the Mail window with it")
	-- opened later, closed, opened again: followed
	kerzo:Hide(); WOW.Advance(0.1)
	check(Window("mail") == nil and U.frame.point[2] ~= MailFrame, "none in sight: its own place, not an invisible window")
	check(U.frame:IsVisible() and U.frame:GetParent() == UIParent and U.frame.point[1] == "CENTER", "an unknown window: the Mail window all the same")
	kerzo:Show(); WOW.Advance(0.1)
	check(U.frame.point[2] == kerzo, "back beside it")
	WOW.Fire("MAIL_CLOSED"); WOW.Advance(0.1)
	check(not U.frame:IsVisible(), "closed")

	-- the game's window hidden, no event: asked to the game
	local at = true
	Enum = { PlayerInteractionType = { MailInfo = 17 } }
	C_PlayerInteractionManager = { IsInteractingWithNpcOfType = function(kind) return kind == 17 and at end }
	MailFrame:Show(); WOW.Fire("MAIL_SHOW"); WOW.Advance(1)
	MailFrame:Hide(); WOW.Advance(0.1)
	check(ns.Stock.mailOpen, "hidden by an addon: still open")
	MailFrame:Show(); at = false; MailFrame:Hide(); WOW.Advance(0.1)
	check(not ns.Stock.mailOpen and not U.frame:IsVisible(), "left: closed")
	Enum, C_PlayerInteractionManager = nil, nil

	-- the bank
	BankFrame:Show()
	eq(Window("bank"), nil, "the bank not open")
	WOW.bankOpen = true; WOW.Fire("BANKFRAME_OPENED"); WOW.Advance(1)
	check(Window("bank") == BankFrame, "the game's bank")
	for _, name in ipairs({ "EUI_BankFrame", "BagnonBank1", "ElvUI_BankContainerFrame", "Baganator_CategoryViewBankViewFrameblizzard" }) do
		local f = CreateFrame("Frame", name)
		if name:find("Baganator") then
			UISpecialFrames[#UISpecialFrames + 1] = "Baganator_SingleViewBankViewFrameblizzard" -- never created
			UISpecialFrames[#UISpecialFrames + 1] = name
		end
		check(Window("bank") == f, name)
		f:Hide()
	end
	check(Window("bank") == BankFrame, "theirs hidden: the game's")
	WOW.bankOpen = false; WOW.Fire("BANKFRAME_CLOSED")
	eq(Window("bank"), nil, "closed")
end
