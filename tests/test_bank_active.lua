-- The Bank / Mail window and its icon: shown as long as the bank or the mailbox
-- is, a preset active (Always, or its conditions met) or not, whatever the
-- tracker shows; the preset it shows (TransferUI.lua, DefaultChoice).
local MONGOOSE, TITANS = 13452, 13510

function SETUP()
	WOW.UseBags({ [0] = 8, [1] = 8, [-1] = 8 })
	WOW.items[MONGOOSE] = { name = "Elixir of the Mongoose", stack = 20 }
	WOW.items[TITANS] = { name = "Flask of the Titans", stack = 5 }
	C_PlayerInteractionManager = false -- absent: the mailbox hidden is the mailbox closed
	SendMailNameEditBox = CreateFrame("EditBox", "SendMailNameEditBox")
	SendMailSubjectEditBox = CreateFrame("EditBox", "SendMailSubjectEditBox")
end

function RUN()
	BankFrame, MailFrame = CreateFrame("Frame", "BankFrame"), CreateFrame("Frame", "MailFrame")
	login(); WOW.Advance(4)
	local ns = ShConsums
	local P, U, T, S = ns.Presets, ns.TransferUI, ns.TrackerUI, WOW.slots
	local raid = { instance = { raid = true } } -- not active in town
	local a, b = P.New("Raid"), P.New("Week 1")
	for _, p in ipairs({ a, b }) do p.cond = raid end
	P.AddItem(a, MONGOOSE).want = 20
	P.AddItem(b, TITANS).want = 2
	P.Changed()
	local function Set(bags, bank)
		for _, bag in ipairs({ 0, 1, -1 }) do for i = 1, 8 do S[bag][i] = nil end end
		for i, s in pairs(bags or {}) do S[0][i] = s end
		for i, s in pairs(bank or {}) do S[-1][i] = s end
		WOW.inbox, WOW.sendMail, WOW.sent = {}, {}, {}
		WOW.Fire("BAG_UPDATE_DELAYED"); WOW.Fire("MAIL_INBOX_UPDATE"); WOW.Advance(1)
	end
	local function Read() WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1) end
	local function Window() return U.frame ~= nil and U.frame:IsVisible() end
	local function Icon() return U.tab ~= nil and U.tab:IsVisible() end
	-- At the bank, then at the mailbox, expanded then minimized: what shows.
	local function Seen()
		local out = {}
		for _, kind in ipairs({ "bank", "mail" }) do
			for _, min in ipairs({ false, true }) do
				U.SetMinimized(kind, min)
				if kind == "bank" then WOW.Bank(true) else WOW.Mail(true) end
				WOW.Advance(1)
				out[#out + 1] = kind .. (min and " icon: " or " window: ")
					.. tostring(min and Icon() or not min and Window())
				if kind == "bank" then WOW.Bank(false) else WOW.Mail(false) end
				WOW.Advance(1)
			end
			U.SetMinimized(kind, false)
		end
		return table.concat(out, ", ")
	end
	local ALL = "bank window: true, bank icon: true, mail window: true, mail icon: true"

	-- the elixirs of Raid in the bags at the count to keep
	Set({ { MONGOOSE, 20 } })
	check(P.Active() == nil, "none active in town")
	eq(Seen(), ALL, "none active: opened, Store all and Send all")

	-- the same, Raid active: whatever the tracker shows
	local look = ns.Look()
	local mongoose = ns.Catalog.Get(MONGOOSE).b
	local cases = {
		{ "the tracker shown", function() look.onlyDue = false end },
		{ "the tracker hidden (Only show missing buffs, all up)", function()
			look.onlyDue = true
			WOW.state.auras[mongoose] = { expirationTime = WOW.now + 3000, duration = 3600 }
		end, function() return not T.frame:IsShown() end },
		{ "compact", function() look.onlyDue, look.compact = false, true end },
		{ "list", function() look.onlyDue, look.compact = false, false end },
	}
	for _, how in ipairs({ "Always", "its conditions" }) do
		for _, c in ipairs(cases) do
			if how == "Always" then P.Force(a.id) else P.Force(nil); a.cond, a.auto = {}, true end
			P.Changed()
			WOW.state.auras = {}
			c[2](); T.ApplyLook(); Read()
			check(P.Active() == a, how .. ", " .. c[1] .. ": Raid active")
			if c[3] then check(c[3](), how .. ", " .. c[1] .. ": so it is") end
			eq(Seen(), ALL, how .. ", " .. c[1] .. ": as without one")
		end
		P.Force(nil); a.cond, a.auto = raid, nil; P.Changed()
	end
	WOW.state.auras = {}; look.onlyDue = true; T.ApplyLook(); Read()

	-- preparing: the same with Raid active or not
	Set({ { MONGOOSE, 15 } }, { { MONGOOSE, 5 } })
	P.SetPreparing(a.id); WOW.Advance(1)
	local none = Seen()
	-- nothing to take from the mailbox: its icon
	eq(none, "bank window: true, bank icon: true, mail window: false, mail icon: true", "preparing: shown, the mailbox minimized")
	P.Force(a.id); P.Changed(); WOW.Advance(1)
	eq(Seen(), none, "preparing, Raid active: the same")
	P.Force(nil); P.SetPreparing(nil); P.Changed(); WOW.Advance(1)
	ns.char.transferPick = nil -- chosen by preparing it: kept, nothing to do or not

	-- active with nothing to do here: the first other one with something
	Set({ { TITANS, 2 } })
	P.Force(a.id); P.Changed(); WOW.Advance(1)
	WOW.Bank(true); WOW.Advance(1)
	check(Window() and U.frame.preset.text == "Week 1", "Raid has nothing here: Week 1, its Store all")
	WOW.Bank(false); WOW.Advance(1)
	-- something here: the active one first
	Set({ { TITANS, 2 }, { MONGOOSE, 3 } })
	WOW.Bank(true); WOW.Advance(1)
	check(Window() and U.frame.preset.text == "Raid", "Raid has: Raid")
	WOW.Bank(false); WOW.Advance(1)

	-- the one chosen last with nothing to do here: the active one with something
	ns.char.transferPick = { id = b.id }
	Set(nil, { { MONGOOSE, 5 } })
	WOW.Bank(true); WOW.Advance(1)
	check(Window() and U.frame.preset.text == "Raid", "Week 1 chosen, nothing of it here: Raid, its elixirs to take")
	WOW.Bank(false); WOW.Advance(1)
	-- that one with something: it
	Set({ { TITANS, 1 } }, { { MONGOOSE, 5 } })
	WOW.Bank(true); WOW.Advance(1)
	check(Window() and U.frame.preset.text == "Week 1", "Week 1 has: Week 1")
	WOW.Bank(false); WOW.Advance(1)
	-- none with anything: the one chosen, shown all the same
	Set()
	WOW.Bank(true); WOW.Advance(1)
	check(Icon() and not Window(), "nothing anywhere: minimized")
	U.SetMinimized("bank", false); WOW.Advance(1)
	check(Window() and U.frame.preset.text == "Week 1", "nothing anywhere: Week 1 all the same")
	WOW.Bank(false); WOW.Advance(1)

	-- a preparation stopped: the preset kept, nothing of it here or not
	ns.char.transferPick = nil
	Set(nil, { { MONGOOSE, 5 } })
	WOW.Bank(true); WOW.Advance(1)
	local f = U.frame
	check(f.preset.text == "Raid", "Raid active, its elixirs to take")
	f.preset:Click(); WOW.MenuClick("Week 1"); WOW.Advance(0.1)
	f.prepare:Click(); WOW.Advance(1)
	check(P.Preparing() == b and f.preset.text == "Week 1", "Week 1 chosen, prepared")
	f.prepare:Click(); WOW.Advance(1)
	check(P.Preparing() == nil and f.preset.text == "Week 1", "stopped: still Week 1")
	WOW.Bank(false); WOW.Advance(1)
	ns.char.transferPick = nil
	WOW.Bank(true); WOW.Advance(1)
	check(f.preset.text == "Raid", "another visit: Raid")
	P.SetPreparing(b.id); WOW.Advance(1)
	check(f.preset.text == "Week 1", "Week 1 prepared elsewhere: it")
	P.SetPreparing(nil); WOW.Advance(1)
	check(f.preset.text == "Week 1", "stopped elsewhere: still Week 1")
	WOW.Bank(false); WOW.Advance(1)
	P.Force(nil)
end
