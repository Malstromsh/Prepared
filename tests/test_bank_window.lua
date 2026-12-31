-- The Bank / Mail window: which preset, its lines, its three buttons, when it opens
-- and where it sits (TransferUI.lua).

-- the Settings entry, its cog aside
local function IsSettings(e) return e.text ~= nil and e.text:gsub("^|T.-|t ", "") == "Settings" end
local MONGOOSE, TITANS, JUJU = 13452, 13510, 12451

function SETUP()
	WOW.UseBags({ [0] = 8, [1] = 8, [-1] = 8 })
	WOW.items[MONGOOSE] = { name = "Elixir of the Mongoose", stack = 20 }
	WOW.items[TITANS] = { name = "Flask of the Titans", stack = 5 }
	SendMailNameEditBox = CreateFrame("EditBox", "SendMailNameEditBox")
	SendMailSubjectEditBox = CreateFrame("EditBox", "SendMailSubjectEditBox")
end

function RUN()
	BankFrame, MailFrame = CreateFrame("Frame", "BankFrame"), CreateFrame("Frame", "MailFrame")
	login(); WOW.Advance(4)
	local ns = ShConsums
	local P, U, S, t = ns.Presets, ns.TransferUI, WOW.slots, ShConsumsTracker
	ns.TrackerUI.Place()
	local raid = { instance = { raid = true } } -- not active in town
	local a, b = P.New("Raid"), P.New("Week 1")
	for _, p in ipairs({ a, b }) do p.cond = raid end
	P.AddItem(a, MONGOOSE).want = 20
	P.AddItem(b, TITANS).want = 2
	P.Changed()
	local function Set(bags, bank, inbox)
		for _, bag in ipairs({ 0, 1, -1 }) do for i = 1, 8 do S[bag][i] = nil end end
		for i, s in pairs(bags or {}) do S[0][i] = s end
		for i, s in pairs(bank or {}) do S[-1][i] = s end
		WOW.inbox, WOW.chat, WOW.moves, WOW.sendMail = inbox or {}, {}, 0, {}
		WOW.Fire("BAG_UPDATE_DELAYED"); WOW.Fire("MAIL_INBOX_UPDATE"); WOW.Advance(1)
	end
	local function Shown() return U.frame ~= nil and U.frame:IsVisible() end
	local function Line(id) for _, r in ipairs(U.frame.rows) do if r:IsShown() and r.data and r.data.id == id then return r end end end
	local function Tip(w)
		local lines, add, set = {}, GameTooltip.AddLine, GameTooltip.SetText
		GameTooltip.AddLine = function(_, l) lines[#lines + 1] = l end
		GameTooltip.SetText = function(_, l) lines[#lines + 1] = l end
		w.scripts.OnEnter(w); w.scripts.OnLeave(w)
		GameTooltip.AddLine, GameTooltip.SetText = add, set
		return table.concat(lines, " / ")
	end
	local function Visit(open) WOW.Bank(open) end

	-- nothing to do with any preset: minimized, an icon; /prep bank expands it
	Set(); Visit(true)
	check(not Shown() and U.tab and U.tab:IsVisible(), "nothing to do: minimized with the bank")
	check(ns.settings.transferMin == nil, "nothing saved")
	ns.Commands.Run("bank"); WOW.Advance(0.1)
	check(Shown(), "/prep bank")
	check(ns.settings.transferMin == nil, "for this visit only")
	local f = U.frame
	check(not f.close:IsShown() and f.min.point[1] == "TOPRIGHT" and f.gear.point[2] == f.min, "no cross: the dash in its place, the cog beside")
	local function Buttons()
		local out = {}
		for _, x in ipairs({ f.take, f.extra, f.all }) do if x:IsShown() then out[#out + 1] = x.text end end
		return table.concat(out, ", ")
	end
	local function Title() -- what is not listed
		local said, add = "", GameTooltip.AddLine
		GameTooltip.AddLine = function(_, l) said = l end
		f.titleHit.scripts.OnEnter(f.titleHit); f.titleHit.scripts.OnLeave(f.titleHit)
		GameTooltip.AddLine = add
		return said
	end
	local function Else() return f.elsewhere:IsShown() and (f.elsewhere.text.text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) or "" end
	check(Buttons() == "" and not f.empty:IsShown(), "no button for the bank")
	local missing = f.preset.text == "Raid" and 20 or 2
	eq(Else(), "Elsewhere: to buy " .. missing, "where what is missing is, alone")
	check(f.prepare:IsShown() and f.prepare.text:find("Prepare$"), "not preparing: Prepare")
	check(not f.sub:IsShown() and not f.bar:IsShown(), "no line under the title, no bar")
	local low = f:GetHeight()
	Visit(false); check(not Shown(), "closed with the bank")
	ns.Commands.Run("mail"); check(chatContains("open the bank or the mailbox first") and not Shown(), "neither open: said")

	-- back from a raid, none active: the first preset with something
	Set({ { TITANS, 1 } }); Visit(true)
	check(Shown() and f.preset.text == "Week 1" and f.name.text == "Bank", "opened on the preset with something in the bags")
	check(f:GetParent() == BankFrame and f.point[2] == BankFrame, "beside the bank, in its window")
	check(Buttons() == "Store all" and not Line(TITANS) and not f.empty:IsShown(), "Store all alone, no line: nothing of it to take nor too much")
	eq(Title(), "Not listed: 1 not here", "what is not listed")
	-- another one chosen: seen, kept for this visit, nothing else changed
	f.preset:Click(); WOW.MenuClick("Raid"); WOW.Advance(0.1)
	check(f.preset.text == "Raid" and Buttons() == "", "that one: nothing to do")
	Set({ { TITANS, 2 } }); check(f.preset.text == "Raid", "kept")
	check(P.Preparing() == nil and P.Active() == nil, "neither prepared nor active by it")
	-- the next visit: the one chosen last, when it has something to do here
	Set({ { TITANS, 1 } }, { { TITANS, 1 } }); Visit(false); Visit(true)
	check(Shown() and f.preset.text == "Week 1", "the next visit: Raid has nothing to do here, Week 1 has")
	eq(ns.char.transferPick.id, a.id, "Raid still the one chosen last")
	Set(); Visit(false); Visit(true)
	check(not Shown() and U.tab:IsVisible(), "none has anything: minimized")
	U.SetMinimized("bank", false); WOW.Advance(0.1)
	check(Shown() and f.preset.text == "Raid", "none has anything: the one chosen last")
	Set({ { MONGOOSE, 1 } }); Visit(false); WOW.Mail(true)
	check(Shown() and f.preset.text == "Raid", "at the mailbox too, opened for it")
	WOW.Mail(false)
	-- deleted since: the default one
	ns.char.transferPick.id = 999; Set({ { TITANS, 1 } }); Visit(true)
	check(Shown() and f.preset.text == "Week 1", "no longer there: the first with something to do")
	ns.char.transferPick = nil
	Visit(false)

	-- the active one: opened as without it (test_bank_active.lua), its Store all
	P.Force(a.id)
	Set({ { MONGOOSE, 20 } }); Visit(true)
	check(Shown() and f.preset.text == "Raid" and Buttons() == "Store all", "exact counts: Store all, as not active")
	Set({ { MONGOOSE, 23 } }); check(Shown(), "a surplus: opened")
	eq(f.preset.text, "Raid", "the active preset")
	check(Line(MONGOOSE).count.text == "23/20" and Line(MONGOOSE).move.text:find("ff9933-3", 1, true), "its line: what moves, in orange")
	check(f:GetHeight() > low, "taller by what it shows")
	Visit(false)
	-- the one prepared first
	P.SetPreparing(b.id); Set({ { TITANS, 1 } }, { { TITANS, 5 }, { MONGOOSE, 20 } }); Visit(true)
	check(f.preset.text == "Week 1" and Line(TITANS).count.text == "1/2" and Line(TITANS).move.text:find("66dd66+1", 1, true), "the preset prepared, what to take in green")
	check(Tip(Line(TITANS)):find("In the bank: 5", 1, true), "what the bank has, in the tooltip")
	check(t.point[2] ~= BankFrame and not (t.docked or ns.TrackerUI.docked), "the tracker at its place")
	check(Tip(f.take) == "" and not GameTooltip:IsShown() and f.take.text == "Take what's missing", "its line says what it takes: no tooltip")
	f.take:Click(); WOW.Advance(5)
	eq(WOW.Have(TITANS), 2, "taken")
	check(Shown() and not f.take:IsShown() and not Line(TITANS) and Title():find("1 complete", 1, true), "still open, nothing more to take")
	-- its lines: take, then the surplus
	Set({ { TITANS, 1 } }, { { TITANS, 5 } })
	check(Tip(Line(TITANS)):find("Click: take 1 from bank", 1, true), "a line's click told")
	Line(TITANS):Click(); WOW.Advance(5); eq(WOW.Have(TITANS), 2, "done")
	Set({ { TITANS, 5 } })
	check(Tip(Line(TITANS)):find("Click: store 3 in the bank", 1, true), "a surplus: stored")
	Line(TITANS):Click(); WOW.Advance(5); eq(WOW.Have(TITANS), 2, "done too")
	-- preparing another while it is open: that one
	f.preset:Click(); WOW.MenuClick("Raid"); WOW.Advance(0.1); eq(f.preset.text, "Raid", "chosen")
	P.SetPreparing(a.id); P.SetPreparing(b.id); WOW.Advance(0.1)
	eq(f.preset.text, "Raid", "the same preparation: the choice kept")
	P.SetPreparing(a.id, nil); WOW.Advance(0.1); P.SetPreparing(b.id); WOW.Advance(0.1)
	eq(f.preset.text, "Week 1", "another preparation: its preset")
	ns.char.transferPick = nil

	-- no bag room: greyed, how many slots
	Set(nil, { { TITANS, 5 } })
	for i = 1, 8 do S[0][i] = { 99, 1 }; S[1][i] = { 99, 1 } end
	WOW.Fire("BAG_UPDATE_DELAYED"); WOW.Advance(1)
	check(Tip(f.take):find("1 more free slot", 1, true), "no room: said")
	f.take:Click(); check(WOW.moves == 0 and chatContains("1 more free slot"), "nothing moves, its click says it")
	S[1] = {}
	-- the Cache of Mau'ari: a line with a Juju
	P.AddItem(b, JUJU).want = 5
	Set(nil, { { ns.Catalog.MAUARI_CACHE, 1 } })
	check(Line(ns.Catalog.MAUARI_CACHE) and f.take:IsShown(), "the Cache: a line, taken with the rest")
	Line(ns.Catalog.MAUARI_CACHE):Click(); WOW.Advance(5)
	eq(WOW.Have(ns.Catalog.MAUARI_CACHE), 1, "its click")
	P.RemoveItem(b, 2)

	-- a fight: hidden, back after it
	WOW.state.combat = true; WOW.Fire("PLAYER_REGEN_DISABLED"); check(not Shown(), "a fight: hidden")
	Set({ { TITANS, 5 } }); check(not Shown(), "nothing until its end")
	WOW.state.combat = false; WOW.Fire("PLAYER_REGEN_ENABLED"); WOW.Advance(1); check(Shown(), "back")

	-- dragged: its place kept, for the bank alone; back beside it from the cog
	f.GetLeft, f.GetTop = function() return 300 end, function() return 600 end
	f.scripts.OnDragStart(f); f.point = { "dragged" }
	Set({ { TITANS, 5 } }); eq(f.point[1], "dragged", "the bags change while it is dragged: left alone")
	f.scripts.OnDragStop(f)
	check(f.point[2] == UIParent and f.point[4] == 300 and ns.settings.transferPos.bank, "where it is put")
	eq(f:GetFrameStrata(), f.host:GetFrameStrata(), "floating: the layer of the bank's window, not over the others")
	f.gear:Click()
	local order = {}
	for _, e in ipairs(WOW.lastMenu.entries) do if e.kind == "title" or e.kind == "divider" or IsSettings(e) then order[#order + 1] = e.text and (e.text:gsub("^|T.-|t ", "")) or "-" end end
	eq(table.concat(order, ", "), "Settings, -, Placement, -, -, -", "the cog: the common order (a line before Add a favorite, in Bank alt)")
	check(WOW.MenuEntry("Bank alt: None") and WOW.MenuEntry("Floating").isSelected(), "the cog: the bank alt, the place")
	WOW.MenuClick("Docked"); check(f.point[2] == BankFrame, "beside it again")
	Visit(false)

	-- the mailbox, preparing: beside it, the tracker at its place
	Set({ { TITANS, 1 } }, nil, { { { TITANS, 5 } } }); WOW.Mail(true)
	check(Shown() and f.name.text == "Mail", "the Mail window")
	check(f.point[2] == MailFrame and f:GetParent() == MailFrame and not ns.TrackerUI.docked and t:GetParent() == UIParent, "in its window, the tracker not")
	-- over the window's border, 500 above it on the modern client, and what it shows
	-- later; at its own size
	local function Level() WOW.now = WOW.now + 4; f.scripts.OnUpdate(f, 1); return f:GetFrameLevel() end
	MailFrame:SetFrameLevel(5)
	local border = CreateFrame("Frame", nil, CreateFrame("Frame", nil, MailFrame)); border:SetFrameLevel(590)
	local menu = CreateFrame("Frame", nil, MailFrame); menu:SetFrameStrata("DIALOG"); menu:SetFrameLevel(800)
	eq(Level(), 600, "over its border, not counting another layer"); eq(Level(), 600, "nor itself")
	border:Hide(); eq(Level(), 15, "the border gone")
	MailFrame.GetEffectiveScale, UIParent.GetEffectiveScale = function() return 0.8 end, function() return 0.4 end
	U.Update(); eq(string.format("%.2f", f:GetScale()), "0.50", "its own size, whatever the window's scale")
	-- Stop preparing beside it: its icon drawn, not counted as letters
	f.prepare.GetStringWidth = function(self) return #((self.text or ""):gsub("|T.-|t ?", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) * 6 + 14 end
	MailFrame.GetEffectiveScale, UIParent.GetEffectiveScale = nil, nil; U.Update()
	eq(f.take.text, "Take (4 extra)", "a surplus: in the text, short beside these lines")
	check(Line(TITANS).move.text:find("+5", 1, true) and Tip(Line(TITANS)):find("Attachments taken: 5", 1, true) and Tip(Line(TITANS)):find("In the mail: 5", 1, true), "the line: what comes, its detail")
	check(Tip(f.take) == "" and f.take.text:find("4 extra", 1, true), "the surplus in its text, no tooltip")
	f.take:Click(); WOW.Advance(5); eq(WOW.Have(TITANS), 6, "taken")
	check(f.extra.text == "Send extra" and f.all:IsShown() and not f.all:IsEnabled() and f.prepare.text:find("Stop preparing", 1, true),
		"preparing: the bags are not emptied, Send all greyed; Stop preparing")
	check(not Tip(f.extra):find("Titans", 1, true) and Tip(f.extra):find("You write who", 1, true) and Tip(f.extra):find("click Send", 1, true), "to whom; what, in the summary")
	f.extra:Click(); PreparedSend.attach:Click(); WOW.Advance(5)
	local n4 = 0; for _, x in pairs(WOW.sendMail) do n4 = n4 + x[2] end
	check(#WOW.sent == 0 and n4 == 4, "attached, not sent")
	WOW.sendMail = {}
	-- the tracker: what is too many, told; no action of the bank nor the mail
	local told
	ns.TrackerUI.Refresh()
	for i, r in ipairs(ns.TrackerUI.rows) do if r:IsShown() and r.data and r.data.id == TITANS then
		told = r.sub.text
		check(not ns.RowClicks.Plain(r.data, "LeftButton", false), "a click on its line: nothing")
	end end
	check(told and told:find("+4 extra", 1, true), "its column on the right")
	check(t.prepBtn:IsShown() and t.mailBtn == nil and t.awayBtn == nil, "its footer: Stop preparing")
	-- not preparing: all three, and Prepare
	P.SetPreparing(nil); P.Force(nil); Set({ { TITANS, 1 } })
	check(Shown() and f.point[2] == MailFrame, "still beside the mailbox")
	check(f.all:IsShown() and f.all.text == "Send all" and f.prepare:IsShown(), "Send all there")
	-- elsewhere: by source, what is to get last; each consumable in the tooltip
	ns.char.transferPick = nil
	ns.db.chars["Brioche-Bite"] = { faction = ns.char.faction, realm = "Bite", name = "Brioche", bags = { [TITANS] = 1, [MONGOOSE] = 6 }, bank = {}, mail = {} }
	P.AddItem(b, MONGOOSE).want = 15
	S[-1] = { { MONGOOSE, 4 } }; ns.char.bank = { [MONGOOSE] = 4 }
	Set({ { MONGOOSE, 1 } }, { { MONGOOSE, 4 } }, { { { MONGOOSE, 1 } } })
	if f.preset.text ~= "Week 1" then f.preset:Click(); WOW.MenuClick("Week 1"); WOW.Advance(0.1) end
	eq(Else(), "Elsewhere: Brioche 7, bank 4, to buy 4", "by source, over the consumables")
	check(Line(MONGOOSE).move.text:find("+1", 1, true), "what is here on its line")
	local double, add = {}, GameTooltip.AddDoubleLine
	GameTooltip.AddDoubleLine = function(_, l, x) double[#double + 1] = (l:gsub("|T.-|t ?", "")) .. ": " .. x:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") end
	f.elsewhere.scripts.OnEnter(f.elsewhere)
	GameTooltip.AddDoubleLine = add
	eq(table.concat(double, " / "), "Flask of the Titans: Brioche 1, to buy 1 / Elixir of the Mongoose: bank 4, Brioche 6, to buy 3", "each one")
	-- many: ten lines
	local items, rest = f.elsewhere.items, nil
	f.elsewhere.items, double = {}, {}
	for i = 1, 21 do f.elsewhere.items[i] = items[1] end
	GameTooltip.AddDoubleLine = function(_, l) double[#double + 1] = l end
	rest = Tip(f.elsewhere)
	GameTooltip.AddDoubleLine = add
	check(#double == 9 and rest == "Elsewhere / and 12 more (Shift: all)", "nine, then how many more: " .. #double .. ", " .. rest)
	f.elsewhere.items = items
	-- Prepare: the preset chosen, the tracker then lists it
	f.prepare.scripts.OnEnter(f.prepare); f.prepare:Click(); WOW.Advance(0.1)
	check(P.Preparing() == b and Shown() and f.preset.text == "Week 1", "Prepare: the preset chosen")
	check(f.prepare.text:find("Stop preparing", 1, true) and not (f.all:IsShown() and f.all:IsEnabled()) and f.take:IsShown(), "then Stop preparing, no Send all to click")
	t.prepBtn:Click(); WOW.Advance(0.1)
	check(P.Preparing() == nil and Shown() and f.preset.text == "Week 1", "Stop preparing in the tracker: still that preset")
	P.RemoveItem(b, 2); ns.db.chars["Brioche-Bite"] = nil
	-- cash on delivery, soulbound: greyed, why
	Set({ { TITANS, 1 } }, nil, { { { TITANS, 5 }, cod = 10 } })
	check(not f.take:IsShown() and not Line(TITANS) and Title():find("1 cash on delivery", 1, true), "cash on delivery: not listed, told")
	local tradable = ns.Catalog.Tradable
	ns.Catalog.Tradable = function(id) if id == TITANS then return false, "bop" end return tradable(id) end
	Set({ { TITANS, 5 } }); check(not Shown() or Buttons() == "", "soulbound: nothing to mail")
	ns.Catalog.Tradable = tradable
	WOW.Mail(false); check(not Shown(), "closed with the mailbox")

	-- for another character
	ns.db.chars["Mule-Bite"] = { faction = ns.char.faction, realm = "Bite", name = "Mule", class = "DRUID", classID = 11, bags = {}, bank = {}, mail = {} }
	P.SetPreparing(b.id, "Mule-Bite"); Set({ { TITANS, 5 } }); WOW.Mail(true)
	check(Shown() and f.preset.text == "Week 1 (for Mule)", "for Mule: said")
	check(f.extra.text == "Send to Mule" and f.extra:IsShown() and not f.all:IsShown(), "one button: the mail to it")
	f.extra:Click(); PreparedSend.attach:Click(); WOW.Advance(5)
	check(WOW.sendMail[1][2] == 2 and SendMailNameEditBox:GetText() == "Mule", "what it needs, to it")
	WOW.sendMail = {}; WOW.Mail(false)
	Set({ { TITANS, 5 } }, { { TITANS, 5 } }); Visit(true); ns.Commands.Run("bank"); WOW.Advance(0.1)
	check(not f.extra:IsShown() and not f.all:IsShown(), "at the bank: the counts are Mule's, nothing to store")
	P.SetPreparing(nil); Visit(false)

	-- many consumables: the wheel
	for i = 1, 20 do b.items[i] = { id = 20000 + i, want = 1 } end
	local all20 = {}; for i = 1, 8 do all20[i] = { 20000 + i, 1 } end
	local more = {}; for i = 9, 20 do more[i - 8] = { { 20000 + i, 1 } } end
	ns.Presets.Changed(); Set(nil, nil, more); WOW.Mail(false); for i = 1, 8 do WOW.inbox[#WOW.inbox + 1] = { { 20000 + i, 1 } } end
	b.auto = true; WOW.Mail(true); ns.Commands.Run("bank"); WOW.Advance(0.1)
	if f.preset.text ~= "Week 1" then f.preset:Click(); WOW.MenuClick("Week 1"); WOW.Advance(0.1) end
	local n = 0; for _, r in ipairs(f.rows) do if r:IsShown() then n = n + 1 end end
	check(n == 15 and f.bar:IsShown(), "15 at a time by default, a bar: " .. n)
	-- scrolled: the lines alone drawn again, nothing worked out nor placed
	local worked, shopping, place = 0, P.Shopping, f.SetPoint
	P.Shopping = function(...) worked = worked + 1; return shopping(...) end
	f.SetPoint = function(...) worked = worked + 1; return place(...) end
	for _ = 1, 30 do f.scripts.OnMouseWheel(f, -1) end
	eq(f.rows[1].data.id, 20006, "to the end")
	f.bar.GetTop, f.bar.GetEffectiveScale = function() return 500 end, function() return 1 end
	WOW.cursorY = 500; f.bar.scripts.OnMouseDown(f.bar)
	eq(f.rows[1].data.id, 20001, "a click at the top of the bar")
	WOW.cursorY = 500 - f.bar:GetHeight(); f.bar.scripts.OnUpdate(f.bar)
	eq(f.rows[1].data.id, 20006, "dragged to its end")
	f.bar.scripts.OnMouseUp(f.bar); eq(f.bar.scripts.OnUpdate, nil, "dropped")
	eq(worked, 0, "nothing worked out again")
	P.Shopping, f.SetPoint = shopping, place
	-- as many as set (the tracker's Lines while preparing), from the cog or the
	-- Settings tab; no more than the screen holds
	local function Count() local c = 0; for _, r in ipairs(f.rows) do if r:IsShown() then c = c + 1 end end return c end
	f.gear:Click(); WOW.MenuClick("10"); eq(Count(), 10, "10")
	ns.ConfigUI.OpenSettings()
	local o = ns.ConfigUI.options
	eq(o.prepLines.text, "10", "in the Settings tab too: Lines while preparing")
	o.prepLines:Click(); WOW.MenuClick("20"); check(Count() == 20 and not f.bar:IsShown(), "20: all of them, no bar")
	UIParent.GetHeight = function() return 400 end; U.Update(); eq(Count(), 11, "a short screen: what it holds")
	UIParent.GetHeight = nil
	ns.ConfigUI.ResetSection("tracker"); U.Update()
	check(Count() == 15 and ns.Look().prepLines == 15 and o.prepLines.text == "15", "the tracker's reset: 15")
	ShConsumsConfig:Hide()
	-- an item the game cannot load: no drawing without end
	local drawn, lines = 0, U.Lines
	U.Lines = function(...) drawn = drawn + 1; return lines(...) end
	for _ = 1, 5 do WOW.Fire("GET_ITEM_INFO_RECEIVED", 20001, false); WOW.Fire("GET_ITEM_INFO_RECEIVED", 99999, true); WOW.Advance(0.5) end
	eq(drawn, 0, "not for one it lacks, nor another's")
	WOW.Fire("GET_ITEM_INFO_RECEIVED", 20001, true); WOW.Advance(0.5); eq(drawn, 1, "once for its own")
	U.Lines = lines

	-- the minimap button's menu: while one is open
	local o = LibStub("LibDataBroker-1.1").objects.ShConsums
	WOW.Mail(false); Visit(true); f.min:Click(); check(not Shown(), "minimized"); o.OnClick(nil, "RightButton")
	WOW.MenuClick("Bank window"); WOW.Advance(0.1); check(Shown(), "from the minimap button: expanded")
	Visit(false); o.OnClick(nil, "RightButton"); eq(WOW.MenuEntry("Bank window"), nil, "closed: no entry")
end
