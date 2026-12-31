-- The minimap button and broker (LibDataBroker / LibDBIcon stand-ins).
function SETUP() WOW.state.bags[13452] = 5 end -- something to put back: the tracker shows

-- a choice of the submenu
local function Next(text)
	for _, e in ipairs(WOW.lastMenu.entries) do if e.text == text and e.kind == "radio" then return e end end
end

function RUN()
	login()
	local ns = ShConsums
	local ldb, icon = LibStub("LibDataBroker-1.1"), LibStub("LibDBIcon-1.0")
	local o = ldb.objects.ShConsums
	local function Grey() return icon.registered.ShConsums.icon.desaturated == true end
	local function Tip()
		local lines = {}
		o.OnTooltipShow({ AddLine = function(_, t) lines[#lines + 1] = t end })
		return table.concat(lines, " / ")
	end
	-- the right-click's menu: its entries, in order
	local function Menu()
		o.OnClick(nil, "RightButton")
		local out = {}
		for _, e in ipairs(WOW.lastMenu.entries) do if not e.parent then out[#out + 1] = e.kind == "divider" and "-" or (e.text:gsub("^|T.-|t ", "")) end end
		return table.concat(out, ", ")
	end
	local function Click(text) -- the whole label (its icon aside): the title holds "Prepare"
		for _, e in ipairs(WOW.lastMenu.entries) do if (e.text or ""):gsub("^|T.-|t ", "") == text then return e.setSelected() end end
		error("menu entry not found: " .. text)
	end
	check(o and o.icon == ns.ICON and icon.registered.ShConsums and icon.shown.ShConsums, "broker and minimap button registered")
	eq(o.text, "no preset", "text without a preset")
	local p = ns.Presets.New("Raid")
	ns.Presets.AddItem(p, 13452)
	ns.Presets.Force(p.id)
	eq(o.text, "Raid", "text: the active preset")
	o.OnClick(nil, "LeftButton")
	check(ShConsumsConfig:IsShown() and ns.ConfigUI.page == 1, "click opens the window on its presets")
	ns.ConfigUI.SelectPage(ns.ConfigUI.PAGE_SETTINGS)
	o.OnClick(nil, "LeftButton")
	check(ShConsumsConfig:IsShown() and ns.ConfigUI.page == 1, "from another tab: back to the presets")
	o.OnClick(nil, "LeftButton")
	check(not ShConsumsConfig:IsShown(), "on the presets: closes")
	-- right-click: the menu, the tracker and the button each on its own
	ns.TrackerUI.Place(); ns.TrackerUI.Refresh()
	WOW.chat = {}
	eq(Menu(), "Prepared " .. ns.VERSION .. ", Settings, -, Show tracker, Lock tracker, Click through tracker, -, Show next consumable, -, Prepare, -, Hide minimap button", "the menu")
	eq(WOW.MenuEntry("Prepared").kind, "title", "its title")
	check(not ns.TrackerHidden() and not ns.ButtonHidden() and ShConsumsTracker:IsShown(), "opening it hides nothing")
	check(WOW.MenuEntry("Show tracker").isSelected() and Next("Button").isSelected() and not Grey(), "the tracker checked, the button chosen, the icon in color")
	WOW.MenuClick("Show tracker")
	check(ns.TrackerHidden() and not ns.ButtonHidden() and not ShConsumsTracker:IsShown(), "the tracker alone hidden")
	check(not WOW.MenuEntry("Show tracker").isSelected() and Next("Button").isSelected(), "its box alone unchecked")
	check(Grey() and Tip():find("Prepared / Raid / Tracker hidden / Click", 1, true), "the icon greyed, the tooltip says it: " .. Tip())
	Next("Tracker highlight").setSelected()
	check(ns.TrackerHidden() and ns.ButtonHidden() and not ShConsumsRebuff:IsShown(), "the button too")
	check(Grey() and Tip():find("/ Tracker hidden /", 1, true), "the tracker alone named")
	WOW.MenuClick("Show tracker")
	check(not ns.TrackerHidden() and ns.ButtonHidden() and ShConsumsTracker:IsShown(), "the tracker back alone")
	check(not Grey() and not Tip():find("hidden", 1, true), "the highlight alone: nothing hidden")
	ns.SetHidden(true)
	-- at login, as left
	icon.registered.ShConsums.icon:SetDesaturated(false)
	ns.Minimap.OnLogin()
	o = ldb.objects.ShConsums
	check(Grey(), "greyed from the login")
	ns.Commands.Run("show")
	check(not ns.TrackerHidden() and ns.ShowNext() == "tracker" and not Grey(), "/prep show: the tracker, the highlight chosen kept")
	ns.SetShowNext("button")
	ns.Commands.Run("hide")
	check(ns.TrackerHidden() and ns.ButtonHidden() and Grey(), "/prep hide")
	ns.Commands.Run("show")

	-- light mode: only with a consumable marked Light
	local P = ns.Presets
	p.items[1].light = true; P.Changed()
	eq(Menu(), "Prepared " .. ns.VERSION .. ", Settings, -, Show tracker, Lock tracker, Click through tracker, -, Light mode, Show next consumable, -, Prepare, -, Hide minimap button", "with a Light consumable")
	check(not WOW.MenuEntry("Light mode").isSelected(), "off")
	WOW.MenuClick("Light mode")
	check(P.LightMode(p) and WOW.MenuEntry("Light mode").isSelected(), "on: the preset's real mode")
	-- a fight: the button and the mode greyed; started with the menu open too
	WOW.state.combat = true
	for _, name in ipairs({ "Show next consumable", "Light mode" }) do
		check(not WOW.MenuEntry(name).disabled, "opened before the fight: " .. name)
	end
	Next("Tracker highlight").setSelected(); WOW.MenuClick("Light mode")
	check(not ns.ButtonHidden() and P.LightMode(p), "a click does nothing")
	Menu()
	for _, name in ipairs({ "Show next consumable", "Light mode" }) do
		local e = WOW.MenuEntry(name)
		local said
		check(e.disabled and e.tooltip, "greyed in combat: " .. name)
		e.tooltip({ SetText = function() end, AddLine = function(_, t) said = t end })
		eq(said, "Not during a fight", "its tooltip: " .. name)
	end
	for _, name in ipairs({ "Show tracker", "Prepare", "Settings", "Hide minimap button" }) do
		-- the title holds "Prepare" too: the entries only
		for _, e in ipairs(WOW.lastMenu.entries) do if (e.text or ""):gsub("^|T.-|t ", "") == name then check(not e.disabled, "not greyed: " .. name) end end
	end
	WOW.state.combat = false
	Menu()
	check(not WOW.MenuEntry("Show next consumable").disabled, "after the fight")
	WOW.MenuClick("Light mode")
	check(not P.LightMode(p), "light mode off")
	p.items[1].light = nil; P.Changed()

	-- Prepare: any preset of the character, then Stop preparing
	local function Sub(parent)
		local out = {}
		for _, e in ipairs(WOW.lastMenu.entries) do if e.parent == parent then out[#out + 1] = e end end
		return out
	end
	local other = P.New("Dungeon"); P.AddItem(other, 13510); other.auto = false
	Menu()
	eq(#Sub("Prepare"), 2, "Prepare: every preset")
	local entry
	for _, e in ipairs(Sub("Prepare")) do if e.text:find("Dungeon", 1, true) then entry = e end end
	check(entry, "the inactive one too")
	entry.setSelected()
	check(P.Preparing() == other, "prepared, not active")
	check(Menu():find("Stop preparing", 1, true) and not Menu():find(", Prepare,", 1, true), "then Stop preparing")
	-- without an active preset: the same
	local active = P.Active
	P.Active = function() return nil end
	check(Menu():find("Stop preparing", 1, true), "preparing without an active preset: it can stop")
	Click("Stop preparing")
	eq(P.Preparing(), nil, "stopped")
	eq(Menu(), "Prepared " .. ns.VERSION .. ", Settings, -, Show tracker, Lock tracker, Click through tracker, -, Show next consumable, -, Prepare, -, Hide minimap button", "no active preset: no Light mode, the presets to choose")
	P.Delete(other.id)
	P.Active = active
	eq(#WOW.chat, 0, "nothing in the chat")
	ns.ConfigUI.frame:Hide()
	Click("Settings")
	check(ShConsumsConfig:IsShown() and ns.ConfigUI.page == ns.ConfigUI.PAGE_SETTINGS, "Settings")
	ns.ConfigUI.Show()
	ns.ConfigUI.SelectPage(ns.ConfigUI.PAGE_SETTINGS)
	local opt = ns.ConfigUI.options
	check(opt.trackerShown:GetChecked(), "settings: shown on this character")
	opt.trackerShown:SetChecked(false); opt.trackerShown:Click()
	check(ns.TrackerHidden() and not ns.ButtonHidden(), "the tracker alone hidden from the settings")
	check(not ShConsumsTracker:IsShown(), "hidden even with the Settings tab open")
	Menu()
	check(not WOW.MenuEntry("Show tracker").isSelected() and Grey(), "the menu and the icon follow the settings")
	WOW.MenuClick("Show tracker"); Next("Tracker highlight").setSelected()
	check(opt.trackerShown:GetChecked() and opt.showNext.text == "Tracker highlight", "the settings follow the menu")
	Next("Button").setSelected()
	check(opt.showNext.text == "Button" and not Grey(), "and both shown again")
	opt.minimap:SetChecked(false); opt.minimap:Click()
	check(ns.settings.minimap.hide and not icon.shown.ShConsums, "hidden from the settings")
	opt.minimap:SetChecked(true); opt.minimap:Click()
	check(not ns.settings.minimap.hide and icon.shown.ShConsums, "shown again")
	-- /prep minimap (alias mmb): the same switch, the box follows, nothing said
	WOW.chat = {}
	ns.Commands.Run("minimap")
	check(ns.settings.minimap.hide and not icon.shown.ShConsums and not opt.minimap:GetChecked(), "/prep minimap hides it, the box follows")
	ns.Commands.Run("mmb")
	check(not ns.settings.minimap.hide and icon.shown.ShConsums and opt.minimap:GetChecked(), "/prep mmb shows it again")
	-- the same from the menu; hidden, a broker bar's menu shows it back
	Menu()
	local said
	WOW.MenuEntry("Hide minimap button").tooltip({ SetText = function() end, AddLine = function(_, t) said = t end })
	check(said:find("/prep minimap", 1, true) and said:find("Settings", 1, true), "how to get it back")
	Click("Hide minimap button")
	check(ns.settings.minimap.hide and not icon.shown.ShConsums and not opt.minimap:GetChecked(), "hidden from the menu, the box follows")
	Menu()
	Click("Show minimap button")
	check(not ns.settings.minimap.hide and icon.shown.ShConsums and opt.minimap:GetChecked(), "shown from a bar's menu")
	eq(#WOW.chat, 0, "nothing in the chat")
	-- the addon compartment: the same clicks, the same tooltip
	ShConsumsConfig:Hide()
	ShConsums_OnAddonCompartmentClick("Prepared", "LeftButton")
	check(ShConsumsConfig:IsShown() and ns.ConfigUI.page == 1, "compartment, click: the presets")
	WOW.lastMenu = nil
	ShConsums_OnAddonCompartmentClick("Prepared", "RightButton"); WOW.Advance(0.1)
	check(WOW.lastMenu and WOW.MenuEntry("Hide minimap button"), "right-click: the menu")
	local shown, add = {}, GameTooltip.AddLine
	GameTooltip.AddLine = function(_, t) shown[#shown + 1] = t end
	ShConsums_OnAddonCompartmentEnter("Prepared", UIParent)
	GameTooltip.AddLine = add
	eq(table.concat(shown, " / "), Tip(), "its tooltip")
	ShConsums_OnAddonCompartmentLeave()
	-- its tooltip: one line per click
	local lines = {}
	o.OnTooltipShow({ AddLine = function(_, t) lines[#lines + 1] = t end })
	check(lines[#lines - 1] == "Click: open presets" and lines[#lines] == "Right-click: menu", "a line per click: " .. table.concat(lines, " / "))
end
