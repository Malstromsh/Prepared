-- A menu opened from what was hovered (a right-click, a click): its tooltip
-- hidden, never drawn over the menu (the game draws tooltips above menus); and
-- kept off it while the menu is open, back once it is closed.
local RUM = 21151

function SETUP()
	WOW.state.bags[RUM] = 5
	ShConsumsDB = { settings = { betaSeen = true, tipsSeen = true } }
end

function RUN()
	login()
	local ns = ShConsums
	local P, C = ns.Presets, ns.ConfigUI
	local p = P.New("Raid")
	P.AddItem(p, RUM).want = 5
	P.Force(p.id); WOW.Advance(1)
	local b = ShConsumsRebuffButton

	-- the rebuff button: hovered, then its right-click menu
	b.scripts.OnEnter(b)
	check(GameTooltip:IsShown(), "hovered: its tooltip")
	WOW.lastMenu = nil
	b.scripts.PostClick(b, "RightButton", false)
	check(WOW.lastMenu and WOW.MenuEntry("Lock rebuff button"), "right-click: its menu")
	check(not GameTooltip:IsShown(), "its tooltip hidden, not over the menu")
	b.scripts.OnLeave(b)

	-- the editor: the preset's icon, its activation
	C.Show(); C.SelectPage(1); C.selected = p.id; C.Refresh()
	local f = C.frame
	for what, owner in pairs({ ["the preset's icon"] = f.presetIcon, ["the activation"] = f.activation }) do
		ns.Widgets.OpenMenu(CreateFrame("Button"), function() end, true) -- whatever was open, closed
		owner.scripts.OnEnter(owner)
		check(GameTooltip:IsShown(), what .. ": its tooltip")
		owner:Click()
		check(WOW.lastMenu and not GameTooltip:IsShown(), what .. ": its menu, the tooltip hidden")
		if owner.scripts.OnLeave then owner.scripts.OnLeave(owner) end
	end

	-- its menu open: hovered again, no tooltip over it; closed, the tooltip back
	local create, menuFrame = MenuUtil.CreateContextMenu, nil
	MenuUtil.CreateContextMenu = function(...)
		create(...)
		menuFrame = CreateFrame("Frame")
		menuFrame:Show()
		return menuFrame
	end
	ns.Widgets.OpenMenu(CreateFrame("Button"), function() end, true)
	b.scripts.PostClick(b, "RightButton", false)
	check(menuFrame and menuFrame:IsShown() and ns.Widgets.MenuOpenFor(b), "its menu open")
	b.scripts.OnEnter(b)
	check(not GameTooltip:IsShown(), "hovered again, its menu open: no tooltip")
	b.scripts.OnLeave(b)
	menuFrame:Hide()
	b.scripts.OnEnter(b)
	check(GameTooltip:IsShown(), "its menu closed: the tooltip back")
	b.scripts.OnLeave(b)
	MenuUtil.CreateContextMenu = create
	check(not chatContains("error in"), "no error")
end
