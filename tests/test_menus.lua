-- The tracker's cog: its own settings (the Settings tab's words and
-- values), the preset's name: the editor; the Craft or buy window's cog
-- alike, and its section in the Settings tab.
function RUN()
	login()
	local ns = ShConsums
	local P = ns.Presets
	local p = P.New("Raid")
	P.AddItem(p, 13452).want = 2
	ns.settings.placement = "float"; ns.TrackerUI.Place()
	WOW.Advance(1)
	local t = ShConsumsTracker
	local C = ns.ConfigUI

	-- the cog: a menu, not the editor
	t.gear:Click()
	check(not (C.frame and C.frame:IsShown()), "the cog does not open the editor")
	for _, text in ipairs({ "Floating", "Lock tracker", "Only show missing buffs", "Compact layout",
		"100%", "All settings" }) do
		check(WOW.MenuEntry(text), "in the tracker's menu: " .. text)
	end
	-- All settings first, a line under it
	local entries = WOW.lastMenu.entries
	check(entries[1].text == "All settings" and entries[2].kind == "divider", "All settings first, then a separator")
	local n = 0
	for _, e in ipairs(entries) do if e.text == "All settings" then n = n + 1 end end
	eq(n, 1, "once")
	check(entries[#entries].kind ~= "divider", "no separator left at the end")
	-- short labels, their explanation in a tooltip; the Settings tab's boxes
	-- say the same
	local EXPLAINED = { ["Only show missing buffs"] = "Also those about to fade. Hidden when everything is up.",
		["Compact layout"] = "Icons only, without frame or names. A list while preparing." }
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
	C.options.placement:Click()
	check(not WOW.MenuEntry("Floating").tooltip, "Floating: obvious, no tooltip")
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
	local e = WOW.MenuEntry("95%")
	check(e and e.isSelected(), "the slider's 95% checked in the menu")
	check(not WOW.MenuEntry("100%").isSelected(), "not 100%")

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
	-- no title: no button either
	ns.Look().showTitle = false; ns.TrackerUI.ApplyLook()
	check(not hit:IsShown(), "hidden with the title")
	ns.Look().showTitle = true; ns.TrackerUI.ApplyLook()

	-- the title opens the Presets tab, whatever tab was last shown
	C.SelectPage(C.PAGE_SETTINGS)
	C.frame:Hide()
	hit.scripts.OnMouseDown(hit)
	hit.scripts.OnClick(hit)
	check(C.frame:IsShown() and C.page == 1, "the Presets tab")
	hit.scripts.OnMouseDown(hit)
	hit.scripts.OnClick(hit)
	check(not C.frame:IsShown(), "clicked again: closed")

	-- All settings: the Settings tab
	t.gear:Click()
	WOW.MenuClick("All settings")
	check(C.frame:IsShown() and C.page == C.PAGE_SETTINGS, "the Settings tab")
	local o = C.options
	eq(o.craftPlace:GetText(), "Under the tracker", "Craft or buy in the Settings tab")
	-- its size from the Settings tab and from its cog: one value
	ns.CraftUI.SetScale(1.1)
	eq(ns.settings.craftScale, 1.1, "set")
	ns.CraftUI.SetScale(1)
	eq(ns.settings.craftScale, nil, "100%: nothing saved")
	-- where I drag it, the window never shown: centered until dragged
	ns.CraftUI.SetFree(true)
	check(type(ns.settings.craftPos) == "table", "free")
	eq(o.craftPlace:GetText(), "Where I drag it", "the Settings tab follows")
	ns.CraftUI.SetFree(false)
	eq(ns.settings.craftPos, nil, "under the tracker again")

	-- the Craft or buy window's cog: the same entries
	local id
	for k in pairs(ns.RECIPES) do id = k; break end
	ns.CraftUI.Open(id)
	local f = PreparedCraftOrBuy
	f.gear:Click()
	for _, text in ipairs({ "Under the tracker", "Where I drag it", "120%", "Settings" }) do
		check(WOW.MenuEntry(text), "in its menu: " .. text)
	end
	WOW.MenuClick("Where I drag it")
	check(ns.settings.craftPos ~= nil, "free from its cog")
	f.gear:Click()
	WOW.MenuClick("110%")
	eq(ns.settings.craftScale, 1.1, "its size from its cog")
	eq(o.craftScale.slider and o.craftScale.slider:GetValue() or 1.1, 1.1, "the slider follows")
end
