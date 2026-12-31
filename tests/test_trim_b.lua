-- Fewer settings, block B (0.6.0-beta.15): settings merged. The migration of
-- each old key (once); the rebuff threshold in four choices per hour of buff,
-- never under 2 min; one gap between the icons; one scale for the /prep, Craft
-- or buy and Bank / Mail windows (80 to 130%); one Lines while preparing for
-- the tracker and the Bank / Mail window; one placement for the Bank and Mail
-- windows, each at its own place once dragged, beside its game window until;
-- one lock for the tracker, in its right-click menu as a list and compact.
local MONGOOSE, STEW = 13452, 250068

function SETUP()
	ShConsumsDB = { settings = {
		betaSeen = true, tipsSeen = true,
		refreshMin = 300, craftScale = 1.5, transferScale = 0.9, transferLines = 20,
		trackerLocked = false, compactLocked = true,
		transferPos = { bank = { 300, 600 } }, -- the bank's window floating, the mail's docked
		look = { compact = true, compactGapX = 4, compactGapY = 9 },
	} }
	C_PlayerInteractionManager = false -- absent: the mailbox hidden is the mailbox closed
	BankFrame, MailFrame = CreateFrame("Frame", "BankFrame"), CreateFrame("Frame", "MailFrame")
	BankFrame:Hide(); MailFrame:Hide()
	for _, id in ipairs({ MONGOOSE, STEW }) do WOW.state.bags[id] = 5 end
end

function RUN()
	login()
	local ns = ShConsums
	local C, T, U = ns.ConfigUI, ns.TrackerUI, ns.TransferUI
	local s, look = ns.settings, ns.Look()

	-- 1. the migration
	check(ShConsumsDB.trimB, "once per account")
	eq(rawget(s, "refreshMin"), nil, "the threshold's minimum: erased")
	check(look.compactGap == 9 and rawget(look, "compactGapX") == nil and rawget(look, "compactGapY") == nil, "the icons' gaps: the wider")
	check(s.windowScale == 1.3 and rawget(s, "craftScale") == nil and rawget(s, "transferScale") == nil,
		"the windows' scale: Craft or buy's, within 130%")
	check(look.prepLines == 20 and rawget(s, "transferLines") == nil, "the lines: Bank / Mail's when the tracker had none")
	check(s.trackerLocked == true and rawget(s, "compactLocked") == nil, "the icons in use: their lock")
	local function Migrated(settings, read)
		local db = ShConsumsDB
		ShConsumsDB = { settings = settings }; ns.InitDB()
		local got = read(ns.settings, ns.Look())
		ShConsumsDB = db; ns.InitDB()
		return got
	end
	local function Scale(st) return tostring(rawget(st, "windowScale")) end
	eq(Migrated({ configScale = 1.1, craftScale = 1.2, transferScale = 0.9 }, Scale), "1.1", "the /prep window's first")
	eq(Migrated({ craftScale = 1.2, transferScale = 0.9 }, Scale), "1.2", "else Craft or buy's")
	eq(Migrated({ transferScale = 0.6 }, Scale), "0.8", "else Bank / Mail's, within 80%")
	eq(Migrated({ configScale = 1 }, Scale), "nil", "100%: nothing saved")
	local function Lines(_, l) return tostring(rawget(l, "prepLines")) end
	eq(Migrated({ transferLines = 15 }, Lines), "nil", "the old default written: no choice carried")
	eq(Migrated({ transferLines = 0, look = { prepLines = 10 } }, Lines), "10", "the tracker's own kept")
	eq(Migrated({ transferLines = 0 }, Lines), "0", "Bank / Mail's: All")
	local function Gap(_, l) return tostring(rawget(l, "compactGap")) end
	eq(Migrated({ look = { compactGapX = 2, compactGapY = 2 } }, Gap), "nil", "the old defaults: nothing saved")
	eq(Migrated({ look = { compactGapX = 6 } }, Gap), "6", "one saved: it")
	local function Lock(st) return tostring(st.trackerLocked) end
	eq(Migrated({ trackerLocked = true, compactLocked = false }, Lock), "true", "a list in use: its lock")
	-- once: written again since, kept
	ShConsumsDB.settings.refreshMin = 60; ns.InitDB()
	eq(rawget(ns.settings, "refreshMin"), 60, "a reload: no second pass")
	ns.settings.refreshMin = nil
	s, look = ns.settings, ns.Look()

	-- 2. the rebuff threshold: four choices, never under 2 min
	local R = ns.Tracker.RefreshAt
	eq(R({ duration = 3600 }), 300, "5 min per hour by default")
	eq(R({ duration = 900 }), 120, "a 15 min buff: 2 min, not 1:15")
	eq(R({ duration = 120 }), 60, "a 2 min buff: half of it")
	s.refreshMin = 0
	eq(R({ duration = 900 }), 120, "the old minimum ignored")
	s.refreshMin = nil
	C.OpenSettings()
	local o = C.options
	eq(o.warn.rowLabel.text, "Rebuff threshold", "its row")
	eq(o.warn.text, "5 min per hour of buff", "its value: the default, 5 min")
	o.warn:Click()
	local radios, titles = {}, 0
	for _, e in ipairs(WOW.lastMenu.entries) do
		if e.kind == "radio" then radios[#radios + 1] = e.text end
		if e.kind == "title" then titles = titles + 1 end
	end
	eq(table.concat(radios, ", "), "3 min per hour of buff, 5 min per hour of buff, 10 min per hour of buff, 15 min per hour of buff", "four choices")
	eq(titles, 0, "no title")
	WOW.MenuClick("15 min per hour of buff")
	check(s.refreshShare == 4 and o.warn.text == "15 min per hour of buff" and R({ duration = 3600 }) == 900, "15 min: a quarter")
	s.refreshShare = nil; C.RefreshSettings()

	-- 3. the Settings tab: one gap, one lock, one section for the windows
	check(o.compactGap and o.compactGapX == nil and o.compactGapY == nil and o.compactGap.rowLabel.text == "Spacing", "one Spacing slider")
	check(o.lock and o.compactLock == nil, "one Lock tracker box")
	check(o.sections.windows and o.sections.craft == nil and o.sections.transfer == nil, "one section for the windows")
	eq(o.sections.windows.heading.text, "Craft or buy, bank and mail", "its heading")
	check(o.craftPlace and o.transferPlace and o.bankAlt and o.craftScale == nil and o.transferScale == nil
		and o.transferLines == nil and o.bankPlace == nil and o.mailPlace == nil, "its rows: two placements, the bank alt")
	eq(o.craftPlace.rowLabel.text, "Craft or buy", "Craft or buy's placement")
	eq(o.transferPlace.rowLabel.text, "Bank and mail", "the Bank and Mail windows' placement")
	eq(o.transferPlace.text, "Floating", "one floating: both")

	-- 4. one scale for the windows
	local prep = C.frame
	eq(prep:GetScale(), 1.3, "the /prep window at the migrated scale")
	local id
	for k in pairs(ns.RECIPES) do id = k; break end
	ns.CraftUI.Open(id)
	local craft = PreparedCraftOrBuy
	eq(craft:GetScale(), 1.3, "Craft or buy at it")
	C.SetWindowScale(2)
	check(s.windowScale == 1.3, "no bigger than 130%")
	C.SetWindowScale(0.5)
	check(s.windowScale == 0.8 and prep:GetScale() == 0.8 and craft:GetScale() == 0.8, "no smaller than 80%, both at it")
	C.SetWindowScale(1)
	check(s.windowScale == nil and prep:GetScale() == 1 and craft:GetScale() == 1, "100%: nothing saved")
	craft:Hide()

	-- 5. the Bank and Mail windows: one placement, each its own place
	local p = ns.Presets.New("Raid")
	for _, item in ipairs({ MONGOOSE, STEW }) do ns.Presets.AddItem(p, item).want = 10 end
	ns.Presets.Force(p.id)
	-- an older version's mark of a floating window never dragged: no place
	s.transferPos.mail = {}
	MailFrame:Show(); WOW.Fire("MAIL_SHOW"); WOW.Advance(1); U.Open(); WOW.Advance(1)
	local w = PreparedTransfer
	check(w:IsShown() and w.point[2] == MailFrame and w.point[3] == "TOPRIGHT", "the mail's, never dragged: beside the mailbox")
	w.GetLeft, w.GetTop = function() return 500 end, function() return 400 end
	w.scripts.OnDragStart(w); w.scripts.OnDragStop(w)
	check(s.transferPos.mail[1] == 500 and s.transferPos.bank[1] == 300, "dragged: its own place, the bank's kept")
	U.Update()
	check(w.point[2] == UIParent and w.point[4] == 500, "where it was put")
	-- its scale: the windows' one, kept at its own size in the mailbox's window
	C.SetWindowScale(1.2)
	eq(w.scale, ns.Widgets.ScaleIn(MailFrame, 1.2), "the Mail window at the windows' scale")
	-- its lines: the tracker's
	w.gear:Click()
	eq(WOW.MenuValue("Lines while preparing"), "20", "its cog: the tracker's lines")
	eq(WOW.MenuValue("Window scale"), "120%", "and the windows' scale")
	check(WOW.MenuEntry("Lines") == nil or WOW.MenuEntry("Lines").text == "Lines while preparing", "no Lines of its own")
	C.SetWindowScale(nil)
	MailFrame:Hide(); WOW.Fire("MAIL_CLOSED"); WOW.Advance(1)
	BankFrame:Show(); WOW.bankOpen = true; WOW.Fire("BANKFRAME_OPENED"); WOW.Advance(1); U.Open(); WOW.Advance(1)
	check(w:IsShown() and w.point[2] == UIParent and w.point[4] == 300 and w.point[5] == 600, "the bank's: at its place")
	-- docked again from its cog: both, nothing saved
	w.gear:Click(); WOW.MenuClick("Docked")
	check(s.transferPos == nil and w.point[2] == BankFrame, "docked: beside the bank")
	-- a drag of the docked window: both floating, the other beside its own
	w.GetLeft, w.GetTop = function() return 320 end, function() return 640 end
	w.scripts.OnDragStart(w); w.scripts.OnDragStop(w)
	check(s.transferPos.bank[1] == 320 and s.transferPos.mail == nil and not U.Docked(), "dragged: floating, the mail's with no place yet")
	BankFrame:Hide(); WOW.bankOpen = false; WOW.Fire("BANKFRAME_CLOSED"); WOW.Advance(1)

	-- 6. one Lines while preparing: the tracker's cog changes the Bank window's
	look.compact = false; C.LookChanged()
	T.frame.gear:Click()
	WOW.MenuClick("10")
	eq(look.prepLines, 10, "from the tracker's cog")
	C.RefreshSettings()
	eq(o.prepLines.text, "10", "the Settings tab's Lines while preparing")

	-- 7. one lock, in the right-click menu as a list and compact
	T.OpenMenu(T.frame.gear)
	check(WOW.MenuEntry("Lock tracker").isSelected(), "a list: Lock tracker, locked")
	look.compact = true; C.LookChanged()
	T.RightClick()
	check(WOW.MenuEntry("Lock tracker").isSelected(), "compact: the same Lock tracker, locked")
	WOW.MenuClick("Lock tracker")
	check(not s.trackerLocked and T.frame.mover:IsShown(), "unlocked from there: the icons' overlay")
	check(not chatContains("error in"), "no error")
end
