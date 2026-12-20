-- The Bank / Mail window minimized: the addon's icon on the side of the bank's or
-- the mailbox's window, kept for each (TransferUI.lua).
local MONGOOSE, TITANS = 13452, 13510

function SETUP()
	WOW.UseBags({ [0] = 8, [1] = 8, [-1] = 8 })
	WOW.items[MONGOOSE] = { name = "Elixir of the Mongoose", stack = 20 }
	WOW.items[TITANS] = { name = "Flask of the Titans", stack = 5 }
	C_PlayerInteractionManager = false -- absent: the mailbox hidden is the mailbox closed
	SendMailNameEditBox = CreateFrame("EditBox", "SendMailNameEditBox")
	SendMailSubjectEditBox = CreateFrame("EditBox", "SendMailSubjectEditBox")
end

-- A frame's place on the screen.
local function At(f, left, right, top, bottom)
	f.GetLeft, f.GetRight = function() return left end, function() return right end
	f.GetTop, f.GetBottom = function() return top end, function() return bottom end
	return f
end

function RUN()
	BankFrame, MailFrame = CreateFrame("Frame", "BankFrame"), CreateFrame("Frame", "MailFrame")
	login(); WOW.Advance(4)
	local ns = ShConsums
	local P, U, S = ns.Presets, ns.TransferUI, WOW.slots
	local p = P.New("Raid")
	P.AddItem(p, MONGOOSE).want = 20
	P.AddItem(p, TITANS).want = 2
	P.Force(p.id); P.Changed()
	local function Set(bags, bank, inbox)
		for _, bag in ipairs({ 0, 1, -1 }) do for i = 1, 8 do S[bag][i] = nil end end
		for i, s in pairs(bags or {}) do S[0][i] = s end
		for i, s in pairs(bank or {}) do S[-1][i] = s end
		WOW.inbox, WOW.sendMail, WOW.sent = inbox or {}, {}, {}
		WOW.Fire("BAG_UPDATE_DELAYED"); WOW.Fire("MAIL_INBOX_UPDATE"); WOW.Advance(1)
	end
	local function Bank(open) WOW.Bank(open); WOW.Advance(1) end
	local function Mail(open) WOW.Mail(open); WOW.Advance(1) end
	local function Window() return U.frame ~= nil and U.frame:IsVisible() end
	local function Icon() return U.tab ~= nil and U.tab:IsVisible() end
	local function Tip()
		local lines, add, set = {}, GameTooltip.AddLine, GameTooltip.SetText
		GameTooltip.AddLine = function(_, l) lines[#lines + 1] = l end
		GameTooltip.SetText = function(_, l) lines[#lines + 1] = l end
		U.tab.scripts.OnEnter(U.tab); U.tab.scripts.OnLeave(U.tab)
		GameTooltip.AddLine, GameTooltip.SetText = add, set
		return table.concat(lines, " / ")
	end

	-- minimized, expanded
	Set({ { TITANS, 9 } }, { { MONGOOSE, 3 } }); Bank(true)
	check(Window() and not Icon(), "the window first")
	U.frame.min:Click()
	check(Icon() and not Window(), "minimized: the icon alone")
	local tab = U.tab
	check(tab.icon.texture == ns.ICON and tab:GetParent() == BankFrame and tab.point[2] == BankFrame, "the addon's icon, on the bank")
	eq(Tip(), "Prepared: Bank / 3 to take, 7 extra / Click: expand", "what there is to do")
	tab:Click()
	check(Window() and not Icon() and ns.settings.transferMin == nil, "a click: the window again")
	U.frame.min:Click()

	-- kept, for the bank alone; opened by itself as before
	Bank(false); check(not Icon() and not Window(), "closed with the bank")
	Bank(true); check(Icon() and not Window(), "the next visit: still minimized")
	Bank(false); Set({ { TITANS, 9 } }, nil, { { { MONGOOSE, 5 } } }); Mail(true)
	check(Window() and not Icon(), "the mail: not minimized")
	U.frame.min:Click(); check(Icon() and tab:GetParent() == MailFrame, "it is now")
	eq(Tip(), "Prepared: Mail / 5 to take, 7 extra / Click: expand", "at the mailbox")
	tab:Click(); Mail(false); Bank(true); check(Icon(), "the bank still is")
	Bank(false); Set({ { MONGOOSE, 20 }, { TITANS, 2 } }); Bank(true)
	check(not Icon() and not Window(), "nothing to do: nothing, as for the window")
	Set({ { MONGOOSE, 20 }, { TITANS, 3 } }); check(Icon() and not Window(), "a surplus: the icon")
	Set({ { MONGOOSE, 20 }, { TITANS, 2 } })
	eq(Tip(), "Prepared: Bank / Nothing to do here / Click: expand", "done: said")

	-- closed by the cross: no icon either before the next visit
	Set({ { TITANS, 3 } }); tab:Click(); U.frame.close:Click(); Set({ { TITANS, 4 } })
	check(not Icon() and not Window(), "closed: neither")
	U.SetMinimized("bank", true); check(not Icon(), "nor minimized")
	-- asked for: the window
	ns.Commands.Run("bank"); WOW.Advance(0.1)
	check(Window() and not Icon() and ns.settings.transferMin == nil, "/prep bank expands it")
	U.frame.min:Click()

	-- no work but while one of them shows
	check(tab.scripts.OnUpdate and not U.frame.scripts.OnUpdate, "the icon's timer, not the window's")
	local looked, slot = 0, U.EdgeSlot
	U.EdgeSlot = function(...) looked = looked + 1; return slot(...) end
	tab.scripts.OnUpdate(tab, 0.3)
	local n = looked
	for _ = 1, 10 do WOW.now = WOW.now + 0.2; tab.scripts.OnUpdate(tab, 0.2) end
	eq(looked, n, "its place not read each time")
	WOW.now = WOW.now + 3; tab.scripts.OnUpdate(tab, 0.3); eq(looked, n + 1, "every 3 seconds")
	-- a fight
	WOW.state.combat = true; WOW.Fire("PLAYER_REGEN_DISABLED")
	check(not Icon() and not tab.scripts.OnUpdate, "a fight: hidden, no timer")
	n = looked; Set({ { TITANS, 5 } }); check(not Icon() and looked == n, "nothing until its end")
	WOW.state.combat = false; WOW.Fire("PLAYER_REGEN_ENABLED"); WOW.Advance(1); check(Icon(), "back")
	tab:Click(); check(U.frame.scripts.OnUpdate and not tab.scripts.OnUpdate, "expanded: the window's timer alone")
	U.frame.min:Click(); Bank(false)
	check(not tab.scripts.OnUpdate and not U.frame.scripts.OnUpdate, "closed: none")
	U.EdgeSlot = slot

	-- each window, its layer; hidden with it
	U.SetMinimized("mail", true)
	local function Host(kind, f, name)
		f:SetFrameStrata("HIGH"); f:Show(); U.Update()
		check(Icon() and tab:GetParent() == f and tab.point[2] == f and tab:GetFrameStrata() == "HIGH" and not Window(), name .. ": on it")
		f.shown = false; check(not Icon(), name .. ": hidden with it")
		f.shown = true; f:Hide(); WOW.Advance(0.1)
	end
	Set({ { TITANS, 5 } }); Bank(true)
	for _, name in ipairs({ "EUI_BankFrame", "BagnonBank1", "ElvUI_BankContainerFrame", "Baganator_SingleViewBankViewFrameblizzard" }) do
		if name:find("Baganator") then UISpecialFrames[#UISpecialFrames + 1] = name end
		Host("bank", CreateFrame("Frame", name), name)
	end
	Host("bank", BankFrame, "the game's bank")
	-- none known: in the window's place
	check(Icon() and tab:GetParent() == UIParent and tab.point[1] == "CENTER" and not tab.back:IsShown(), "unknown: the middle of the screen")
	ns.settings.transferPos = { bank = { 300, 600 } }; U.Update()
	check(tab.point[2] == UIParent and tab.point[4] == 300 and tab.point[5] == 600, "or where the window was dragged")
	BankFrame:Show(); WOW.Advance(0.1)
	check(tab.point[2] == BankFrame, "a known one: on it, the window floating or not")
	ns.settings.transferPos = nil; Bank(false); Mail(true)
	for _, name in ipairs({ "KPE_BandejaEntrada", "KPE_MarcoRedaccion", "OpenMailFrame" }) do Host("mail", CreateFrame("Frame", name), name) end
	Host("mail", MailFrame, "the game's mailbox")
	MailFrame:Show(); WOW.Advance(0.1)

	-- reset: the window again
	ns.ConfigUI.ResetSection("transfer"); check(Window() and not Icon() and ns.settings.transferMin == nil, "reset")

	-- the buttons' own words
	P.Force(nil); p.cond = { instance = { raid = true } }; P.Changed()
	Set({ { TITANS, 2 } }); U.Open()
	eq(U.Todo("mail", { p = p })[1], U.frame.all.text .. ": 2", "Send all, as its button")
	eq(U.frame.all.text, "Send all", "that one")
	Mail(false); Bank(true); U.Open()
	eq(U.Todo("bank", { p = p })[1], U.frame.all.text .. ": 2", "Store all, as its button")
	eq(U.frame.all.text, "Store all", "that one too")
	Bank(false)
	ns.db.chars["Mule-Bite"] = { faction = ns.char.faction, realm = "Bite", name = "Mule", class = "DRUID", classID = 11, bags = {}, bank = {}, mail = {} }
	P.SetPreparing(p.id, "Mule-Bite"); Mail(true); U.Open()
	eq(table.concat(U.Todo("mail", { p = p, forKey = "Mule-Bite" }), " / "), U.frame.extra.text .. ": 2", "Send to Mule, as its button")
	eq(U.frame.extra.text, "Send to Mule", "that one")

	-- minimized as mails go: stopped, as by the cross
	U.frame.extra:Click(); check(PreparedSend:IsShown(), "the summary")
	local stopped, stop = 0, ns.MailPrep.Stop
	ns.MailPrep.Stop = function() stopped = stopped + 1; return stop() end
	U.frame.min:Click()
	check(stopped == 1 and not PreparedSend:IsShown() and Icon(), "stopped, the summary closed")
	ns.MailPrep.Stop = stop; Mail(false)

	-- where there is room on the side
	local w = At(CreateFrame("Frame"), 100, 500, 800, 300)
	UIParent.GetRight = function() return 1600 end
	for _, f in ipairs({ w, UIParent }) do f.GetEffectiveScale = function() return 1 end end
	local function Inside(...) local c = At(CreateFrame("Frame", nil, w), ...); c.GetEffectiveScale = w.GetEffectiveScale; return c end
	local function Slot() local side, x, y = U.EdgeSlot(w, 28); return side .. " " .. x .. " " .. y end
	Inside(95, 506, 805, 295) -- its border
	eq(Slot(), "RIGHT 0 -4", "a free side: at its top")
	local one, two = Inside(502, 534, 750, 718), Inside(502, 534, 706, 674)
	eq(Slot(), "RIGHT 0 -4", "the game's bank: above its tabs, not where the next one comes")
	At(one, 502, 534, 780, 748); At(two, 502, 534, 736, 704)
	eq(Slot(), "RIGHT 0 12", "tabs near the top (Baganator): above them, a little over the window")
	At(one, 502, 534, 800, 768); At(two, 502, 534, 764, 732)
	eq(Slot(), "RIGHT 0 -72", "from the very top: under them")
	local panel = Inside(500, 700, 800, 300)
	eq(Slot(), "LEFT 0 -4", "a panel all along: the left side")
	At(w, 10, 500, 800, 300); eq(Slot(), "RIGHT 200 -4", "none on the left: past the panel")
	At(w, 100, 500, 800, 300); panel:Hide(); eq(Slot(), "RIGHT 0 -72", "the panel closed")
	UIParent.GetRight = function() return 510 end
	eq(Slot(), "LEFT 0 -4", "against the screen's edge: the left side")
	UIParent.GetRight, UIParent.GetEffectiveScale = nil, nil
end
