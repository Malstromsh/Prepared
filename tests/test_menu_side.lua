-- The minimap button's menu and its submenus open toward the middle of the
-- screen, the arrows pointing where they open; the addon compartment too.
function RUN()
	login()
	local ns = ShConsums
	local p = ns.Presets.New("Raid")
	ns.Presets.AddItem(p, 13452)
	WOW.state.bags[13452] = 1
	UIParent.GetCenter = function() return 960, 540 end
	UIParent.GetEffectiveScale = function() return 1 end

	-- the game's anchored menus: the description built, the place recorded
	local create, root, anchor = MenuUtil.CreateContextMenu
	local opened, menuWidth, lastOpened = 0, nil, nil
	MenuVariants = { GetDefaultContextMenuMixin = function() return {} end }
	MenuUtil.CreateRootMenuDescription = function() return {} end
	CreateAnchor = function(...) return { ... } end
	Menu = {
		PopulateDescription = function(generator, owner) create(owner, generator); root = WOW.lastMenu end,
		GetManager = function()
			return { CloseMenus = function() end, IsAnyMenuOpen = function() return false end,
				OpenMenu = function(_, _, _, a)
					anchor, opened = a, opened + 1
					local m = CreateFrame("Frame")
					m.width = menuWidth
					m.GetEffectiveScale = function() return 1 end
					lastOpened = m
					return m
				end }
		end,
	}

	-- an entry drawn as the game does: its box, its text, its arrow on the
	-- right, then the initializers
	local function Region(...)
		local r = CreateFrame("Texture")
		r.GetPoint = function(self) return unpack(self.point) end
		r.SetTexCoord = function(self, l, right) self.flipped = l > right end
		r:SetPoint(...)
		return r
	end
	local function Entry(entry)
		local frame, kind = CreateFrame("Button"), entry.entry.kind
		frame.AttachTexture = function(self) self.spacer = Region("CENTER"); return self.spacer end
		if kind == "checkbox" then
			frame.leftTexture1 = Region("LEFT", frame, "LEFT", 0, 0)
			frame.fontString = Region("LEFT", frame.leftTexture1, "RIGHT", 2, 0)
		elseif kind ~= "divider" then
			frame.fontString = Region("LEFT", frame, "LEFT", 0, 0)
		end
		if entry:HasElements() then frame.arrow = Region("RIGHT", frame, "RIGHT", 0, 0) end
		for _, fn in ipairs(entry.initializers or {}) do eq(fn(frame, entry, CreateFrame("Frame")), nil, "its size left to the game") end
		return frame
	end
	-- every entry of the menu: all set back by the arrow, or none
	local function Aligned(left, label)
		for _, entry in ipairs(root.children) do
			local frame, name = Entry(entry), label .. ", " .. (entry.entry.text or "divider")
			local content = frame.leftTexture1 or frame.fontString
			if content then eq(content.point[4], left and 16 or 0, name .. ": set back") end
			if frame.leftTexture1 then check(frame.fontString.point[2] == frame.leftTexture1 and frame.fontString.point[4] == 2, name .. ": the text by its box") end
			if frame.arrow then
				eq(frame.arrow.point[1], left and "LEFT" or "RIGHT", name .. ": the arrow's side")
				local n = 0
				for _ in pairs(frame.arrow.points) do n = n + 1 end
				eq(n, 1, name .. ": the arrow's one anchor")
			end
			eq(frame.spacer ~= nil, left and content ~= nil and not frame.arrow, name .. ": the arrow's room counted")
			if frame.spacer then eq(frame.spacer.point[1], "LEFT", name .. ": at the edge") end
		end
	end

	-- a submenu shown as the game does: to the right, then the initializers
	local function Submenu(text)
		for _, entry in ipairs(root.children) do
			if entry.entry.text == text then
				local frame, menu = Entry(entry), CreateFrame("Frame")
				local flipped = frame.arrow.flipped
				menu:SetPoint("TOPLEFT", frame, "TOPRIGHT")
				for _, child in ipairs(entry.children) do
					for _, fn in ipairs(child.initializers or {}) do fn(CreateFrame("Button"), child, menu) end
				end
				check(menu.point[2] == frame, text .. ": anchored to its entry")
				local n = 0
				for _ in pairs(menu.points) do n = n + 1 end
				eq(n, 1, text .. ": one anchor")
				return menu.point[1] .. " " .. menu.point[3] .. (flipped and " <" or " >")
			end
		end
		error("no entry " .. text)
	end
	local function At(x, y, scale)
		local b = CreateFrame("Button")
		b.GetCenter = function() return x, y end
		b.GetEffectiveScale = function() return scale or 1 end
		return b
	end
	local function Look(owner, main, sub, label)
		ns.Minimap.OnClick(owner, "RightButton")
		eq(anchor[1] .. " " .. anchor[3] .. " " .. anchor[5], main, label .. ": the menu")
		check(anchor[2] == owner, label .. ": under its owner")
		eq(Submenu("Prepare"), sub, label .. ": Prepare")
		Aligned(sub:find("<", 1, true) ~= nil, label)
	end
	local LEFT, RIGHT = "TOPRIGHT TOPLEFT <", "TOPLEFT TOPRIGHT >"
	Look(At(1800, 1000), "TOPRIGHT BOTTOMRIGHT -2", LEFT, "top right")
	Look(At(100, 1000), "TOPLEFT BOTTOMLEFT -2", RIGHT, "top left")
	Look(At(1800, 100), "BOTTOMRIGHT TOPRIGHT 2", LEFT, "bottom right")
	Look(At(100, 100), "BOTTOMLEFT TOPLEFT 2", RIGHT, "bottom left")
	Look(At(1200, 900, 0.7), "TOPLEFT BOTTOMLEFT -2", RIGHT, "a smaller owner: its place on the screen")

	-- the addon compartment: the same, from its own place
	AddonCompartmentFrame = At(1850, 1040)
	ShConsums_OnAddonCompartmentClick("Prepared", "RightButton"); WOW.Advance(0.1)
	check(anchor[2] == AddonCompartmentFrame and anchor[1] == "TOPRIGHT", "compartment: the menu to the left")
	eq(Submenu("Prepare"), LEFT, "compartment: its submenus too")

	-- the other menus (a window's cog): as before
	ns.Widgets.OpenMenu(At(1800, 100), ns.Minimap.Menu)
	eq(anchor[1] .. " " .. anchor[3], "TOPLEFT BOTTOMLEFT", "another menu: under its button")
	eq(Submenu("Prepare"), RIGHT, "its submenus left to the game")

	-- no entry with a submenu: nothing set back
	ns.Widgets.OpenMenu(At(1800, 1000), function(_, r) r:CreateButton("One") end, nil, true)
	Aligned(false, "no submenu")

	-- beside what it changes: outside the frame, level with it, on the right
	-- when it fits there (its submenus too), else on the left; past those
	-- around it that stick out on that side
	UIParent.GetRight = function() return 1920 end
	local function Box(x, y, left, right)
		local b = At(x, y)
		b.GetLeft, b.GetRight = function() return left end, function() return right end
		return b
	end
	local function Beside(window, others, main, x, label, width)
		local cog = At(0, 0) -- a width of its own
		menuWidth = width or 200
		ns.Widgets.OpenMenu(cog, ns.Minimap.Menu, true, true, function() return window, unpack(others) end)
		eq(anchor[1] .. " " .. anchor[3] .. " " .. anchor[4] .. " " .. anchor[5], main .. " " .. x .. " 0", label .. ": the menu")
		check(anchor[2] == window, label .. ": anchored to the window")
		eq(Submenu("Prepare"), main:match("^%u+RIGHT ") and LEFT or RIGHT, label .. ": its submenus on its side")
	end
	Beside(Box(200, 900, 100, 300), {}, "TOPLEFT TOPRIGHT", 2, "room on the right")
	-- room for the menu and its submenus (120 kept before one is measured)
	Beside(Box(1400, 900, 1300, 1500), {}, "TOPLEFT TOPRIGHT", 2, "on the right half, room enough")
	Beside(Box(1700, 900, 1600, 1800), {}, "TOPRIGHT TOPLEFT", -2, "no room on the right")
	Beside(Box(1550, 900, 1450, 1650), {}, "TOPRIGHT TOPLEFT", -2, "room for the menu, not its submenus")
	Beside(Box(1550, 900, 1450, 1650), {}, "TOPLEFT TOPRIGHT", 2, "a narrower menu fits", 100)
	Beside(Box(200, 200, 100, 300), {}, "BOTTOMLEFT BOTTOMRIGHT", 2, "bottom: level with its bottom")
	Beside(Box(1700, 200, 1600, 1800), {}, "BOTTOMRIGHT BOTTOMLEFT", -2, "bottom, no room")
	-- a docked button sticking out: the menu past it, or on the other side
	Beside(Box(200, 900, 100, 300), { Box(320, 900, 310, 350) }, "TOPLEFT TOPRIGHT", 52, "docked on the right")
	Beside(Box(1500, 900, 1400, 1600), { Box(1630, 900, 1610, 1850) }, "TOPRIGHT TOPLEFT", -2, "docked on the right, no room past it")
	Beside(Box(1700, 900, 1600, 1800), { Box(1570, 900, 1550, 1590) }, "TOPRIGHT TOPLEFT", -52, "docked on the left, no room on the right")
	-- only those level with the menu: a button under the tracker, its menu
	-- beside the button, not past the tracker above it
	local function Tall(box, top, bottom) box.GetTop, box.GetBottom = function() return top end, function() return bottom end; return box end
	local button = Tall(Box(125, 900, 100, 150), 920, 880)
	Beside(button, { Tall(Box(200, 1000, 100, 300), 1060, 930) }, "TOPLEFT TOPRIGHT", 2, "under the tracker: beside the button")
	Beside(button, { Tall(Box(200, 800, 100, 300), 870, 730) }, "TOPLEFT TOPRIGHT", 152, "above the tracker: past it")
	local hidden = Box(320, 900, 310, 350)
	hidden.IsVisible = function() return false end
	Beside(Box(200, 900, 100, 300), { hidden }, "TOPLEFT TOPRIGHT", 2, "a hidden one")
	-- its width known: opened once, on the left at once
	local window, cog = Box(1700, 900, 1600, 1800), At(0, 0)
	menuWidth = 200
	ns.Widgets.OpenMenu(cog, ns.Minimap.Menu, true, true, function() return window end)
	opened = 0
	ns.Widgets.OpenMenu(cog, ns.Minimap.Menu, true, true, function() return window end)
	eq(opened, 1, "its width known: opened once")
	eq(anchor[1], "TOPRIGHT", "its width known: on the left")
	-- its submenus measured once shown: the widest kept for the next time
	local function ShowSubmenus(width)
		for _, entry in ipairs(root.children) do
			if entry:HasElements() then
				local first, menu = entry.children[1], CreateFrame("Frame")
				menu.width, menu.GetEffectiveScale = width, function() return 1 end
				for _, fn in ipairs(first.initializers or {}) do fn(CreateFrame("Button"), first, menu) end
			end
		end
		WOW.Advance(0.1)
	end
	local narrow, wide, ample = At(0, 0), At(0, 0), Box(1550, 900, 1450, 1650)
	menuWidth = 200
	ns.Widgets.OpenMenu(narrow, ns.Minimap.Menu, true, true, function() return ample end)
	eq(anchor[1], "TOPRIGHT", "a submenu not measured: room kept")
	ns.Widgets.OpenMenu(wide, ns.Minimap.Menu, true, true, function() return Box(200, 900, 100, 300) end)
	ShowSubmenus(300)
	ns.Widgets.OpenMenu(wide, ns.Minimap.Menu, true, true, function() return Box(1400, 900, 1300, 1500) end)
	eq(anchor[1], "TOPRIGHT", "a wide submenu seen: on the left where a narrow one fits")
	ns.Widgets.OpenMenu(narrow, ns.Minimap.Menu, true, true, function() return Box(200, 900, 100, 300) end)
	ShowSubmenus(50)
	ns.Widgets.OpenMenu(narrow, ns.Minimap.Menu, true, true, function() return ample end)
	eq(anchor[1], "TOPLEFT", "narrow submenus seen: room for them on the right")

	-- not measured yet when opened: placed again on the next frame
	local fresh = At(0, 0)
	menuWidth = 0
	ns.Widgets.OpenMenu(fresh, ns.Minimap.Menu, true, true, function() return window end)
	eq(anchor[1], "TOPLEFT", "not measured: on the right first")
	lastOpened.width = 200
	WOW.Advance(0.1)
	eq(anchor[1], "TOPRIGHT", "measured on the next frame: on the left")

	-- the tracker's: a right-click at the cursor opens it beside the tracker too
	local t = ns.TrackerUI.frame
	t.GetCenter, t.GetEffectiveScale = function() return 1700, 900 end, function() return 1 end
	t.gear.IsVisible = function() return false end
	t.mover.IsVisible = function() return false end
	ns.Widgets.OpenMenu(At(0, 0), function() end, true) -- whatever was open, closed
	ns.TrackerUI.RightClick()
	check(anchor[2] == t and anchor[1] == "TOPLEFT" and anchor[3] == "TOPRIGHT", "right-click: beside the tracker, not at the cursor")

	-- Craft or buy's cog: beside its window, as the tracker's, never over it
	local id
	for k in pairs(ns.RECIPES) do id = k; break end
	ns.CraftUI.Open(id)
	local craft = ns.CraftUI.frame
	local function Place(f, x, left, right)
		f.GetCenter, f.GetEffectiveScale = function() return x, 900 end, function() return 1 end
		f.GetLeft, f.GetRight = function() return left end, function() return right end
		f.GetTop, f.GetBottom = function() return 1000 end, function() return 800 end
	end
	local function Cog(f, main, x, label)
		menuWidth = 200
		ns.Widgets.OpenMenu(At(0, 0), function() end, true) -- whatever was open, closed
		f.gear:Click()
		eq(anchor[1] .. " " .. anchor[3] .. " " .. anchor[4], main .. " " .. x, label .. ": the menu")
		check(anchor[2] == f, label .. ": anchored to the window")
	end
	Place(craft, 200, 100, 300)
	Cog(craft, "TOPLEFT TOPRIGHT", 2, "Craft or buy, room on the right")
	Place(craft, 1700, 1600, 1800)
	Cog(craft, "TOPRIGHT TOPLEFT", -2, "Craft or buy, no room on the right")

	-- the Bank window docked to the game's bank on its left: its menu past it
	BankFrame = CreateFrame("Frame", "BankFrame"); BankFrame:Show()
	WOW.bankOpen = true; WOW.Fire("BANKFRAME_OPENED"); WOW.Advance(1); ns.TransferUI.Open(); WOW.Advance(1)
	local bank, host = ns.TransferUI.frame, ns.TransferUI.Window("bank")
	check(host ~= nil and ns.TransferUI.Docked(), "the Bank window docked to the game's")
	if host then
		Place(host, 1500, 1350, 1650)
		host.IsVisible = function() return true end
		Place(bank, 1750, 1655, 1850)
		Cog(bank, "TOPRIGHT TOPLEFT", -307, "Bank, no room on the right: past the game's bank")
	end
end
