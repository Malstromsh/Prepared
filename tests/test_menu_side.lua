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
	MenuVariants = { GetDefaultContextMenuMixin = function() return {} end }
	MenuUtil.CreateRootMenuDescription = function() return {} end
	CreateAnchor = function(...) return { ... } end
	Menu = {
		PopulateDescription = function(generator, owner) create(owner, generator); root = WOW.lastMenu end,
		GetManager = function()
			return { CloseMenus = function() end, IsAnyMenuOpen = function() return false end,
				OpenMenu = function(_, _, _, a) anchor = a; return CreateFrame("Frame") end }
		end,
	}

	-- a submenu shown as the game does: to the right, then the initializers
	local function Submenu(text)
		for _, entry in ipairs(root.children) do
			if entry.entry.text == text then
				local frame, menu, flipped = CreateFrame("Button"), CreateFrame("Frame"), false
				frame.arrow = { SetTexCoord = function(_, l, r) flipped = l > r end }
				for _, fn in ipairs(entry.initializers or {}) do fn(frame, entry, CreateFrame("Frame")) end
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
		eq(Submenu("Put away"), sub, label .. ": Put away")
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
end
