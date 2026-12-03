-- ShConsums - Widgets
-- Small UI helpers shared by the tracker and the configuration window.
local _, ns = ...

local W = {}
ns.Widgets = W

function W.Button(parent, text, width, height)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(width or 80, height or 22)
	b:SetText(text)
	return b
end

function W.Check(parent, label, onClick)
	local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	cb:SetSize(24, 24)
	cb.label = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	cb.label:SetPoint("LEFT", cb, "RIGHT", 2, 0)
	cb.label:SetText(label)
	cb:SetHitRectInsets(0, -((cb.label:GetStringWidth() or 60) + 4), 0, 0)
	if onClick then cb:SetScript("OnClick", function(self) onClick(self:GetChecked() and true or false) end) end
	return cb
end

function W.Text(parent, template, text)
	local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlightSmall")
	if text then fs:SetText(text) end
	return fs
end

function W.ItemTooltip(owner, itemID, extra)
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	if GameTooltip.SetItemByID then GameTooltip:SetItemByID(itemID) else GameTooltip:SetHyperlink("item:" .. itemID) end
	for _, line in ipairs(extra or {}) do GameTooltip:AddLine(line[1], line[2] or 1, line[3] or 1, line[4] or 1, true) end
	GameTooltip:Show()
end

function W.Color(hex, text) return "|cff" .. hex .. text .. "|r" end

-------------------------------------------------------------------------------
-- Menus (Blizzard Menu API), opened under their button; a second click on
-- the same button closes the menu. Blizzard closes an open menu on any mouse
-- down outside it, before the button's OnClick: a click arriving right after
-- the menu of the same button closed is that toggle.
-------------------------------------------------------------------------------
local TOGGLE_WINDOW = 0.25
local openMenu, openOwner, closedOwner, closedAt

local function MenuClosed(owner)
	if openOwner == owner then
		closedOwner, closedAt = owner, GetTime()
		openMenu, openOwner = nil, nil
	end
end

local function CanAnchorMenus()
	return MenuUtil.CreateRootMenuDescription and MenuVariants and MenuVariants.GetDefaultContextMenuMixin
		and Menu and Menu.GetManager and Menu.PopulateDescription and CreateAnchor
end

local function CloseOpenMenu()
	local manager = Menu and Menu.GetManager and Menu.GetManager()
	if manager and manager.CloseMenus then manager:CloseMenus()
	elseif openMenu and openMenu.Hide then openMenu:Hide() end
	openMenu, openOwner = nil, nil
end

-- force: open even if this button's menu was just closed (a reopen).
function W.OpenMenu(owner, generator, force)
	if not (MenuUtil and MenuUtil.CreateContextMenu) then
		return ns.Print("menus are not available on this client")
	end
	if force then
		CloseOpenMenu()
		closedOwner = nil
	end
	local isOpen = openOwner == owner and ((openMenu and openMenu.IsShown and openMenu:IsShown())
		or (not openMenu and Menu and Menu.GetManager and Menu.GetManager():IsAnyMenuOpen()))
	if isOpen then
		CloseOpenMenu()
		closedOwner = nil
		return
	end
	if closedOwner == owner and closedAt and GetTime() - closedAt < TOGGLE_WINDOW then
		closedOwner = nil
		return
	end
	if CanAnchorMenus() then
		local ok, result = pcall(function()
			local root = MenuUtil.CreateRootMenuDescription(MenuVariants.GetDefaultContextMenuMixin())
			if root.AddMenuReleasedCallback then root:AddMenuReleasedCallback(function() MenuClosed(owner) end) end
			Menu.PopulateDescription(generator, owner, root)
			return Menu.GetManager():OpenMenu(owner, root, CreateAnchor("TOPLEFT", owner, "BOTTOMLEFT", 0, -2)) or false
		end)
		if ok then
			openMenu, openOwner = result or nil, owner
			return result
		end
	end
	local menu = MenuUtil.CreateContextMenu(owner, generator)
	openMenu, openOwner = menu, owner
	if menu and menu.HookScript then menu:HookScript("OnHide", function() MenuClosed(owner) end) end
	return menu
end

-- Rebuilds an open menu whose content depends on an option just changed
-- in it (a filter): called from the entry's callback, whose return value
-- (MenuResponse.CloseAll) closes the menu; it opens again on the next frame.
function W.ReopenMenu(owner, generator)
	C_Timer.After(0, function() W.OpenMenu(owner, generator, true) end)
	return MenuResponse and MenuResponse.CloseAll or nil
end

-- Toggles key in a set stored at holder[field]; an emptied set is removed.
function W.ToggleSet(holder, field, key)
	holder[field] = holder[field] or {}
	if holder[field][key] then holder[field][key] = nil else holder[field][key] = true end
	if next(holder[field]) == nil then holder[field] = nil end
end
