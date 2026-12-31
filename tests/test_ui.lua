-- Tracker panel and configuration window, driven through the mock.
local MONGOOSE, SQUID = 13452, 13928

function SETUP()
	WOW.items[MONGOOSE] = { name = "Elixir of the Mongoose" }
	WOW.state.bags[MONGOOSE] = 0
end

function RUN()
	login()
	ShConsums.Look().onlyDue = false -- every line (the default shows only what needs a refresh)
	local ns = ShConsums
	local tracker = ShConsumsTracker
	check(tracker ~= nil, "tracker created")
	ns.settings.rebuffPlacement = "free" -- this test starts with the button free
	ns.TrackerUI.Place(); ns.Rebuff.Place()
	eq(tracker:GetParent(), UIParent, "floating")

	-- a new install: hidden without a preset (a welcome window instead)
	ns.TrackerUI.Refresh()
	check(not tracker:IsShown(), "new install: no tracker without a preset")
	-- the tracker's line still opens the window when shown without a preset
	-- (unlocked to be moved)
	ns.TrackerUI.SetLocked(false)
	ns.TrackerUI.Refresh()
	local first = tracker.rows[1]
	check(first.empty == "setup" and first.name.text:find("click to set one up"), "new install: the tracker says to set up")
	first:Click()
	check(ShConsumsConfig and ShConsumsConfig:IsShown(), "its line opens the window")
	ShConsumsConfig:Hide()

	-- config window
	ns.Commands.Run("")
	local f = ShConsumsConfig
	check(f:IsShown(), "/shc opens the editor")
	check(f.none:IsShown(), "no preset yet")
	check(#f.welcome.sims == #ns.Presets.WowSimsForClass() and #f.welcome.sims > 0, "welcome: a start per WoWSims setup")
	f.welcome.sims[1]:Click()
	local started = ns.Presets.Mine()[1]
	check(started and #started.items > 0 and ns.ConfigUI.selected == started.id, "started from WoWSims: " .. tostring(started and started.name))
	ns.Presets.Delete(started.id)
	ns.ConfigUI.selected = nil
	ns.ConfigUI.Refresh()
	check(f.none:IsShown(), "no preset again")
	f.new:Click()
	-- the first preset asks where it turns on (test_ask.lua): left for later
	if f.ask and f.ask:IsShown() then f.ask.scripts.OnKeyDown(f.ask, "ESCAPE"); ns.ConfigUI.Refresh() end
	local p = ns.Presets.Mine()[1]
	check(p ~= nil and ns.ConfigUI.selected == p.id, "New selects the preset")
	check(not f.none:IsShown(), "editor shown")

	eq(f.hTitle.text, "New preset", "header shows the preset")
	-- WoWSims: in New preset (a new one), and Add consumable > From WoWSims (into this one)
	check(f.wowsims == nil, "no From WoWSims button in the editor")
	f.presetBtn:Click()
	eq(WOW.MenuEntry(ns.ConfigUI.SimLabel(ns.Presets.WowSimsForClass()[1])).parent, "New preset", "WoWSims starts under New preset")
	f.add:Click()
	check(WOW.MenuEntry("Add what WoWSims sets up for").parent == "From WoWSims", "From WoWSims in Add consumable")
	-- what sets the hunter's setups apart: their weapon oil or stone
	local hunter = {}
	for _, sim in ipairs(ns.WOWSIMS_PRESETS) do if sim.cls == 3 then hunter[#hunter + 1] = sim end end
	eq(table.concat(ns.ConfigUI.SimOwnItems(hunter[1], hunter), ", "), ns.Catalog.Name(274274) .. ", " .. ns.Catalog.Name(20747), "the ranged builds: their flask and their mana oil")
	eq(#ns.ConfigUI.SimOwnItems(hunter[2], hunter), 2, "Survival melee: its stone and the off hand's")

	-- rename from the right-click menu (the dialog is accepted as is in the tests)
	local renamePrompt = nil
	ns.Widgets.Prompt = function(text, default, onAccept) renamePrompt = text; onAccept("Raid feral") end
	-- a new preset: Off until told where (the activation asks)
	check(not f.new:IsShown() and f.mode:IsShown() and f.mode.value == "off" and p.unset, "preset card: a new preset is Off")
	f.presetBtn:Click()
	WOW.MenuClick("Rename")
	eq(p.name, "Raid feral", "renamed")
	WOW.Advance(1)
	eq(f.hTitle.text, "Raid feral", "header follows")

	-- activation: one menu with a submenu per condition
	check(f.activation.text:find("choose where") and f.activation.pulse, "activation: asks where, pulsing")
	f.activation:Click()
	check(WOW.MenuEntry("Here: Solo, Open world") ~= nil, "the menu says where the character is")
	check(WOW.MenuEntry("conditions match here") ~= nil, "and that this preset matches")
	local marked
	for _, e in ipairs(WOW.lastMenu.entries) do
		if e.parent == "Instance type" and type(e.text) == "string" and e.text:find("Open world") then marked = e.text:find("%(here%)") end
	end
	check(marked, "the current value marked in its submenu")
	eq(WOW.MenuEntry("Raid instance").parent, "Instance type", "instance submenu")
	WOW.MenuClick("Raid instance")
	check(p.cond.instance and p.cond.instance.raid, "instance condition set")
	check(p.auto and not p.unset, "the first condition turns it to Auto")
	f.activation:Click()
	WOW.MenuClick("20 players")
	check(p.cond.size and p.cond.size[20], "size condition set")
	check(WOW.MenuEntry("Here: Searing Gorge") ~= nil, "places submenu offers here")
	WOW.Advance(1)
	check(f.activation.text:find("Raid instance") and f.activation.text:find("20 players"), "summary: " .. tostring(f.activation.text))
	eq(f.statePill.text.text, "Not here", "state: not matching here")

	-- picker
	f.add:Click()
	check(WOW.MenuEntry("For: Physical damage, Tank") ~= nil, "picker shows the roles")
	check(WOW.MenuEntry("Brilliant Wizard Oil") == nil, "caster oil not offered")
	local header = WOW.MenuEntry("Critical Strike")
	check(header and header.kind == "title" and header.parent:find("^Elixirs"), "elixirs split by stat headers")
	eq(WOW.MenuEntry("Elixir of the Mongoose").parent, header.parent, "elixir right under the kind")
	check(WOW.MenuEntry("Elixir of Minor Agility") == nil, "lower ranks hidden")
	local menus = WOW.menuCount or 0
	WOW.MenuClick("Show lower ranks")
	WOW.Advance(0.1)
	check(WOW.MenuEntry("Elixir of Minor Agility") ~= nil, "menu rebuilt with the lower ranks")
	WOW.MenuClick("Show lower ranks")
	WOW.Advance(0.1)
	check(WOW.MenuEntry("Elixir of Minor Agility") == nil, "menu rebuilt without them")
	WOW.MenuClick("Elixir of the Mongoose")
	eq(#p.items, 1, "item added from the picker")
	f.add:Click()
	WOW.MenuClick("Grilled Squid")
	WOW.Advance(1)
	local row = ns.ConfigUI.itemRows[1]
	check(row:IsShown() and row.name.text == "Elixir of the Mongoose", "item row")
	row.want:SetText("4")
	row.want.scripts.OnEnterPressed(row.want)
	eq(p.items[1].want, 4, "carry count saved")
	WOW.Advance(1)

	-- an item turned off stays in the list but is ignored
	row.hover.scripts.OnMouseUp(row.hover, "RightButton")
	check(WOW.MenuEntry("Move to top") and WOW.MenuEntry("Link in chat"), "right-click menu")
	local handled
	IsModifiedClick = function() return WOW.shift end
	HandleModifiedItemClick = function(link) handled = link; return true end
	ns.ConfigUI.ItemLink = function(id) return "|Hitem:" .. id .. "|h[x]|h" end
	WOW.shift = true; row.hover.scripts.OnMouseUp(row.hover, "LeftButton"); WOW.shift = false
	eq(handled, "|Hitem:" .. p.items[1].id .. "|h[x]|h", "shift-click: the game's modified click with the link")
	row.hover.scripts.OnMouseUp(row.hover, "RightButton")
	-- alternatives in the menu: replace keeps the place and the count
	local first = p.items[1]
	local alts = ns.Catalog.Alternatives(first.id, { [first.id] = true }, 3)
	check(#alts >= 1 and #alts <= 2 and #alts[1].items <= 3, "alternatives: up to 3 per section, 2 sections")
	local altId = alts[1].items[1].id
	local wantBefore = first.want
	ns.ConfigUI.ReplaceItem(p, 1, altId)
	check(p.items[1].id == altId and p.items[1].want == wantBefore, "replaced in place, count kept")
	ns.ConfigUI.ReplaceItem(p, 1, first.id == altId and first.id or MONGOOSE)
	row.hover.scripts.OnMouseUp(row.hover, "RightButton")
	check(WOW.MenuEntry("Replace with"), "Replace with in the menu")
	-- Add similar: the same ones, added just under the line
	local similar, replacing, count, second = {}, 0, #p.items, p.items[2]
	for _, e in ipairs(WOW.lastMenu.entries) do
		if e.parent == "Add similar" and e.kind == "button" then similar[#similar + 1] = e end
		if e.parent == "Replace with" and e.kind == "button" then replacing = replacing + 1 end
	end
	check(#similar > 0 and #similar == replacing, "Add similar offers the same ones")
	local pick
	for _, e in ipairs(similar) do if not pick and not e.text:find("in this preset", 1, true) then pick = e end end
	local firstId = p.items[1].id
	pick.setSelected()
	eq(#p.items, count + 1, "one more")
	check(p.items[1].id == firstId and pick.text:find(ns.Catalog.Name(p.items[2].id), 1, true) and p.items[3] == second, "just under it, the others after")
	check(p.items[2].want and p.items[2].want > 0, "with its count")
	ns.Presets.RemoveItem(p, 2)
	local copied
	local realCopyBox = ns.Widgets.CopyBox
	ns.Widgets.CopyBox = function(_, value) copied = value end
	WOW.MenuClick("Wowhead link")
	eq(copied, "https://www.wowhead.com/forever/item=" .. p.items[1].id, "wowhead link to copy")
	ns.Widgets.CopyBox = realCopyBox
	row.hover.scripts.OnMouseUp(row.hover, "RightButton")
	WOW.MenuClick("Enabled")
	check(p.items[1].off, "item turned off")
	WOW.Advance(1)
	check(row.info.text:find("disabled"), "row shows it")
	eq(#ns.Tracker.Rows(p), 1, "not tracked")
	row.hover.scripts.OnMouseUp(row.hover, "RightButton")
	WOW.MenuClick("Enabled")
	check(not p.items[1].off, "turned back on")

	-- an item dragged from the bags onto the list
	WOW.cursorItem = 13928 + 0
	WOW.cursorItem = 12451 -- Juju Power
	f.drop.scripts.OnReceiveDrag(f.drop)
	eq(p.items[3].id, 12451, "item dropped on the list")
	check(WOW.cursorItem == nil, "cursor cleared")
	WOW.cursorItem = 12460 -- Juju Might, dropped on the drop zone
	ns.ConfigUI.UpdateDropZone()
	check(f.dropZone:IsShown() and f.dropZone.text.text:find("Drop to add"), "item on the cursor: the drop zone shows")
	f.dropZone.scripts.OnReceiveDrag(f.dropZone)
	eq(p.items[4].id, 12460, "item dropped on the zone")
	ns.ConfigUI.UpdateDropZone()
	check(not f.dropZone:IsShown(), "cursor empty: the drop zone hides")
	check(f.itemHint:IsShown(), "item box hint while empty")
	ns.Presets.RemoveItem(p, 4); ns.Presets.RemoveItem(p, 3)

	-- picker entries carry the icon, not the stats
	f.add:Click()
	local entry = WOW.MenuEntry("Elixir of the Grizzly")
	check(entry.text:find("|T") and not entry.text:find("Strength"), "picker text: icon and name")

	-- typed item id
	f.itemBox:SetText("|cffffffff|Hitem:777777::::|h[Thing]|h|r")
	f.itemAdd:Click()
	eq(p.items[3].id, 777777, "item added from a link")

	-- force from the header
	f.mode.forced:Click()
	local active, how = ns.Presets.Active()
	check(active == p and how == "forced", "forced from the header")
	WOW.Advance(1)
	check(f.mode.value == "forced" and f.statePill.text.text == "Always", "mode and state show it")
	ns.TrackerUI.Refresh()
	eq(tracker.title.text, "Raid feral", "tracker title")
	local unknown
	for _, row in ipairs(ns.TrackerUI.rows) do if row:IsShown() and row.data and row.data.id == 777777 then unknown = row end end
	check(not unknown, "an item without a known buff: not on the tracker")
	local out
	for _, row in ipairs(ns.TrackerUI.rows) do if row:IsShown() and row.data and row.data.out then out = row end end
	check(out and out.data.ids[1] == p.items[1].id and out.name.text:find("out of stock"), "missing, none in the bags: in the out of stock line")
	check(not tracker.footer:IsShown(), "no Prepare button outside a capital")
	WOW.maps[1453] = { "Stormwind City", 3, 1415 }
	WOW.GoTo(1453)
	ns.TrackerUI.Refresh()
	check(tracker.footer:IsShown() and tracker.prepBtn:IsShown() and tracker.prepBtn.text:find("Prepare$"), "the Prepare button in Stormwind")
	-- a click on it prepares the active preset, a click on it again stops
	eq(ns.TrackerUI.footerAction, "prepare", "the button prepares")
	tracker.prepBtn:Click()
	WOW.Advance(0.01)
	check(ns.char.preparing == ns.Presets.Active().id and ns.TrackerUI.footerAction == "stop", "preparing from the bottom line")
	check(tracker.prepBtn.text:find("Stop preparing"), "it became Stop preparing")
	tracker.prepBtn:Click()
	WOW.Advance(0.01)
	check(ns.char.preparing == nil and ns.TrackerUI.footerAction == "prepare", "stopped at the same place")
	WOW.GoTo(1427)

	WOW.state.auras[ns.Catalog.Get(p.items[1].id).b] = { expirationTime = WOW.now + 600 } -- the first line's own buff
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1.5)
	local r1
	for _, row in ipairs(ns.TrackerUI.rows) do if row:IsShown() and row.data and row.data.id == p.items[1].id then r1 = row end end
	check(r1 and r1.right.text:find("9:5%d"), "time left shown: " .. tostring(r1 and r1.right.text))

	-- auto checkbox in the header
	f.mode.off:Click()
	check(p.auto == false and ns.char.forced == nil, "Off: not automatic, no longer forced")
	WOW.Advance(1)
	eq(f.statePill.text.text, "Never", "state: off")
	f.mode.auto:Click()
	check(p.auto == true, "Auto again")

	-- the preset's icon: its first consumable's, or one chosen
	eq(f.presetIcon.icon.texture, ns.ConfigUI.PresetIcon(p), "icon shown")
	check(p.icon == nil, "automatic icon by default")
	f.presetIcon:Click()
	WOW.MenuClick("Raid")
	eq(p.icon, "Interface\\Icons\\INV_Misc_Head_Dragon_01", "icon chosen")
	WOW.Advance(1)
	eq(f.presetIcon.icon.texture, p.icon, "shown in the card")

	-- the line under the mouse is highlighted
	local row1 = ns.ConfigUI.itemRows[1]
	f.scroll.IsMouseOver = function() return true end
	for _, r in ipairs(ns.ConfigUI.itemRows) do r.IsMouseOver = function() return r == row1 end end
	f.content.scripts.OnUpdate(f.content, 0)
	check(row1.highlight:IsShown() and not ns.ConfigUI.itemRows[2].highlight:IsShown(), "hovered line highlighted")
	f.scroll.IsMouseOver = function() return false end
	f.content.scripts.OnUpdate(f.content, 0)
	check(not row1.highlight:IsShown(), "no highlight once the mouse leaves the list")

	-- smooth wheel scrolling: a short step, eased
	f.scroll.vrange = 300
	f.scroll.scripts.OnMouseWheel(f.scroll, -1)
	eq(f.scroll.scrollTarget, 45, "one notch: a line and a half")
	f.scroll.scripts.OnMouseWheel(f.scroll, -1)
	eq(f.scroll.scrollTarget, 90, "notches add up while easing")
	f.scroll.scripts.OnUpdate(f.scroll, 0.016)
	check(f.scroll.vscroll > 0 and f.scroll.vscroll < 90, "eased: part of the way")
	for _ = 1, 100 do if f.scroll.scripts.OnUpdate then f.scroll.scripts.OnUpdate(f.scroll, 0.016) end end
	eq(f.scroll.vscroll, 90, "arrives")
	check(f.scroll.scripts.OnUpdate == nil, "stops updating once there")
	f.scroll.scripts.OnMouseWheel(f.scroll, 5)
	eq(f.scroll.scrollTarget, 0, "never above the top")

	-- drag a line onto another to move it
	local firstId, secondId = p.items[1].id, p.items[2].id
	local rowsUI = ns.ConfigUI.itemRows
	f.scroll.IsMouseOver = function() return true end
	for _, r in ipairs(rowsUI) do r.IsMouseOver = function() return false end end
	rowsUI[1].hover.scripts.OnDragStart(rowsUI[1].hover)
	rowsUI[2].IsMouseOver = function() return true end
	f.content.scripts.OnUpdate(f.content, 0)
	check(f.itemDropLine:IsShown() and f.itemDropLine.point[1]:find("^BOTTOM"), "drop line under the target")
	rowsUI[1].hover.scripts.OnDragStop(rowsUI[1].hover)
	check(p.items[1].id == secondId and p.items[2].id == firstId, "moved down")
	WOW.Advance(1)
	for _, r in ipairs(rowsUI) do r.IsMouseOver = function() return false end end
	f.scroll.IsMouseOver = function() return false end

	-- right-click: move to the bottom
	for _, it in ipairs(p.items) do WOW.items[it.id] = WOW.items[it.id] or { name = "x" }; WOW.items[it.id].stack = 20 end
	row1.hover.scripts.OnMouseUp(row1.hover, "RightButton")
	check(not WOW.MenuEntry("Keep in bags"), "the count is on the line, not in the menu")
	-- the order in a group of its own, icons before it
	local list, at = WOW.lastMenu.entries
	for i, e in ipairs(list) do if e.text and e.text:find("Move to top", 1, true) then at = i end end
	check(list[at - 1].kind == "divider" and list[at + 1].text:find("Move to bottom", 1, true) and list[at + 2].kind == "divider",
		"moves between two dividers")
	check(list[at].text:find("^|T") and list[at + 1].text:find("^|T"), "an arrow before each")
	local movedId = p.items[1].id
	row1.hover.scripts.OnMouseUp(row1.hover, "RightButton")
	WOW.MenuClick("Move to bottom")
	eq(p.items[#p.items].id, movedId, "moved to the bottom")
	WOW.Advance(1)

	-- keep in bags: -/+ by stack, Shift by one
	local e1 = p.items[1]
	WOW.items[e1.id] = WOW.items[e1.id] or { name = "x" }
	WOW.items[e1.id].stack = 20
	e1.want = 20
	row1.plus:Click()
	eq(e1.want, 40, "+ : a stack more")
	WOW.shift = true; row1.minus:Click(); WOW.shift = false
	eq(e1.want, 39, "Shift - : one less")
	row1.minus:Click()
	eq(e1.want, 20, "- : down to the stack below")
	eq(ns.ConfigUI.StepWant(0, 20, -1), 0, "never below zero")
	check(row1.wantLabel == nil and f.keepHeader == nil, "no label per line, no column header (the tooltip says it)")

	-- presets menu actions: duplicate
	f.presetBtn:Click()
	WOW.MenuClick("Duplicate")
	local mine = ns.Presets.Mine()
	eq(#mine, 2, "duplicated")
	eq(mine[1].name, "Raid feral (copy)", "copy first")
	eq(#mine[1].items, #p.items, "copy has the items")
	WOW.Advance(1)

	-- the copy is selected; move the original back above it
	f.presetBtn:Click()
	check(WOW.MenuEntry("Raid feral   ") ~= nil and WOW.MenuEntry("Raid feral (copy)") ~= nil, "both presets in the menu")
	WOW.MenuClick("Raid feral   ")
	eq(ns.ConfigUI.selected, p.id, "switched from the menu")
	f.presetBtn:Click()
	WOW.MenuClick("Move up")
	eq(ns.Presets.Mine()[1], p, "reordered from the menu")

	-- options tab
	f.tabs[3]:Click()
	check(f.settingsPage:IsShown() and not f.presetsPage:IsShown(), "settings tab")
	local o = ns.ConfigUI.options
	check(o.placement == nil and o.side == nil, "no placement for the tracker: always floating")
	eq(o.roles.text, "My talents", "roles from talents")
	o.roles:Click()
	WOW.MenuClick("Caster damage")
	check(ns.char.roles and ns.char.roles.C and not ns.char.roles.P and not ns.char.roles.T, "from my talents: only the role clicked")
	eq(o.roles.text, "Caster damage", "roles shown")
	local function ClickRole(label)
		o.roles:Click()
		for _, e in ipairs(WOW.lastMenu.entries) do
			if e.kind == "checkbox" and e.text == label then return e.setSelected(e.data) end
		end
	end
	ClickRole("Tank")
	check(ns.char.roles.C and ns.char.roles.T, "then roles add up")
	ClickRole("Tank")
	check(ns.char.roles.C and not ns.char.roles.T, "and untick")
	eq(o.warn.text, "5 min per hour of buff", "the rebuff threshold: 5 min by default")
	o.warn:Click()
	WOW.MenuClick("10 min per hour of buff")
	eq(ns.settings.refreshShare, 6, "refresh share")
	eq(o.warn.text, "10 min per hour of buff", "refresh share shown")
	o.showAll:SetChecked(true); o.showAll:Click()
	check(not o.lower.enabled, "lower ranks greyed under show all")
	check(o.bindKey.text:find("Not bound"), "key binding shown")
	f.tabs[1]:Click()

	-- delete from the presets menu
	WOW.Advance(1)
	f.presetBtn:Click()
	WOW.MenuClick("Delete")
	f.presetBtn:Click()
	WOW.MenuClick("Delete")
	eq(#ns.Presets.Mine(), 0, "deleted")
	WOW.Advance(1)
	check(f.none:IsShown(), "empty again")

	-- the copy dialog closes itself on Ctrl+C
	StaticPopupDialogs = {}
	local popup = CreateFrame("Frame")
	popup.editBox = CreateFrame("EditBox", nil, popup)
	function popup.editBox:HighlightText() end
	function popup.editBox:SetFocus() end
	StaticPopup_Show = function(name, _, _, data)
		popup.data = data
		popup:Show()
		StaticPopupDialogs[name].OnShow(popup, data)
	end
	popup:SetScript("OnHide", function(self) StaticPopupDialogs.SHCONSUMS_COPY.OnHide(self) end)
	ns.Widgets.CopyBox("Thing on Wowhead", "https://example/item=1")
	eq(popup.editBox.text, "https://example/item=1", "link in the box")
	popup.editBox.scripts.OnKeyDown(popup.editBox, "C")
	WOW.Advance(0.1)
	check(popup:IsShown(), "C alone: stays open")
	WOW.ctrl = true
	popup.editBox.scripts.OnKeyDown(popup.editBox, "C")
	WOW.ctrl = false
	WOW.Advance(0.1)
	check(not popup:IsShown() and popup.editBox.shcCopyPopup == nil, "Ctrl+C: closed")
	StaticPopup_Show, StaticPopupDialogs = nil, nil
end

-- the window's size slider (title bar)
local baseRun = RUN
function RUN()
	baseRun()
	local ns = ShConsums
	ns.Commands.Run("")
	local f = ShConsumsConfig
	check(f.sizeSlider ~= nil, "a size slider in the title bar")
	f.sizeSlider.plus:Click()
	check(math.abs((ns.settings.windowScale or 0) - 1.05) < 0.001 and math.abs(f:GetScale() - 1.05) < 0.001, "bigger by a step")
	for _ = 1, 20 do f.sizeSlider.plus:Click() end
	check(math.abs(ns.settings.windowScale - 1.3) < 0.001, "no bigger than 130%")
	for _ = 1, 30 do f.sizeSlider.minus:Click() end
	check(math.abs(ns.settings.windowScale - 0.8) < 0.001, "no smaller than 80%")
	for _ = 1, 4 do f.sizeSlider.plus:Click() end
	check(ns.settings.windowScale == nil and math.abs(f:GetScale() - 1) < 0.001, "back to 100%: the default")
	-- dragged: the window keeps its size until the release
	local slider = f.sizeSlider.slider
	slider.scripts.OnMouseDown(slider)
	slider:SetValue(1.2)
	check(math.abs(f:GetScale() - 1) < 0.001 and f.sizeSlider.value.text == "120%", "while dragging: only the value moves")
	slider.scripts.OnMouseUp(slider)
	check(math.abs(f:GetScale() - 1.2) < 0.001 and math.abs(ns.settings.windowScale - 1.2) < 0.001, "resized on release")
end
