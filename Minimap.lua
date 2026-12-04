-- ShConsums - Minimap
-- The addon's button by the minimap and its broker: LibDataBroker-1.1 and
-- LibDBIcon-1.0, the libraries minimap button collectors (SexyMap,
-- EllesmereUI's minimap, MinimapButtonButton...) and info bars (Titan
-- Panel, ChocolateBar, ElvUI) know. The broker's text: the active preset
-- and what is due. Hidden from the Settings tab (General). The game's addons
-- button by the minimap has the addon too (AddonCompartmentFunc in the toc).
local _, ns = ...

local Minimap = { name = "Minimap" }
ns.Minimap = Minimap

local DUE = { missing = true, low = true, other = true }

-- "Raid: 2 due", "Raid: all up", "no preset".
function Minimap.Text()
	local p = ns.Presets.Active()
	if not p then return "no preset" end
	local due = 0
	for _, row in ipairs(ns.Tracker.Rows(p)) do
		if DUE[row.state] then due = due + 1 end
	end
	return p.name .. ": " .. (due > 0 and (due .. " due") or "all up")
end

function Minimap.Tooltip(tooltip)
	tooltip:AddLine(ns.DISPLAY_NAME)
	tooltip:AddLine(Minimap.Text(), 1, 1, 1)
	tooltip:AddLine("Click: open. Right-click: settings.", 0.6, 0.6, 0.6)
end

function Minimap.OnClick(_, button)
	local ConfigUI = ns.ConfigUI
	if button == "RightButton" then
		ConfigUI.Show()
		ConfigUI.SelectPage(ConfigUI.PAGE_SETTINGS)
	else
		ConfigUI.Toggle()
	end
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
