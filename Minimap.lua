-- ShConsums - Minimap
-- The addon's button by the minimap and its broker: LibDataBroker-1.1 and
-- LibDBIcon-1.0, the libraries minimap button collectors (SexyMap,
-- EllesmereUI's minimap, MinimapButtonButton...) and info bars (Titan
-- Panel, ChocolateBar, ElvUI) know. The broker's text: the active preset
-- and what is due. Hidden from the Settings tab (General). The game's addons
-- button by the minimap has the addon too (AddonCompartmentFunc in the toc).
local _, ns = ...
local L = ns.L -- the client's language (Locales.lua)

local Minimap = { name = "Minimap" }
ns.Minimap = Minimap

-- The active preset's name, or "no preset" (what is due: the tracker's).
function Minimap.Text()
	local p = ns.Presets.Active()
	return p and p.name or L["no preset"]
end

function Minimap.Tooltip(tooltip)
	tooltip:AddLine(ns.DISPLAY_NAME)
	tooltip:AddLine(Minimap.Text(), 1, 1, 1)
	local hidden = Minimap.AllHidden()
	if hidden then tooltip:AddLine(L["Tracker and rebuff button hidden"], 1, 0.6, 0.2) end
	tooltip:AddLine(hidden and L["Click: presets. Right-click: show the tracker and the button."]
		or L["Click: presets. Right-click: hide the tracker and the button."], 0.6, 0.6, 0.6)
end

-- Click: the window on its Presets tab (closed when already there).
-- Right-click: the tracker and the rebuff button hidden or shown.
function Minimap.OnClick(_, button)
	if button == "RightButton" then return Minimap.ToggleTracker() end
	local ConfigUI = ns.ConfigUI
	local f = ConfigUI.frame
	if f and f:IsShown() and ConfigUI.page == 1 then return f:Hide() end
	ConfigUI.Show()
	ConfigUI.SelectPage(1)
end

function Minimap.AllHidden() return ns.TrackerHidden() and ns.ButtonHidden() end

-- Hides both the tracker and the rebuff button (this character), or shows
-- both when both are hidden. Each is also set on its own in the settings.
function Minimap.ToggleTracker()
	local hide = not Minimap.AllHidden()
	ns.SetHidden(hide, hide)
	ns.Print(hide and L["tracker and rebuff button hidden (right-click the minimap button or /prep show)"]
		or L["tracker and rebuff button shown"])
end

-- Shown or hidden from the setting (account-wide, with its place).
function Minimap.SetShown(shown)
	ns.settings.minimap.hide = not shown
	local icon = Minimap.icon
	if not icon then return end
	if shown then icon:Show("ShConsums") else icon:Hide("ShConsums") end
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
	-- the broker's text follows the tracker
	local function update()
		if Minimap.object then Minimap.object.text = Minimap.Text() end
	end
	ns.Tracker.Listen(update)
	ns.Presets.Listen(update)
	update()
end
ns.RegisterModule(Minimap)
