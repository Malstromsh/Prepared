-- Appearance: tracker look and filters, rebuff button size, anchor, preview.
local MONGOOSE, STEW, RUM, DENSE = 13452, 250068, 21151, 12643

function SETUP()
	for _, id in ipairs({ MONGOOSE, STEW, RUM, DENSE }) do WOW.state.bags[id] = 5 end
end

function RUN()
	login()
	ShConsums.Look().onlyDue = false -- every line (the default shows only what needs a refresh)
	local ns = ShConsums
	local look = ns.Look()
	eq(look.width, 214, "defaults")
	check(ns.settings.placement == nil and look.side == nil and ns.settings.rebuffPlacement == "tracker", "defaults: always floating, the button with it")
	-- the rest of this test starts with the button free
	ns.settings.rebuffPlacement = "free"
	ns.TrackerUI.Place(); ns.Rebuff.Place()
	local p = ns.Presets.New("Raid")
	for _, id in ipairs({ MONGOOSE, RUM, STEW, DENSE }) do ns.Presets.AddItem(p, id) end
	ns.Presets.Force(p.id)
	local tracker = ShConsumsTracker

	-- width and scale
	look.width, look.scale = 250, 1.1
	ns.TrackerUI.ApplyLook()
	eq(tracker:GetWidth(), 250, "tracker width")
	eq(tracker.scale, 1.1, "tracker scale")
	eq(ns.TrackerUI.rows[1]:GetWidth(), 230, "rows follow the width")

	eq(tracker:GetParent(), UIParent, "floating, on its own")

	-- only what needs a refresh
	WOW.state.auras[17538] = { expirationTime = WOW.now + 3600, duration = 3600 }
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	look.onlyDue = true
	ns.TrackerUI.Refresh()
	local shown = {}
	for _, row in ipairs(ns.TrackerUI.rows) do if row:IsShown() and row.data then shown[row.data.id] = true end end
	check(not shown[MONGOOSE] and shown[STEW], "active elixir hidden, missing food shown")
	-- everything up: the tracker hides instead of "All buffs up"
	local Rows = ns.Tracker.Rows
	ns.Tracker.Rows = function(q) local r = Rows(q); for _, d in ipairs(r) do d.state = "active" end; return r end
	look.showRaid = false
	ns.TrackerUI.Refresh()
	check(not tracker:IsShown(), "all up: tracker hidden")
	ns.Tracker.Rows = Rows
	ns.TrackerUI.Refresh()
	check(tracker:IsShown(), "something due again: shown")
	look.showRaid = true
	look.onlyDue = false

	-- held by its top (grows downward) or its bottom
	look.grow = "down"
	ns.TrackerUI.Place()
	tracker.GetLeft = function() return 100 end
	tracker.GetTop = function() return 500 end
	tracker.GetBottom = function() return 380 end
	ns.TrackerUI.SavePosition()
	check(ns.settings.listPos[1] == "TOPLEFT" and ns.settings.listPos[4] == 500, "grows downward: the top stays")
	look.grow = "up"
	ns.TrackerUI.SavePosition()
	check(ns.settings.listPos[1] == "BOTTOMLEFT" and ns.settings.listPos[4] == 380, "grows upward: the bottom stays")
	-- a drag on a section header moves the tracker
	ns.TrackerUI.Refresh()
	tracker.rows[1].scripts.OnDragStart(tracker.rows[1])
	check(tracker.dragging, "dragged from the Consumables header")
	tracker.rows[1].scripts.OnDragStop(tracker.rows[1])
	check(not tracker.dragging, "dropped")
	look.grow = "down"
	tracker.GetLeft, tracker.GetTop, tracker.GetBottom = nil, nil, nil
	ns.TrackerUI.Place()

	-- no title
	look.showTitle = false
	ns.TrackerUI.ApplyLook()
	check(not tracker.title:IsShown(), "title hidden")
	look.showTitle = true; ns.TrackerUI.ApplyLook()

	-- compact: icons in a grid, no names
	look.compact = true
	ns.TrackerUI.ApplyLook()
	local r0, r1, r2 = ns.TrackerUI.rows[1], ns.TrackerUI.rows[2], ns.TrackerUI.rows[3]
	check(not r0:IsShown(), "compact: no section header")
	check(not r1.name:IsShown() and r1:GetWidth() == 34 and r1.point[5] == 0, "compact cell, first on top")
	check(r2.point[4] == 36 and r2.point[5] == 0, "second cell beside the first")
	look.compact = false
	ns.TrackerUI.ApplyLook()
	check(ns.TrackerUI.rows[1].name.text:find("Consumables") and ns.TrackerUI.rows[2].point[5] == -20, "back to lines, under the Consumables header")

	-- rebuff button: size, preview of the next one
	local frame, b = ShConsumsRebuff, ShConsumsRebuffButton
	look.rebuffSize = 48
	ns.Rebuff.ApplyLook()
	eq(b:GetWidth(), 48, "button size")
	local action = ns.Rebuff.Next()
	eq(action.id, RUM, "next: the rum")
	eq(ns.Rebuff.AfterNext(action), DENSE, "after it: the weightstone")
	check(frame.preview:IsShown() and frame.preview.texture == 1000 + DENSE, "preview icon")
	look.rebuffPreview = false
	ns.Rebuff.ApplyLook()
	check(not frame.preview:IsShown(), "preview off")

	-- the side of the tracker
	ns.settings.rebuffPlacement = "tracker"
	tracker.GetLeft = function() return 500 end
	tracker.GetTop = function() return 400 end
	tracker.GetWidth = function() return 250 end
	tracker.GetHeight = function() return 100 end
	look.rebuffAnchor = "right"
	ns.Rebuff.Place()
	check(frame.point[1] == "TOPLEFT" and frame.point[4] == 754 and frame.point[5] == 400, "right of the tracker")
	look.rebuffAnchor = "above"
	ns.Rebuff.Place()
	check(frame.point[1] == "BOTTOMLEFT" and frame.point[5] == 404, "above the tracker")

	-- where along that side, then moved from there
	local w, h = frame.width, frame.height
	local function At(side, align, point, x, y)
		look.rebuffAnchor, look.rebuffAlign = side, align
		ns.Rebuff.Place()
		local p = frame.point
		eq(table.concat({ p[1], p[4], p[5] }, " "), table.concat({ point, x, y }, " "), side .. ", " .. align)
	end
	At("below", "auto", "TOPLEFT", 500, 296); At("below", "start", "TOPLEFT", 500, 296)
	At("below", "center", "TOP", 625, 296); At("below", "end", "TOPRIGHT", 750, 296)
	At("above", "center", "BOTTOM", 625, 404); At("above", "end", "BOTTOMRIGHT", 750, 404)
	At("left", "auto", "TOPRIGHT", 496, 400); At("left", "start", "TOPRIGHT", 496, 400)
	At("left", "center", "RIGHT", 496, 350); At("left", "end", "BOTTOMRIGHT", 496, 300)
	At("right", "center", "LEFT", 754, 350); At("right", "end", "BOTTOMLEFT", 754, 300)
	look.rebuffOffsetX, look.rebuffOffsetY = 10, -20
	At("right", "end", "BOTTOMLEFT", 764, 280); At("below", "center", "TOP", 635, 276)
	-- the preview: both inside it, as far from each other
	local pv = ns.Rebuff.CreatePreview(UIParent)
	local function Drawn(side, align, dx, dy)
		look.rebuffAnchor, look.rebuffAlign = side, align
		ns.Rebuff.DrawPreview(pv, 1000)
		local t, b = pv.tracker.point, pv.box.point
		check(b[4] - t[4] == dx and b[5] - t[5] == dy, "preview: " .. side .. ", " .. align)
		check(math.min(t[4], b[4]) == 0 and math.max(t[5], b[5]) == 0, "from its corner")
		check(math.max(t[4] + 96, b[4] + w) == pv.width and math.max(64 - t[5], h - b[5]) == pv.height, "as large as both")
	end
	Drawn("below", "start", 10, -88); Drawn("above", "end", 96 - w + 10, h + 4 - 20)
	Drawn("left", "start", -w - 4 + 10, -20); Drawn("right", "end", 110, h - 64 - 20)
	look.rebuffAnchor, look.rebuffAlign, look.rebuffOffsetX, look.rebuffOffsetY = "above", "auto", 0, 0

	-- the Appearance tab
	ns.ConfigUI.Show()
	local f = ShConsumsConfig
	f.tabs[3]:Click()
	check(f.settingsPage:IsShown() and not f.presetsPage:IsShown(), "settings tab")
	eq(#f.tabs, 3, "three tabs: presets, raid buffs, settings")
	local o = ns.ConfigUI.look
	o.width.slider:SetValue(180.6) -- snapped to its step
	eq(look.width, 180, "width from the slider")
	o.width.plus:Click()
	eq(look.width, 182, "+ steps it")
	check(not o.width.slider.scripts.OnMouseWheel, "the wheel is left to the page")
	o.width.minus:Click()
	eq(look.width, 180, "- steps it back")
	check(o.width.value.text == "180 px", "value written beside")
	o.scale.slider:SetValue(1.15)
	check(math.abs(look.scale - 1.15) < 0.001 and o.scale.value.text == "115%", "scale by 5%")
	o.scale.slider:SetValue(1)
	eq(tracker.width, 180, "applied")
	o.onlyDue:SetChecked(true); o.onlyDue:Click()
	check(look.onlyDue, "only due from the checkbox")
	local asked
	local Confirm = ns.Widgets.Confirm
	ns.Widgets.Confirm = function(text, onAccept) asked = onAccept end
	ns.settings.refreshShare = 6
	o.trackerReset:Click()
	WOW.MenuClick("Appearance and position")
	check(asked and look.width ~= 214, "reset: asks first")
	asked()
	check(look.width == 214 and look.onlyDue == true and ns.settings.refreshShare == 6, "tracker look reset: options kept")
	o.trackerReset:Click()
	WOW.MenuClick("Everything in this section")
	asked()
	check(look.onlyDue == true and ns.settings.refreshShare == 12 and look.showRaid == true, "tracker reset all: options too (only what needs a refresh, the default), raid buffs kept")
	look.onlyDue = false -- the rest of this test: every line
	-- the docked button's place along the tracker
	o.align:Click(); WOW.MenuClick("Right")
	check(look.rebuffAlign == "end" and o.align.text == "Right", "aligned from its list")
	o.offsetX.slider:SetValue(12); o.offsetY.minus:Click()
	check(look.rebuffOffsetX == 12 and look.rebuffOffsetY == -1 and o.offsetY.value.text == "-1 px", "offsets from the sliders")
	check(frame.point[1] == "BOTTOMRIGHT" and frame.point[4] == 762 and frame.point[5] == 403, "applied")
	look.rebuffAnchor = "left"; ns.ConfigUI.RefreshSettings()
	eq(o.align.text, "Bottom", "in the words of the side")
	ns.settings.rebuffPlacement = "free"; ns.ConfigUI.RefreshSettings()
	check(not o.align.enabled and o.offsetX.rowLabel.color[1] == 0.5 and o.offsetY.rowLabel.color[1] == 0.5, "floating: greyed")
	ns.settings.rebuffPlacement = "tracker"; ns.ConfigUI.RefreshSettings()
	check(o.align.enabled and o.offsetX.rowLabel.color[1] == 1, "docked: back")
	o.rebuffReset:Click()
	WOW.MenuClick("Appearance and position")
	asked()
	check(look.rebuffAlign == "auto" and look.rebuffOffsetX == 0 and look.rebuffOffsetY == 0, "its place along the tracker too")
	-- Craft or buy: its size and place, nothing more to reset
	ns.settings.craftScale, ns.settings.craftPos = 1.2, { 100, 600 }
	o.craftReset:Click()
	check(WOW.MenuEntry("Appearance and position") and not WOW.MenuEntry("Everything in this section"), "Craft or buy: look and position only")
	WOW.MenuClick("Appearance and position")
	asked()
	check(ns.settings.craftScale == nil and ns.settings.craftPos == nil, "Craft or buy reset: its size, under the tracker")
	-- all at once: look and position, or everything (the General section kept)
	look.width, look.rebuffSize, ns.settings.craftScale = 250, 56, 1.1
	ns.settings.refreshShare, ns.settings.rebuffConfirmWorld = 6, false
	local minimap = ns.settings.minimap and ns.settings.minimap.hide
	o.resetAll:Click()
	WOW.MenuClick("Appearance and position")
	asked()
	check(look.width == 214 and look.rebuffSize == 40 and ns.settings.craftScale == nil, "reset all: every look")
	check(ns.settings.refreshShare == 6 and ns.settings.rebuffConfirmWorld == false, "reset all, look: options kept")
	o.resetAll:Click()
	WOW.MenuClick("Everything")
	asked()
	check(ns.settings.refreshShare == 12 and ns.settings.rebuffConfirmWorld ~= false, "reset all, everything: options too")
	eq(ns.settings.minimap and ns.settings.minimap.hide, minimap, "the General section kept")
	look.onlyDue = false
	ns.ConfigUI.RefreshSettings()
	ns.Widgets.Confirm = Confirm

	-- a setting that does not apply reads as disabled
	check(o.placement == nil and o.side == nil, "no placement nor side for the tracker")
	look.clickThrough = true
	ns.ConfigUI.RefreshSettings()
	check(o.lock.label.color[1] == 0.5, "its lock greyed with click through")
	look.clickThrough = false
	ns.ConfigUI.RefreshSettings()
	check(o.lock.label.color[1] == 1, "back without it")

	-- Key only (with a key), then /prep button: at once in the settings
	eq(o.showNext.text, "Button", "the button")
	SetBinding("G", "CLICK ShConsumsRebuffButton:LeftButton")
	ns.settings.keyOnlyTipSeen = true
	o.showNext:Click(); WOW.MenuClick("Key only (tracker outline)")
	check(o.showNext.text == "Key only (tracker outline)" and not ShConsumsRebuff:IsShown(), "Key only: told there, button hidden")
	ns.Commands.Run("button")
	eq(o.showNext.text, "Button", "/cons button: back")
	SetBinding("G")

	-- the line buttons and a rebuff button with the tracker keep to its layer
	ns.settings.rebuffPlacement = "tracker"
	tracker:SetFrameLevel(30)
	tracker.scripts.OnUpdate(tracker, 0.01)
	check(ShConsumsRowClicks.level == 40 and ShConsumsRebuff.level == 40, "just above the tracker")
	check(ShConsumsRowClicks.strata == tracker:GetFrameStrata() and ShConsumsRebuff.strata == tracker:GetFrameStrata(), "its strata")
	ns.settings.rebuffPlacement = "free"
	ns.Rebuff.Place()
	eq(ShConsumsRebuff.strata, tracker:GetFrameStrata(), "free: the tracker's layer, under the windows")

	-- "?" beside the headings instead of grey paragraphs
	check(o.rebuffHelp and o.rebuffHelp.lines[1]:find("each press") and o.trackerHelp and o.generalHelp, "help buttons")
	o.rebuffHelp.scripts.OnEnter(o.rebuffHelp)

	-- binding the rebuff key from the settings
	local CMD = "CLICK ShConsumsRebuffButton:LeftButton"
	WOW.bindings.F = "TOGGLEAUTORUN"
	o.bindKey:Click("LeftButton")
	check(o.bindKey.capturing and o.bindKey.text:find("Press a key"), "capturing")
	o.bindKey.scripts.OnKeyDown(o.bindKey, "LSHIFT")
	check(o.bindKey.capturing, "a modifier alone waits")
	WOW.shift = true
	o.bindKey.scripts.OnKeyDown(o.bindKey, "F")
	WOW.shift = false
	check(WOW.bindings["SHIFT-F"] == CMD and WOW.bindings.F == "TOGGLEAUTORUN" and WOW.bindingsSaved > 0, "Shift-F bound, saved")
	check(not o.bindKey.capturing and o.bindKey.text == "SHIFT-F", "Show")
	o.bindKey:Click("LeftButton")
	o.bindKey.scripts.OnKeyDown(o.bindKey, "ESCAPE")
	check(WOW.bindings["SHIFT-F"] == CMD and not o.bindKey.capturing, "Escape cancels")
	o.bindKey:Click("LeftButton")
	o.bindKey.scripts.OnMouseDown(o.bindKey, "Button4")
	check(WOW.bindings.BUTTON4 == CMD and WOW.bindings["SHIFT-F"] == nil, "side mouse button replaces the key")
	o.bindKey:Click("RightButton")
	check(GetBindingKey(CMD) == nil and o.bindKey.text:find("Not bound"), "right-click unbinds")

	-- a short window: the previews' drawer grows under it
	f:SetHeight(440)
	ns.ConfigUI.RefreshPreviews()
	check(o.drawer.need and o.drawer.height == math.max(410, o.drawer.need), "drawer: the window's height or its previews'")
	o.drawer.need = 600
	ns.ConfigUI.FitDrawer(o.drawer)
	eq(o.drawer.height, 600, "drawer taller than a short window")
	f:SetHeight(540)
	ns.ConfigUI.RefreshPreviews()

	-- previews beside the settings follow them
	local pv = o.trackerPreview
	check(pv.content.point[2] == pv.title and pv.content.point[4] == -18, "lines from the left edge, under the title")
	check(not pv.sub:IsShown(), "no conditions line")
	check(o.drawer:IsVisible() and o.drawer.point[2] == f and o.drawer.point[3]:find("RIGHT$"), "previews in a drawer beside the window")
	eq(pv.scale, 1, "a normal tracker fits at full size")
	local shown = 0
	for _, row in ipairs(pv.rows) do if row:IsShown() then shown = shown + 1 end end
	eq(shown, 9, "tracker preview: header and 5 consumables, header and 2 raid buffs")
	check(pv.title.text == "Raid night" and pv.rows[2].name.text:find("Titans"), "sample lines")
	o.compact:SetChecked(true); o.compact:Click()
	check(not pv.rows[2].name:IsShown() and pv.rows[2].width == 34, "preview goes compact")
	local cd = pv.rows[2].cd
	check(cd:IsShown() and cd.cd and cd.cd[2] == 7200 and math.abs(cd.cd[1] - (GetTime() + 6120 - 7200)) < 1, "compact: time left swept over the icon")
	check(not pv.rows[4].cd:IsShown(), "missing: no swipe")
	-- its settings, under its box: shown with it, the sections under them moved
	local function Top(s) return -s.heading.point[5] end
	local rebuffTop, high, all = Top(o.below[1]), o.trackerPanel.height, o.content.height
	check(#o.below == 3 and o.compactBox:IsShown(), "compact: its settings shown")
	check(not o.grow:IsEnabled() and not o.showTitle:IsEnabled() and not o.shopCapital:IsEnabled(), "those without effect greyed")
	o.compactSize.slider:SetValue(44); o.compactPerLine.slider:SetValue(3)
	check(look.compactSize == 44 and pv.rows[2].width == 44 and pv.rows[5].point[5] == -46 and ns.TrackerUI.rows[2].width == 44, "applied at once, the preview too")
	o.compactDir:Click(); eq(o.compactPerLine.rowLabel.text, "Icons per row", "rows")
	WOW.MenuClick("Down, then Left")
	check(look.compactDir == "downleft" and o.compactPerLine.rowLabel.text == "Icons per column", "columns: its name follows")
	o.compactDir:Click(); WOW.MenuClick("Left, then Up")
	check(look.compactDir == "leftup" and o.compactDir.label.text == "Left, then Up" and o.compactPerLine.rowLabel.text == "Icons per row", "its direction")
	o.compactTime:Click(); WOW.MenuClick("Under the icon")
	eq(look.compactTime, "under", "the time")
	for _, k in ipairs({ "compactSweep", "compactStock" }) do o[k]:SetChecked(false); o[k]:Click() end
	check(not look.compactSweep and not look.compactStock, "the boxes")
	ns.ConfigUI.ResetSection("tracker", false)
	for k, v in pairs(ns.LOOK_DEFAULTS) do if k:find("^compact") then eq(look[k], v, "reset: " .. k) end end
	check(not o.compactBox:IsShown() and o.grow:IsEnabled() and o.showTitle:IsEnabled(), "a list again: hidden")
	local more = o.compactBox.height
	check(more > 200 and rebuffTop - Top(o.below[1]) == more and high - o.trackerPanel.height == more and all - o.content.height == more, "the sections under them back up")
	o.width.slider:SetValue(300)
	check(pv.scale < 1 and o.trackerScale.text:find("shown at"), "wide tracker scaled down to fit")
	check(pv.point[1] == "TOPLEFT" and pv.point[4] == 0 and pv.point[5] == 0, "scaled preview: no scaled offset")
	-- above 100%: the drawer widens for the preview, up to 400
	eq(o.drawer.width, 240, "scale 100%: the drawer keeps its width")
	ns.ConfigUI.ResetSection("tracker", false)
	local insets
	f.SetClampRectInsets = function(_, l, r) insets = r end
	look.scale = 1.5
	ns.ConfigUI.RefreshSettings()
	local wide = math.floor(pv.width * 1.5 + 24 + 0.5)
	check(wide > 240 and wide < 400 and o.drawer.width == wide, "scale 150%: the drawer as wide as the preview")
	check(pv.scale == 1.5 and o.trackerScale.text == "", "shown at its scale")
	eq(o.trackerCaption.line.width, wide - 24, "the caption's line follows")
	eq(insets, wide, "kept on screen with the wider drawer")
	look.scale, look.width = 2, 360
	ns.ConfigUI.RefreshSettings()
	check(o.drawer.width == 400 and pv.scale < 2 and o.trackerScale.text:find("shown at"), "scale 200%: 400 at most, then scaled down")
	-- near the screen's right edge: the room left, 240 at least
	local fr, ur = f.GetRight, UIParent.GetRight
	f.GetRight, UIParent.GetRight = function() return 1000 end, function() return 1300 end
	ns.ConfigUI.RefreshPreviews()
	eq(o.drawer.width, 302, "screen edge: the room left")
	f.GetRight = function() return 1200 end
	ns.ConfigUI.RefreshPreviews()
	eq(o.drawer.width, 240, "no room: the usual width")
	f.GetRight, UIParent.GetRight = fr, ur
	ns.ConfigUI.ResetSection("tracker", false)
	ns.ConfigUI.RefreshSettings()
	eq(o.drawer.width, 240, "back to 100%: the usual width")
	ns.settings.rebuffPlacement = "tracker"
	look.rebuffAnchor = "left"
	ns.ConfigUI.RefreshSettings()
	local rp = o.rebuffPreview
	check(rp.tracker:IsShown() and rp.tracker.point[4] == rp.box.width + 4 and rp.box.point[4] == 0, "stand-in tracker right of the button")
	ns.settings.rebuffPlacement = "free"
	ns.ConfigUI.RefreshSettings()
	check(not rp.tracker:IsShown(), "free: no stand-in tracker")

	-- hidden without an active preset (option)
	local Active = ns.Presets.Active
	ns.Presets.Active = function() return nil end
	ns.TrackerUI.Refresh()
	check(tracker:IsShown(), "no preset: still shown by default")
	o.hideNoPreset:SetChecked(true); o.hideNoPreset:Click()
	check(ns.settings.hideNoPreset and tracker:IsShown(), "no preset, Settings tab open: still shown to see it")
	check(ShConsumsRebuff:IsShown() and ShConsumsRebuffButton.label.text:find("nothing to rebuff"), "rebuff button: placeholder")
	check(tracker.rows[1]:IsShown() and tracker.rows[1].name.text:find("No active preset here"), "empty tracker says why")
	f:Hide()
	ns.TrackerUI.Refresh()
	check(not tracker:IsShown() and ShConsumsRebuff:IsShown() and ShConsumsRebuff.mover:IsShown(), "no preset: the button floating, unlocked, shown to be moved")
	ns.Rebuff.SetLocked(true)
	check(not tracker:IsShown() and not ShConsumsRebuff:IsShown(), "no preset: hidden once the settings close")
	ns.settings.rebuffLocked = false
	-- raid buffs without a preset (setting): shown for them, in a group
	ns.settings.raidNoPreset = true
	ns.TrackerUI.Refresh()
	check(tracker:IsShown() == (#ns.RaidBuffs.Rows(nil) > 0), "no preset: shown only with raid buffs to list")
	ns.settings.raidNoPreset = nil
	ns.TrackerUI.Refresh()
	f:Show()
	ns.Presets.Active = Active
	ns.TrackerUI.Refresh()
	check(tracker:IsShown(), "a preset again: shown")
	o.hideNoPreset:SetChecked(false); o.hideNoPreset:Click()
	check(ns.settings.hideNoPreset == false, "option off")

	-- vertical resize, right-click on the grip: default height
	-- at 110%: no jump at the press, then the height follows the pointer
	-- read in the window's scale
	f:SetScale(1.1)
	f.GetEffectiveScale = function(self) return self.scale end -- this window's alone (UIParent at 1)
	f:SetHeight(540)
	WOW.cursorX, WOW.cursorY = 500, 300
	f.grip.scripts.OnMouseDown(f.grip, "LeftButton")
	f.grip.scripts.OnUpdate(f.grip, 0.01)
	eq(f.height, 540, "no jump at the press")
	WOW.cursorY = 300 - 160 * 1.1 -- 160 of the window's points lower
	f.grip.scripts.OnUpdate(f.grip, 0.01)
	check(math.abs(f.height - 700) < 0.01, "follows the pointer: " .. tostring(f.height))
	WOW.cursorY = 300 + 1000 -- far up: the least height
	f.grip.scripts.OnUpdate(f.grip, 0.01)
	eq(f.height, 440, "not under the least height")
	WOW.cursorY = 300 - 160 * 1.1
	f.grip.scripts.OnMouseUp(f.grip, "LeftButton")
	check(f.grip.scripts.OnUpdate == nil, "the pointer no longer followed")
	f:SetScale(1); f.GetEffectiveScale = nil
	eq(ns.settings.configHeight, 700, "height saved")
	eq(f.width, 520, "width kept")
	f.grip.scripts.OnClick(f.grip, "RightButton")
	check(ns.settings.configHeight == nil and f.height == 540, "default height")
end
