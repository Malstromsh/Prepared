-- ShConsums - Minimap
-- The addon's button by the minimap and its broker: LibDataBroker-1.1 and
-- LibDBIcon-1.0, the libraries minimap button collectors (SexyMap,
-- EllesmereUI's minimap, MinimapButtonButton...) and info bars (Titan
-- Panel, ChocolateBar, ElvUI) know. The broker's text: the active preset
-- and what is due. Hidden from the Settings tab (General). The game's addons
-- button by the minimap has the addon too (AddonCompartmentFunc in the toc).
local _, ns = ...
local L = ns.L -- the client's language (Locales.lua)
local W = ns.Widgets

local Minimap = { name = "Minimap" }
ns.Minimap = Minimap

-- The active preset's name, or "no preset" (what is due: the tracker's).
function Minimap.Text()
	local p = ns.Presets.Active()
	return p and p.name or L["no preset"]
end

-- What is hidden on this character, or nil.
local function HiddenText()
	local tracker, button = ns.TrackerHidden(), ns.ButtonHidden()
	if tracker and button then return L["Tracker and rebuff button hidden"] end
	return (tracker and L["Tracker hidden"]) or (button and L["Rebuff button hidden"]) or nil
end

function Minimap.Tooltip(tooltip)
	tooltip:AddLine(ns.DISPLAY_NAME)
	tooltip:AddLine(Minimap.Text(), 1, 1, 1)
	local hidden = HiddenText()
	if hidden then tooltip:AddLine(hidden, 1, 0.6, 0.2) end
	-- one line per click, as Details! and most minimap buttons
	tooltip:AddLine(L["Click: open presets"], 0.6, 0.6, 0.6)
	tooltip:AddLine(L["Right-click: menu"], 0.6, 0.6, 0.6)
end

-- Click: the window on its Presets tab (closed when already there).
-- Right-click: the menu.
function Minimap.OnClick(owner, button)
	if button == "RightButton" then
		GameTooltip:Hide()
		local tip = Minimap.icon and Minimap.icon.tooltip -- LibDBIcon's own
		if tip then tip:Hide() end
		return Minimap.OpenMenu(owner)
	end
	local ConfigUI = ns.ConfigUI
	local f = ConfigUI.frame
	if f and f:IsShown() and ConfigUI.page == 1 then return f:Hide() end
	ConfigUI.Show()
	ConfigUI.SelectPage(1)
end

-- An entry greyed in combat. (Its action checks again: a fight may start with the menu open.)
local function NotInCombat(entry, label) W.GreyEntry(entry, label, ns.InCombat() and L["Not during a fight"] or nil) end

-- The right-click's menu: the tracker and the rebuff button each on its own
-- (the Settings tab's boxes), the tracker's lock and click through, the active preset's light mode, Prepare, the Bank or Mail window.
function Minimap.Menu(_, root)
	local P = ns.Presets
	local p = P.Active()
	root:CreateTitle(ns.DISPLAY_NAME .. " " .. ns.VERSION)
	W.SettingsEntry(root)
	root:CreateCheckbox(L["Tracker"], function() return not ns.TrackerHidden() end,
		function() ns.SetHidden(not ns.TrackerHidden(), nil) end)
	NotInCombat(root:CreateCheckbox(L["Rebuff button"], function() return not ns.ButtonHidden() end, function()
		if not ns.InCombat() then ns.SetHidden(nil, not ns.ButtonHidden()) end
	end), L["Rebuff button"])
	-- to move it without the settings
	local s = ns.settings
	W.LockEntry(root, L["Lock tracker"], function() return s.trackerLocked and true or false end, function()
		if not ns.InCombat() then ns.TrackerUI.SetLocked(not s.trackerLocked) end
	end, ns.InCombat() and L["Not during a fight"] or ns.TrackerUI.LockGreyed()
		or ns.TrackerHidden() and L["Tracker hidden"] or nil)
	-- in a fight too: nothing protected changes then
	local through = root:CreateCheckbox(L["Click through tracker"], function() return ns.Look().clickThrough and true or false end,
		function() ns.TrackerUI.SetClickThrough(not ns.Look().clickThrough) end)
	if ns.TrackerHidden() then W.GreyEntry(through, L["Click through tracker"], L["Tracker hidden"])
	else W.ExplainEntry(through, L["Click through tracker"], ns.TrackerUI.CLICK_THROUGH_TEXT) end
	if P.HasLight(p) then
		NotInCombat(root:CreateCheckbox(L["Light mode"], function() return P.LightMode(p) end, function()
			if not ns.InCombat() and P.HasLight(p) then P.ToggleLight(p) end
		end), L["Light mode"])
	end
	-- any preset: none is active in town after a raid
	if P.Preparing() then root:CreateButton(L["Stop preparing"], function() P.SetPreparing(nil) end)
	elseif #P.Mine() > 0 then ns.ConfigUI.PrepareMenu(root) end
	-- at the open bank or mailbox: its window
	local kind = ns.TransferUI.Kind()
	if kind then root:CreateButton(kind == "bank" and L["Bank window"] or L["Mail window"], function() ns.TransferUI.Open() end) end
	root:CreateDivider()
	-- already hidden: the menu opened from a broker bar or the addon compartment
	if ns.settings.minimap.hide then
		root:CreateButton(L["Show minimap button"], function() Minimap.SetShown(true) end)
		return
	end
	local hide = root:CreateButton(L["Hide minimap button"], function() Minimap.SetShown(false) end)
	if hide and hide.SetTooltip then
		hide:SetTooltip(function(tooltip)
			tooltip:SetText(L["Hide minimap button"])
			tooltip:AddLine(L["Back with /prep minimap, or in Settings (Show minimap button)."], 1, 1, 1, true)
		end)
	end
end

-- Its lock depends on the tracker's box, and its padlock on itself.
local menu = W.StaysOpen(Minimap.Menu, function() return tostring(ns.TrackerHidden()) .. tostring(ns.settings.trackerLocked) .. tostring(ns.Look().clickThrough) end, nil, true)
function Minimap.OpenMenu(owner) return W.OpenMenu(owner, menu, nil, true) end

-- The broker's text, and the icon greyed while the tracker or the rebuff
-- button is hidden.
function Minimap.Update()
	if Minimap.object then Minimap.object.text = Minimap.Text() end
	local button = Minimap.icon and Minimap.icon:GetMinimapButton("ShConsums")
	if button and button.icon and button.icon.SetDesaturated then button.icon:SetDesaturated(HiddenText() ~= nil) end
end

-- Shown or hidden from the setting (account-wide, with its place).
function Minimap.SetShown(shown)
	ns.settings.minimap.hide = not shown
	local icon = Minimap.icon
	if icon and shown then icon:Show("ShConsums") elseif icon then icon:Hide("ShConsums") end
	ns.ConfigUI.RefreshSettings() -- its box
end

function Minimap.OnLogin()
	ns.settings.minimap = ns.settings.minimap or { hide = false }
	local ldb = LibStub and LibStub("LibDataBroker-1.1", true)
	if not ldb then return end
	Minimap.object = ldb:NewDataObject("ShConsums", {
		type = "data source",
		label = ns.DISPLAY_NAME,
		text = ns.DISPLAY_NAME,
		icon = ns.ICON,
		OnClick = Minimap.OnClick,
		OnTooltipShow = Minimap.Tooltip,
	})
	local icon = LibStub("LibDBIcon-1.0", true)
	if icon and Minimap.object then
		Minimap.icon = icon
		icon:Register("ShConsums", Minimap.object, ns.settings.minimap)
	end
	-- the broker follows the tracker (and ns.SetHidden)
	ns.Tracker.Listen(Minimap.Update)
	ns.Presets.Listen(Minimap.Update)
	Minimap.Update()
end
ns.RegisterModule(Minimap)
