-- ShConsums - TransferUI
-- The windows of the bank and of the mail, the game's or another addon's:
-- which one is in sight, for the tracker to sit beside it. No addon is
-- needed: an unknown window is only not recognized.
local _, ns = ...
local L = ns.L -- the client's language (Locales.lua)

local TransferUI = { name = "TransferUI" }
ns.TransferUI = TransferUI

-- By their global names, the one to prefer first: an addon's, then the
-- game's. Opened or not is told by the game's events (Stock.bankOpen,
-- Stock.mailOpen), never by these.
local WINDOWS = {
	bank = {
		"EUI_BankFrame", -- EllesmereUI Bags
		"BagnonBank1", -- Bagnon (its other clients' version: not seen on Forever)
		"ElvUI_BankContainerFrame", -- ElvUI: name NOT checked, no installation to read it in
		"BankFrame",
	},
	mail = {
		"KPE_BandejaEntrada", "KPE_MarcoRedaccion", -- Kerzo Postal Suite: its inbox, the mail being written (over it)
		"OpenMailFrame", -- a mail being read, on the mailbox's right
		"MailFrame",
	},
}

-- In sight: Kerzo leaves the game's mailbox shown, at alpha 0, under its own.
local function InSight(f)
	if type(f) ~= "table" or not (f.IsVisible and f:IsVisible()) then return false end
	local alpha = f.GetEffectiveAlpha and tonumber(f:GetEffectiveAlpha())
	return alpha == nil or alpha > 0
end

-- Baganator's bank: a name by skin and by view, all in the list of the
-- windows Escape closes.
local function Baganator()
	for _, name in ipairs(UISpecialFrames or {}) do
		if type(name) == "string" and name:find("^Baganator_.*BankViewFrame") and InSight(rawget(_G, name)) then return _G[name] end
	end
end

-- Shown or hidden: the tracker follows. Hooked once, when first seen.
local hooked = {}
local function Follow(f)
	if hooked[f] or not f.HookScript then return f end
	hooked[f] = true
	local function Changed() ns.TrackerUI.RequestRefresh() end
	f:HookScript("OnShow", Changed)
	f:HookScript("OnHide", Changed)
	return f
end

-- The window in sight of the open bank ("bank") or mailbox ("mail"), or nil.
function TransferUI.Window(kind)
	if not (kind == "bank" and ns.Stock.bankOpen or kind == "mail" and ns.Stock.mailOpen) then return nil end
	local found = kind == "bank" and Baganator() or nil
	for _, name in ipairs(WINDOWS[kind]) do
		local f = rawget(_G, name)
		if type(f) == "table" then Follow(f) end
		if not found and InSight(f) then found = f end
	end
	return found and Follow(found)
end

-------------------------------------------------------------------------------
-- A line of the tracker, preparing: "5 bank" at the open bank, a click takes it.
-------------------------------------------------------------------------------
-- What a click on it takes from: "bank" or nil.
function TransferUI.Takes(d)
	if not d.prep or d.cache then return nil end
	if ns.Stock.bankOpen and (d.bank or 0) > 0 then return "bank" end
end

function TransferUI.RowClick(d)
	if TransferUI.Takes(d) == "bank" then ns.Transfer.TakeFromBank(d.id) end
end

-- What it adds to the line's tooltip.
function TransferUI.RowLines(d)
	local lines = {}
	if TransferUI.Takes(d) == "bank" then
		local _, missing = ns.Transfer.PlanBank(d.id)
		if missing > 0 then lines[1] = { L["Not enough bag room: %d more free slot(s) needed."]:format(missing), 1, 0.25, 0.25 }
		else lines[1] = { L["Click: take %d from bank"]:format(d.bank), 0.4, 0.87, 0.4 } end
	end
	return lines
end
