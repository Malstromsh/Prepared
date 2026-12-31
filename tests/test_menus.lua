-- The tracker's cog: its own settings (the Settings tab's words and
-- values), the preset's name: the editor; the Craft or buy window's cog
-- alike, and its section in the Settings tab.

-- the Settings entry, its cog aside
local function IsSettings(e) return e.text ~= nil and e.text:gsub("^|T.-|t ", "") == "Settings" end
function RUN()
	login()
	local ns = ShConsums
	local P = ns.Presets
	local p = P.New("Raid")
	P.AddItem(p, 13452).want = 2
	ns.TrackerUI.Place()
	WOW.Advance(1)
	local t = ShConsumsTracker
	local C = ns.ConfigUI

	-- the cog: a menu, not the editor
	t.gear:Click()
	check(not (C.frame and C.frame:IsShown()), "the cog does not open the editor")
	for _, text in ipairs({ "Lock tracker", "Only show missing buffs", "Compact layout",
		"100%", "Settings" }) do
		check(WOW.MenuEntry(text), "in the tracker's menu: " .. text)
	end
	-- Settings first, a line under it
	local entries = WOW.lastMenu.entries
	check(IsSettings(entries[1]) and entries[2].kind == "divider", "Settings first, then a separator")
	local n = 0
	for _, e in ipairs(entries) do if IsSettings(e) then n = n + 1 end end
	eq(n, 1, "once")
	check(entries[#entries].kind ~= "divider", "no separator left at the end")
	-- short labels, their explanation in a tooltip; the Settings tab's boxes
	-- say the same
	local EXPLAINED = { ["Only show missing buffs"] = "Also those about to fade. Hidden when everything is up.",
		["Compact layout"] = "Icons only; a list while preparing." }
	local function Explained(where, text)
		for _, e in ipairs(WOW.lastMenu.entries) do
			if e.text == text then
				local title, line
				check(e.tooltip, where .. ": a tooltip on " .. text)
				e.tooltip({ SetText = function(_, t) title = t end, AddLine = function(_, t) line = t end })
				eq(title .. ": " .. line, text .. ": " .. EXPLAINED[text], where)
				return
			end
		end
		check(false, where .. ": no entry " .. text)
	end
	for text in pairs(EXPLAINED) do Explained("the cog", text) end
	C.OpenSettings()
	for key, text in pairs({ onlyDue = "Only show missing buffs", compact = "Compact layout" }) do
		local box, line, add = C.options[key], nil, GameTooltip.AddLine
		eq(box.label.text, text, "the Settings tab's box")
		GameTooltip.AddLine = function(_, t) line = t end
		box.scripts.OnEnter(box)
		GameTooltip.AddLine = add
		eq(GameTooltip:GetText() .. ": " .. line, text .. ": " .. EXPLAINED[text], "its tooltip")
		box.scripts.OnLeave(box)
		check(not GameTooltip:IsShown(), "hidden on leave")
	end
	C.options.grow:Click()
	check(not WOW.MenuEntry("Down").tooltip, "Down: obvious, no tooltip")
	C.frame:Hide()
	t.gear:Click()
	WOW.MenuClick("Compact layout")
	eq(ns.Look().compact, true, "compact from the cog")
	t.gear:Click()
	WOW.MenuClick("Compact layout")
	eq(ns.Look().compact, false, "and back")
	t.gear:Click()
	WOW.MenuClick("120%")
	eq(ns.Look().scale, 1.2, "the size, the Settings tab's value")
	eq(t:GetScale(), 1.2, "applied")
	t.gear:Click()
	WOW.MenuClick("Lock tracker")
	eq(ns.settings.trackerLocked, true, "locked from the cog")
	-- a size set by the slider: shown checked among the steps
	ns.Look().scale = 0.95
	t.gear:Click()
	local function Radio(text) for _, r in ipairs(WOW.lastMenu.entries) do if r.kind == "radio" and r.text == text then return r end end end
	local e = Radio("95%")
	check(e and e.isSelected(), "the slider's 95% checked in the menu")
	check(not Radio("100%").isSelected(), "not 100%")
	eq(WOW.MenuValue("Scale"), "95%", "its entry says it")

	-- the preset's name: a click opens the editor, a drag does not
	local hit = t.titleHit
	check(hit ~= nil, "the title is a button")
	check(t.titleArrow and t.titleArrow:IsShown(), "an arrow after the name says so")
	hit.scripts.OnMouseDown(hit)
	hit.scripts.OnDragStart(hit)
	hit.scripts.OnDragStop(hit)
	hit.scripts.OnClick(hit)
	check(not (C.frame and C.frame:IsShown()), "dragged: no editor")
	hit.scripts.OnMouseDown(hit)
	hit.scripts.OnClick(hit)
	check(C.frame and C.frame:IsShown(), "clicked: the editor")
	GameTooltip:Hide()
	hit.scripts.OnEnter(hit)
	check(not GameTooltip:IsShown(), "lit, no tooltip: the arrow says it")
	hit.scripts.OnLeave(hit)
	C.frame:Hide()
	-- preparing another preset: the click shows it selected, not the first
	local other = P.New("Dungeon")
	P.AddItem(other, 13452).want = 1
	C.selected = p.id
	P.SetPreparing(other.id)
	ns.TrackerUI.Refresh(); WOW.Advance(1)
	hit.scripts.OnMouseDown(hit)
	hit.scripts.OnClick(hit)
	check(C.frame:IsShown(), "opened while preparing")
	eq(C.selected, other.id, "the preset prepared selected")
	hit.scripts.OnMouseDown(hit)
	hit.scripts.OnClick(hit)
	check(not C.frame:IsShown(), "a second click closes it")
	P.SetPreparing(nil)
	ns.TrackerUI.Refresh(); WOW.Advance(1)
	-- compact: no title, no button either
	ns.Look().compact = true; ns.TrackerUI.ApplyLook()
	check(not hit:IsShown(), "hidden with the title")
	ns.Look().compact = false; ns.TrackerUI.ApplyLook()

	-- the title opens the Presets tab, whatever tab was last shown
	C.SelectPage(C.PAGE_SETTINGS)
	C.frame:Hide()
	hit.scripts.OnMouseDown(hit)
	hit.scripts.OnClick(hit)
	check(C.frame:IsShown() and C.page == 1, "the Presets tab")
	hit.scripts.OnMouseDown(hit)
	hit.scripts.OnClick(hit)
	check(not C.frame:IsShown(), "clicked again: closed")

	-- Settings: the Settings tab
	t.gear:Click()
	check(WOW.MenuEntry("Settings").text:find("UI-OptionsButton", 1, true), "a cog's Settings: a cog before it")
	WOW.MenuClick("Settings")
	check(C.frame:IsShown() and C.page == C.PAGE_SETTINGS, "the Settings tab")
	local o = C.options
	eq(o.craftPlace:GetText(), "Docked", "Craft or buy in the Settings tab")
	-- its size from the Settings tab and from its cog: one value
	ns.CraftUI.SetScale(1.1)
	eq(ns.settings.craftScale, 1.1, "set")
	ns.CraftUI.SetScale(1)
	eq(ns.settings.craftScale, nil, "100%: nothing saved")
	-- where I drag it, the window never shown: centered until dragged
	ns.CraftUI.SetFree(true)
	check(type(ns.settings.craftPos) == "table", "free")
	eq(o.craftPlace:GetText(), "Floating", "the Settings tab follows")
	ns.CraftUI.SetFree(false)
	eq(ns.settings.craftPos, nil, "under the tracker again")

	-- the Craft or buy window's cog: the same entries
	local id
	for k in pairs(ns.RECIPES) do id = k; break end
	ns.CraftUI.Open(id)
	local f = PreparedCraftOrBuy
	f.gear:Click()
	for _, text in ipairs({ "Docked", "Floating", "120%", "Settings" }) do
		check(WOW.MenuEntry(text), "in its menu: " .. text)
	end
	WOW.MenuClick("Floating")
	check(ns.settings.craftPos ~= nil, "free from its cog")
	f.gear:Click()
	WOW.MenuClick("110%")
	eq(ns.settings.craftScale, 1.1, "its size from its cog")
	eq(o.craftScale.slider and o.craftScale.slider:GetValue() or 1.1, 1.1, "the slider follows")

	-- the cogs' menus: one order, the placement in the same two words
	local s, U, W = ns.settings, ns.TransferUI, ns.Widgets
	local function Plain(text) return text and (text:gsub("^|T.-|t ", "")) end -- without a lock's padlock
	local function Entry(text) for _, e in ipairs(WOW.lastMenu.entries) do if Plain(e.text) == text then return e end end end
	local function Tip(e)
		if not e.tooltip then return nil end
		local said
		e.tooltip({ SetText = function() end, AddLine = function(_, l) said = l end })
		return said
	end
	local function Order()
		local out = {}
		for _, e in ipairs(WOW.lastMenu.entries) do
			if not e.parent and (e.kind == "title" or e.kind == "divider" or IsSettings(e) or Plain(e.text):find("^Lock") or e.text:find("^Hide on")) then
				out[#out + 1] = e.kind == "divider" and "-" or Plain(e.text)
			end
		end
		return table.concat(out, ", ")
	end
	WOW.bankOpen = true; WOW.Fire("BANKFRAME_OPENED"); WOW.Advance(1); U.Open(); WOW.Advance(1)
	s.rebuffPlacement, s.craftPos, s.transferPos = "free", nil, nil
	-- the tracker: always floating, its lock alone in the placement's stead
	t.gear:Click()
	eq(Order(), "Settings, -, Lock tracker, -, Appearance, -, Hide on this character", "the tracker's order: the content, then its Appearance")
	check(not Entry("Docked") and not Entry("Floating"), "the tracker: no placement")
	-- the rebuff button's menu: a right-click on it
	local rb = { Click = function() ShConsumsRebuffButton.scripts.PostClick(ShConsumsRebuffButton, "RightButton", false) end }
	for _, m in ipairs({
		{ rb, "Settings, -, Placement, Lock rebuff button, Appearance", "To the tracker, shown with it." },
		{ f.gear, "Settings, -, Placement, -", "Under the tracker, as wide as it." },
		{ PreparedTransfer.gear, "Settings, -, Placement, -, -", "Beside the bank's window." },
	}) do
		m[1]:Click()
		eq(Order(), m[2], "the common order")
		check(Entry("Docked") and Entry("Floating"), "the same two words")
		eq(Tip(Entry("Docked")), m[3], "what it is docked to")
	end
	-- a lock greyed says why, in the cogs and in the Settings tab
	s.rebuffPlacement = "tracker"; C.RefreshSettings()
	for _, m in ipairs({ { rb, "Lock rebuff button", o.rebuffLock } }) do
		m[1]:Click()
		local e = Entry(m[2])
		check(e.disabled and Tip(e) == "Only when floating", m[2] .. ": greyed, and why")
		local said, add = nil, GameTooltip.AddLine
		GameTooltip.AddLine = function(_, l) said = l end
		m[3].scripts.OnEnter(m[3])
		GameTooltip.AddLine = add
		check(m[3].label.text == m[2] and not m[3]:IsEnabled() and said == "Only when floating", "its box too")
		m[3].scripts.OnLeave(m[3])
	end
	C.RefreshSettings()
	o.lock.scripts.OnEnter(o.lock)
	check(not GameTooltip:IsShown(), "not greyed: no tooltip")
	-- their padlock in the Settings tab: as the box is, pale when greyed
	s.rebuffPlacement, s.trackerLocked, s.rebuffLocked = "free", false, false; C.RefreshSettings()
	for _, box in ipairs({ o.lock, o.rebuffLock }) do
		check(box.padlock.texture:find("unlock$") and box.padlock.alpha == 1 and box.label.point[2] == box.padlock, box.label.text .. ": open, before its label")
		box:SetChecked(true); box:Click()
		check(box:GetChecked() and box.padlock.texture:find("\\lock$"), "locked: closed")
		box:SetChecked(false); box:Click()
		check(box.padlock.texture:find("unlock$"), "unlocked: open")
	end
	check(not s.trackerLocked and not s.rebuffLocked, "both unlocked")
	s.rebuffPlacement = "tracker"; C.RefreshSettings()
	check(not o.compactLock:IsShown(), "a list: no second lock")
	ns.Look().compact = true; C.LookChanged()
	check(o.compactLock:IsShown() and o.compactLock.point[2] == o.compact and o.compactLock.label.text == "Lock icons", "compact: the icons' lock beside its box")
	o.compactLock:SetChecked(true); o.compactLock:Click()
	check(s.compactLocked and not s.trackerLocked and o.compactLock.padlock.texture:find("\\lock$") and not t.mover:IsShown(), "the icons locked")
	check(not o.lock:GetChecked() and o.lock.padlock.texture:find("unlock$"), "the list's lock apart")
	o.lock:SetChecked(true); o.lock:Click()
	check(s.trackerLocked and s.compactLocked and not t.mover:IsShown(), "the list locked: the icons as they were")
	o.lock:SetChecked(false); o.lock:Click()
	o.compactLock:SetChecked(false); o.compactLock:Click()
	check(not s.trackerLocked and not s.compactLocked and t.mover:IsShown(), "both unlocked, each from its box")
	-- the buttons that center it: greyed, and why
	local called, Center = {}, ns.TrackerUI.Center
	ns.TrackerUI.Center = function(vertical) called[#called + 1] = tostring(vertical) end
	o.centerH:Click(); o.centerV:Click()
	eq(table.concat(called, " "), "false true", "one axis each")
	ns.TrackerUI.Center = Center
	local function Greyed()
		if o.centerH:IsEnabled() or o.centerV:IsEnabled() then return nil end
		local said, add = nil, GameTooltip.AddLine
		GameTooltip.AddLine = function(_, l) said = l end
		o.centerV.scripts.OnEnter(o.centerV); o.centerV.scripts.OnLeave(o.centerV)
		GameTooltip.AddLine = add
		return said
	end
	eq(Greyed(), nil, "floating: not greyed")
	WOW.Fire("PLAYER_REGEN_DISABLED"); WOW.state.combat = true
	eq(Greyed(), "Not during a fight", "a fight begins")
	WOW.state.combat = false; WOW.Fire("PLAYER_REGEN_ENABLED"); WOW.Advance(1)
	eq(Greyed(), nil, "over")
	local first = ns.Presets.Mine()[1] or ns.Presets.New("Any")
	ns.Presets.SetPreparing(first.id); WOW.Advance(1)
	eq(Greyed(), "Not while preparing", "preparing")
	ns.Presets.SetPreparing(nil); WOW.Advance(1)
	eq(Greyed(), nil, "stopped")

	-- click through: its box, and the minimap button's menu
	o.clickThrough:SetChecked(true); o.clickThrough:Click()
	check(ns.Look().clickThrough and not o.lock:IsEnabled() and not o.compactLock:IsEnabled(), "click through: the locks greyed")
	ns.Minimap.OnClick(nil, "RightButton")
	check(WOW.MenuEntry("Click through tracker").isSelected() and WOW.MenuEntry("Lock tracker").disabled, "in the minimap button's menu too")
	WOW.MenuClick("Click through tracker")
	WOW.Advance(0.1) -- built again
	check(not ns.Look().clickThrough and not o.clickThrough:GetChecked() and o.lock:IsEnabled(), "turned off from there")
	ns.SetHidden(true); ns.Minimap.OnClick(nil, "RightButton")
	check(WOW.MenuEntry("Click through tracker").disabled, "tracker hidden: greyed")
	ns.SetHidden(false)
	ns.Look().compact, ns.Look().clickThrough = false, true; C.LookChanged()
	check(not o.compactLock:IsEnabled() and o.lock.padlock.alpha == 0.5 and o.rebuffLock.padlock.desaturated, "click through, the button docked: greyed")
	ns.Look().clickThrough = false; C.RefreshSettings()

	-- hidden from the tracker's cog; its tooltip, the minimap button's and the
	-- Settings box: the docked rebuff button goes with it
	local DOCKED = "Docked, the rebuff button hides with it."
	local function AllTip(e)
		local lines = {}
		e.tooltip({ SetText = function(_, l) lines[#lines + 1] = l end, AddLine = function(_, l) lines[#lines + 1] = l end })
		return table.concat(lines, "\n")
	end
	t.gear:Click()
	check(AllTip(WOW.MenuEntry("Hide on this character")):find(DOCKED, 1, true), "the cog's Hide: the docked button too")
	ns.Minimap.OnClick(nil, "RightButton")
	check(AllTip(WOW.MenuEntry("Show tracker")):find(DOCKED, 1, true), "the minimap button's Show tracker too")
	local add, said = GameTooltip.AddLine, {}
	GameTooltip.AddLine = function(self, l, ...) said[#said + 1] = l; return add(self, l, ...) end
	o.trackerShown.scripts.OnEnter(o.trackerShown)
	GameTooltip.AddLine = add
	check(table.concat(said, "\n"):find(DOCKED, 1, true), "the Settings box too")
	t.gear:Click(); WOW.MenuClick("Hide on this character")
	check(ns.TrackerHidden() and not ns.ButtonHidden(), "the tracker hidden")
	ns.Commands.Run("show")
	check(not ns.TrackerHidden(), "back with /prep show")

	-- a box or a choice keeps the menu open; built again when its entries change;
	-- closed with the cog it hangs from
	MenuResponse = { Refresh = "refresh", CloseAll = "close" }
	local opened, Open = {}, W.OpenMenu
	W.OpenMenu = function(owner, ...) opened[#opened + 1] = owner; return Open(owner, ...) end
	local function Pick(text)
		opened = {}
		for _, e in ipairs(WOW.lastMenu.entries) do
			if Plain(e.text) == text and e.setSelected then
				local response = e.setSelected(e.data)
				WOW.Advance(0.1)
				return response, opened[1]
			end
		end
	end
	s.rebuffPlacement, s.trackerLocked = "free", false
	ns.Look().onlyDue, ns.Look().scale = false, 1
	ns.TrackerUI.Place(); ns.TrackerUI.Refresh()
	t.gear:Click()
	for _, text in ipairs({ "110%", "90%", "20" }) do eq(Pick(text), "refresh", text .. ": stays open") end
	eq(ns.Look().scale, 0.9, "each applied")
	-- the padlock, closed or open
	local function Padlock(text) return Entry(text).text:match("Media\\(%a+):") end
	for _, want in ipairs({ "lock", "unlock" }) do
		local response, again = Pick("Lock tracker")
		check(response == "close" and again == t.gear and Padlock("Lock tracker") == want, "the tracker's padlock: " .. want)
	end
	-- the other form moves what the menu hangs from: closed, opened nowhere else
	local response, again = Pick("Compact layout")
	check(response == "close" and again == nil and ns.Look().compact, "compact: closed")
	t.mover:Click()
	response, again = Pick("Compact layout")
	check(response == "close" and again == nil and not ns.Look().compact, "a list: closed")
	t.gear:Click(); Pick("Compact layout"); t.mover:Click()
	response, again = Pick("Lock tracker")
	check(response == "close" and again == nil, "the overlay gone: closed")
	ns.Look().compact = false; ns.TrackerUI.SetLocked(false); ns.TrackerUI.ApplyLook()
	rb:Click()
	eq(Pick("48 px"), "refresh", "the rebuff button's size")
	eq(Padlock("Lock rebuff button"), "unlock", "its padlock open")
	Pick("Lock rebuff button"); eq(Padlock("Lock rebuff button"), "lock", "closed")
	Pick("Lock rebuff button")
	check(not Entry("Show header"), "no header: its menu by a right-click, the overlay moves it")
	check(Tip(Entry("Show upcoming")):find("small icon", 1, true), "upcoming: the small icon in its tooltip")
	local function Under(parent, text) for _, e in ipairs(WOW.lastMenu.entries) do if e.parent == parent and e.text == text then return e end end end
	local side, align = Entry("Side of the tracker"), Entry("Alignment")
	check(WOW.MenuValue("Side of the tracker") == "Below" and WOW.MenuValue("Alignment") == "Auto", "their values")
	check(side and side.disabled and Tip(side) == "Only when docked", "floating: the side greyed, and why")
	check(align and align.disabled and Tip(align) == "Only when docked", "the alignment too")
	response, again = Pick("Docked")
	check(response == "close" and again == nil, "docked: the button moves, its menu closed")
	rb:Click()
	check(not Entry("Side of the tracker").disabled, "docked: its side offered")
	check(not Entry("Alignment").disabled and Under("Alignment", "Right") and not Under("Alignment", "Bottom") and Tip(Under("Alignment", "Auto")), "its alignment too, its tooltip kept")
	response, again = Pick("Left")
	check(response == "close" and again == nil, "a side: the button moves, its menu closed")
	rb:Click()
	check(WOW.MenuValue("Side of the tracker") == "Left" and Under("Alignment", "Bottom") and not Under("Alignment", "Right"), "in the words of the side")
	local bottom = Under("Alignment", "Bottom")
	eq(bottom.setSelected(bottom.data), "refresh", "stays open"); eq(ns.Look().rebuffAlign, "end", "applied")
	rb:Click(); eq(WOW.MenuValue("Alignment"), "Bottom", "its value in the entry once reopened")
	local auto = Under("Alignment", "Auto"); auto.setSelected(auto.data); Pick("Below"); WOW.Advance(0.1)
	rb:Click()
	check(not Entry("Show next consumable") and not Entry("Key only (tracker outline)"), "what shows the next one: in Settings only")
	PreparedTransfer.gear:Click()
	eq(Pick("110%"), "refresh", "the Bank window's")
	response, again = Pick("Floating")
	check(response == "close" and again == nil, "the Bank window floating: its menu closed")
	PreparedTransfer.gear:Click(); Pick("Docked")
	f.gear:Click()
	eq(Pick("120%"), "refresh", "Craft or buy's")
	response, again = Pick("Floating")
	check(response == "close" and again == nil, "Craft or buy floating: its menu closed")
	f.gear:Click(); Pick("Docked")
	ns.Minimap.OnClick(nil, "RightButton")
	check(Pick("Show tracker") == "close" and Entry("Lock tracker").disabled, "the minimap button's: the lock greyed")
	Pick("Show tracker")
	Pick("Lock tracker"); eq(Padlock("Lock tracker"), "lock", "its padlock closed")
	Pick("Lock tracker"); eq(Padlock("Lock tracker"), "unlock", "open")
	check(not Entry("Show next consumable"), "nor in the minimap button's")
	-- the Settings tab's lists close, as the game's
	o.showNext:Click()
	eq(Pick("Button"), nil, "the same choice there")
	o.grow:Click()
	eq(Pick("Down"), nil, "a list of the Settings tab: the game's way")
	W.OpenMenu, MenuResponse = Open, nil

	-- Settings: at its own section, its heading lit
	local function At(gear)
		C.frame:Hide()
		gear:Click()
		for _, e in ipairs(WOW.lastMenu.entries) do if IsSettings(e) then e.setSelected() end end
		WOW.Advance(0.1)
		check(C.frame:IsShown() and C.page == C.PAGE_SETTINGS, "the Settings tab")
		return o.scroll.vscroll, o.glow and o.glow:IsShown() and o.glow.points.TOPLEFT[2]
	end
	ns.Look().compact = false; C.LookChanged()
	local CUT = 4 -- above the heading
	local function Section(gear, key, what)
		local at, lit = At(gear)
		check(at == -o.sections[key].heading.point[5] - CUT and lit == o.sections[key].heading, what .. ": " .. tostring(at))
		return at
	end
	ShConsumsRebuff:Show()
	local rebuffAt = Section(rb, "rebuff", "the rebuff button's")
	check(Section(t.gear, "tracker", "the tracker's") < rebuffAt, "higher")
	check(Section(PreparedTransfer.gear, "transfer", "the Bank window's") > Section(f.gear, "craft", "Craft or buy's"), "the last one")
	ns.Look().compact = true; C.LookChanged()
	local at, lit = At(t.mover)
	local compactTop = o.sections.compact.top
	check(at == compactTop - CUT and lit == o.sections.compact.heading and lit.text == "Compact layout", "compact: at its settings")
	check(at > o.sections.tracker.top and at < rebuffAt, "in the tracker's section")
	check(Section(rb, "rebuff", "the sections moved along") == rebuffAt + o.compactBox.height, "lower by its settings")
	o.scroll.height = o.content.height - 100
	eq(At(PreparedTransfer.gear), 100, "the end of the page: as far as it goes")
	o.scroll.height = nil
	C.frame:Hide(); ns.Minimap.OnClick(nil, "RightButton")
	check(WOW.MenuEntry("Settings").text:find("UI-OptionsButton", 1, true), "the minimap button's Settings: a cog before it")
	WOW.MenuClick("Settings"); WOW.Advance(0.1)
	check(o.scroll.vscroll == 0 and not o.glow:IsShown(), "the minimap button's: the top")
	ns.Look().compact = false; C.LookChanged()

	-- the Bank and the Mail windows' places in the Settings tab, each its own
	eq(o.bankPlace.text .. ", " .. o.mailPlace.text, "Docked, Docked", "docked")
	local w = PreparedTransfer
	w.GetLeft, w.GetTop = function() return 300 end, function() return 600 end
	o.bankPlace:Click(); WOW.MenuClick("Floating")
	check(s.transferPos.bank[1] == 300 and w.point[2] == UIParent and w.point[4] == 300, "the one shown: where it is")
	eq(o.bankPlace.text .. ", " .. o.mailPlace.text, "Floating, Docked", "the bank's alone")
	o.mailPlace:Click(); WOW.MenuClick("Floating")
	check(s.transferPos.mail and s.transferPos.mail[1] == nil, "the other: no place yet")
	WOW.bankOpen = false; WOW.Fire("BANKFRAME_CLOSED"); WOW.Fire("MAIL_SHOW"); WOW.Advance(1); U.Open(); WOW.Advance(1)
	check(w:IsShown() and w.point[1] == "CENTER", "centered until dragged")
	w.gear:Click(); WOW.MenuClick("Docked")
	o.bankPlace:Click(); WOW.MenuClick("Docked")
	check(s.transferPos == nil and o.mailPlace.text == "Docked", "docked again: nothing saved")
end
