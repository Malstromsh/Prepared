-- The Bank / Mail window minimized by default while there is nothing to do
-- there; expanded once there is, and then for the whole visit (a preset chosen
-- with nothing to do does not minimize it under the mouse). Minimized by the
-- player (settings.transferMin): minimized, something to do or not.
local MONGOOSE = 13452

function SETUP()
	WOW.UseBags({ [0] = 8, [1] = 8, [-1] = 8 })
	WOW.items[MONGOOSE] = { name = "Elixir of the Mongoose", stack = 20 }
	SendMailNameEditBox = CreateFrame("EditBox", "SendMailNameEditBox")
	SendMailSubjectEditBox = CreateFrame("EditBox", "SendMailSubjectEditBox")
end

function RUN()
	BankFrame, MailFrame = CreateFrame("Frame", "BankFrame"), CreateFrame("Frame", "MailFrame")
	login(); WOW.Advance(4)
	local ns = ShConsums
	local P, U, S = ns.Presets, ns.TransferUI, WOW.slots
	local a = P.New("Raid")
	a.cond = { instance = { raid = true } }
	P.AddItem(a, MONGOOSE).want = 20
	P.Changed()
	local function Set(bags, bank)
		for _, bag in ipairs({ 0, 1, -1 }) do for i = 1, 8 do S[bag][i] = nil end end
		for i, s in pairs(bags or {}) do S[0][i] = s end
		for i, s in pairs(bank or {}) do S[-1][i] = s end
		WOW.inbox, WOW.sendMail = {}, {}
		WOW.Fire("BAG_UPDATE_DELAYED"); WOW.Fire("MAIL_INBOX_UPDATE"); WOW.Advance(1)
	end
	local function Window() return U.frame ~= nil and U.frame:IsVisible() end
	local function Icon() return U.tab ~= nil and U.tab:IsVisible() end

	-- nothing to do: the icon, nothing saved
	Set(); WOW.Bank(true); WOW.Advance(1)
	check(Icon() and not Window(), "nothing to do: minimized")
	check(ns.settings.transferMin == nil, "not saved")
	-- something comes (the bank read late, an item moved): expanded
	Set(nil, { { MONGOOSE, 5 } })
	check(Window() and not Icon(), "something to take: expanded")
	-- gone again in the same visit: stays expanded
	Set()
	check(Window(), "nothing left, same visit: still expanded")
	WOW.Bank(false); WOW.Advance(1)
	-- the next visit starts again from what there is
	WOW.Bank(true); WOW.Advance(1)
	check(Icon() and not Window(), "the next visit, nothing: minimized")
	-- expanded by a click: this visit only
	U.tab:Click(); WOW.Advance(1)
	check(Window() and ns.settings.transferMin == nil, "a click: expanded, nothing saved")
	WOW.Bank(false); WOW.Advance(1)

	-- minimized by the player: kept, something to do or not
	Set(nil, { { MONGOOSE, 5 } })
	WOW.Bank(true); WOW.Advance(1)
	check(Window(), "something to do: expanded")
	U.frame.min:Click(); WOW.Advance(1)
	check(Icon() and ns.settings.transferMin and ns.settings.transferMin.bank, "minimized by the player: saved")
	WOW.Bank(false); WOW.Advance(1)
	WOW.Bank(true); WOW.Advance(1)
	check(Icon() and not Window(), "the player's choice first: minimized with something to do")
	-- expanded again by the player: back to the default
	U.tab:Click(); WOW.Advance(1)
	check(Window() and ns.settings.transferMin == nil, "expanded: the default again")
	WOW.Bank(false); WOW.Advance(1)

	-- the mailbox the same
	Set()
	WOW.Mail(true); WOW.Advance(1)
	check(Icon() and not Window(), "the mailbox, nothing to do: minimized")
	WOW.Mail(false); WOW.Advance(1)
end
