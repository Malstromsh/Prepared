-- A right-click on the tracker opens its cog's menu: on a compact icon, locked
-- or not; on a line, the list's frame or its title, the title hidden too; in a
-- fight, on the line itself. Nothing used. The gesture in the line's tooltip
-- when no cog shows it.
local MONGOOSE, STEW = 13452, 250068

function SETUP()
	for _, id in ipairs({ MONGOOSE, STEW }) do WOW.state.bags[id] = 5 end
end

local function IsSettings(e) return e.text ~= nil and e.text:gsub("^|T.-|t ", "") == "Settings" end

function RUN()
	login()
	WOW.Advance(2)
	local ns = ShConsums
	local T, P, s = ns.TrackerUI, ns.Presets, ns.settings
	local look, f = ns.Look(), T.frame
	look.onlyDue, look.hideInCombat = false, false
	local p = P.New("Raid")
	for _, id in ipairs({ MONGOOSE, STEW }) do P.AddItem(p, id).want = 10 end
	P.Force(p.id); WOW.Advance(1)

	-- the lines on screen: a button over each (RowClicks)
	local rect = ns.Rebuff.ScreenRect
	ns.Rebuff.ScreenRect = function() return 100, 500, 30, 30 end
	-- the menu opened, and the section its Settings entry opens
	local opened, Open = nil, ns.ConfigUI.OpenSettings
	ns.ConfigUI.OpenSettings = function(section) opened = section end
	local function Menu(what, section)
		WOW.lastMenu = nil
		what()
		local m = WOW.lastMenu
		check(m and WOW.MenuEntry("Lock tracker"), "the tracker's menu: " .. section)
		if not m then return end
		opened = nil
		for _, e in ipairs(m.entries) do if IsSettings(e) then e.setSelected() end end
		eq(opened, section, "its Settings entry")
	end
	local function Line(id)
		for i, row in ipairs(T.rows) do
			if row:IsShown() and row.data and row.data.id == id then return row, ns.RowClicks.buttons[i] end
		end
	end
	local function RightClick(b)
		for _, down in ipairs({ true, false }) do
			ns.RowClicks.PreClick(b, "RightButton", down)
			ns.RowClicks.PostClick(b, "RightButton", down)
		end
		return b:GetAttribute("type1")
	end

	-- compact, locked: an icon
	look.compact = true; s.compactLocked = true; ns.ConfigUI.LookChanged(); WOW.Advance(1)
	check(not f.mover:IsShown(), "locked: no overlay")
	local row, b = Line(MONGOOSE)
	check(b and b:IsShown(), "a button over the icon")
	local was = ns.Rebuff.lastId
	Menu(function() eq(RightClick(b), nil, "nothing used") end, "compact")
	eq(ns.Rebuff.lastId, was, "nothing used: no last use")
	-- unlocked: the overlay, as before
	s.compactLocked = false; T.Refresh()
	check(f.mover:IsShown(), "unlocked: the overlay")
	Menu(function() f.mover:Click("RightButton") end, "compact")

	-- a list: a line, the frame, the title; the title hidden too
	look.compact = false; ns.ConfigUI.LookChanged(); WOW.Advance(1)
	row, b = Line(MONGOOSE)
	Menu(function() RightClick(b) end, "tracker")
	Menu(function() f.scripts.OnMouseUp(f, "RightButton") end, "tracker")
	Menu(function() f.titleHit.scripts.OnMouseUp(f.titleHit, "RightButton") end, "tracker")
	WOW.lastMenu = nil
	f.scripts.OnMouseUp(f, "LeftButton")
	eq(WOW.lastMenu, nil, "a left click: no menu")
	look.showTitle = false; ns.ConfigUI.LookChanged(); WOW.Advance(1)
	check(not f.gear:IsVisible(), "no title: no cog")
	row, b = Line(MONGOOSE)
	Menu(function() RightClick(b) end, "tracker")

	-- its tooltip: the gesture, without a cog only
	local said, Add = {}, GameTooltip.AddLine
	GameTooltip.AddLine = function(self, t, ...) said[#said + 1] = t; return Add(self, t, ...) end
	local function Says() said = {}; T.RowTooltip(row); for _, t in ipairs(said) do if t == "Right-click: menu" then return true end end return false end
	check(Says(), "no cog: the gesture told")
	look.showTitle = true; ns.ConfigUI.LookChanged(); WOW.Advance(1)
	row = Line(MONGOOSE)
	check(not Says(), "its cog shown: not told")
	look.compact = true; ns.ConfigUI.LookChanged(); WOW.Advance(1)
	row = Line(MONGOOSE)
	check(Says(), "compact: told")
	GameTooltip.AddLine = Add

	-- a fight: the buttons hidden, the line itself
	WOW.state.combat = true; WOW.Fire("PLAYER_REGEN_DISABLED"); WOW.Advance(0.1)
	row = Line(MONGOOSE)
	Menu(function() row.scripts.OnMouseUp(row, "RightButton") end, "compact")
	WOW.state.combat = false; WOW.Fire("PLAYER_REGEN_ENABLED"); WOW.Advance(1)
	ns.ConfigUI.OpenSettings, ns.Rebuff.ScreenRect = Open, rect
end
