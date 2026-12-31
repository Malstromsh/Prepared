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
	-- at: where it opens (the cog, the overlay), "cursor": a point of its own
	local function Menu(what, section, at)
		WOW.lastMenu = nil
		what()
		local m = WOW.lastMenu
		check(m and WOW.MenuEntry("Lock tracker"), "the tracker's menu: " .. section)
		if not m then return end
		if at == "cursor" then
			check(m.owner ~= f.gear and m.owner ~= f.mover and m.owner:IsVisible(), "at the cursor: " .. section)
		else
			eq(m.owner, at, "where the cog opens it: " .. section)
		end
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
	WOW.cursorX, WOW.cursorY = 300, 200
	Menu(function() eq(RightClick(b), nil, "nothing used") end, "compact", "cursor")
	local anchor = WOW.lastMenu.owner
	local pt = anchor.point or {}
	check(pt[1] == "BOTTOMLEFT" and pt[4] == 300 and pt[5] == 200, "placed from the cursor")
	-- a box in it hides the line: the menu built again stays at the cursor
	WOW.MenuClick("Only show missing buffs"); WOW.Advance(0.1)
	eq(WOW.lastMenu.owner, anchor, "built again: still at the cursor")
	look.onlyDue = false; ns.ConfigUI.LookChanged(); WOW.Advance(1)
	eq(ns.Rebuff.lastId, was, "nothing used: no last use")
	-- unlocked: the overlay, as before
	s.compactLocked = false; T.Refresh()
	check(f.mover:IsShown(), "unlocked: the overlay")
	Menu(function() f.mover:Click("RightButton") end, "compact", f.mover)
	row, b = Line(MONGOOSE)
	Menu(function() RightClick(b) end, "compact", f.mover)

	-- a list: a line, the frame, the title; the title hidden too
	look.compact = false; ns.ConfigUI.LookChanged(); WOW.Advance(1)
	row, b = Line(MONGOOSE)
	Menu(function() RightClick(b) end, "tracker", f.gear)
	Menu(function() f.scripts.OnMouseUp(f, "RightButton") end, "tracker", f.gear)
	Menu(function() f.titleHit.scripts.OnMouseUp(f.titleHit, "RightButton") end, "tracker", f.gear)
	WOW.lastMenu = nil
	f.scripts.OnMouseUp(f, "LeftButton")
	eq(WOW.lastMenu, nil, "a left click: no menu")
	look.showTitle = false; ns.ConfigUI.LookChanged(); WOW.Advance(1)
	check(not f.gear:IsVisible(), "no title: no cog")
	row, b = Line(MONGOOSE)
	Menu(function() RightClick(b) end, "tracker", "cursor")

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
	Menu(function() row.scripts.OnMouseUp(row, "RightButton") end, "compact", "cursor")
	WOW.state.combat = false; WOW.Fire("PLAYER_REGEN_ENABLED"); WOW.Advance(1)
	ns.ConfigUI.OpenSettings, ns.Rebuff.ScreenRect = Open, rect
end
