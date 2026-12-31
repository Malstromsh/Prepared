-- Fewer settings, block C (0.6.0-beta.15): what the item picker offers leaves
-- the General section for the Add consumable menu itself (the roles in the
-- submenu of its "For: ..." entry, which rebuilds the lists); the Appearance row
-- only when EllesmereUI is installed.
local MONGOOSE = 13452

function SETUP()
	ShConsumsDB = { settings = { betaSeen = true, tipsSeen = true } }
	WOW.state.bags[MONGOOSE] = 1
end

function RUN()
	login()
	local ns = ShConsums
	local C = ns.ConfigUI

	-- 1. the General section: the minimap button alone, without EllesmereUI
	C.OpenSettings()
	local o = C.options
	check(o.minimap and o.style == nil and o.reload == nil and o.styleHint == nil, "no Appearance row without EllesmereUI")
	check(o.roles == nil and o.showAll == nil and o.lower == nil, "no consumables offered in the Settings tab")
	eq(#o.generalHelp.lines, 1, "its (i): the minimap button alone")
	eq(o.generalHelp.lines[1], "Minimap button: also in broker bars (Titan Panel...).", "its line")
	C.RefreshSettings() -- no row to refresh: no error
	check(not chatContains("error in"), "refreshed without it")

	-- 2. the Add consumable menu: "For: ..." opens the roles, the lists follow
	local p = ns.Presets.New("Raid")
	ns.Presets.AddItem(p, MONGOOSE)
	C.SelectPage(1); C.selected = p.id; C.Refresh()
	local f = C.frame
	local function For()
		for _, e in ipairs(WOW.lastMenu.entries) do
			if type(e.text) == "string" and e.text:find("^For: ") then return e end
		end
	end
	local function Under(parent, text, kind)
		for _, e in ipairs(WOW.lastMenu.entries) do
			if e.parent == parent and e.text == text and (not kind or e.kind == kind) then return e end
		end
	end
	-- a consumable offered, by its exact name (the menu's text: its icon, its name, what it adds)
	local function Offered(name)
		for _, e in ipairs(WOW.lastMenu.entries) do
			if e.kind == "checkbox" and type(e.text) == "string" and e.text:gsub("^|T.-|t ", ""):gsub("  .*$", "") == name then return true end
		end
		return false
	end
	f.add:Click()
	local entry = For()
	check(entry and entry.kind == "button", "For: an entry with a submenu, not a title")
	local drawn = WOW.DrawEntry(entry.text)
	check(drawn and drawn.arrow ~= nil, "its submenu's arrow")
	check(Under(entry.text, "Caster damage", "checkbox") and Under(entry.text, "Or these roles", "title"), "the roles in it")
	check(not Offered("Elixir of the Sages") and Offered("Elixir of Greater Agility"), "the talents' roles: no caster elixir")
	-- a role by hand: only the one clicked, the menu built again
	MenuResponse = { Refresh = "refresh", CloseAll = "close" }
	local response = Under(entry.text, "Caster damage", "checkbox").setSelected()
	eq(response, "close", "closed, to open again")
	WOW.Advance(0.1)
	check(ns.char.roles and ns.char.roles.C and not ns.char.roles.P and not ns.char.roles.T, "from the talents: only the role clicked")
	entry = For()
	eq(entry and entry.text, "For: Caster damage", "built again, its roles in its name")
	check(Offered("Elixir of the Sages") and not Offered("Elixir of Greater Agility"), "the lists follow: the caster's elixirs")
	Under(entry.text, "Tank", "checkbox").setSelected(); WOW.Advance(0.1)
	check(ns.char.roles.C and ns.char.roles.T, "then roles add up")
	entry = For()
	Under(entry.text, "Tank", "checkbox").setSelected(); WOW.Advance(0.1)
	check(ns.char.roles.C and not ns.char.roles.T, "and untick")
	-- back to the talents
	entry = For()
	for _, e in ipairs(WOW.lastMenu.entries) do
		if e.parent == entry.text and e.kind == "radio" and e.text:find("^My talents") then e.setSelected() end
	end
	WOW.Advance(0.1)
	eq(ns.char.roles, nil, "the talents again")
	-- Show all: every consumable, no roles to choose, the lower ranks with it
	WOW.MenuClick("Show all consumables"); WOW.Advance(0.1)
	check(ns.char.showAll and WOW.MenuEntry("All consumables").kind == "title" and For() == nil, "all: a title, no roles")
	check(WOW.MenuEntry("Show lower ranks").disabled, "the lower ranks: included, greyed")
	WOW.MenuClick("Show all consumables"); WOW.Advance(0.1)
	check(not ns.char.showAll and For() ~= nil, "a filter again: the roles back")
	MenuResponse = nil

	-- 3. EllesmereUI installed: the Appearance row, and its line in the (i)
	EllesmereUI = { RegisterSkin = function() end }
	C.CreateSettingsPage(f)
	o = C.options
	check(o.style ~= nil and o.style.rowLabel.text == "Appearance" and o.styleHint ~= nil, "with EllesmereUI: the Appearance row")
	eq(#o.generalHelp.lines, 2, "its (i): Appearance, then the minimap button")
	C.RefreshSettings()
	eq(o.style.text, "Classic", "classic by default")
	EllesmereUI = nil
	check(not chatContains("error in"), "no error")
end
