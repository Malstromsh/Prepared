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
-- A line of the tracker, preparing: "5 bank" at the open bank, "5 mail" at the
-- open mailbox, a click takes them.
-------------------------------------------------------------------------------
-- What a click on it takes from: "bank", "mail" or nil.
function TransferUI.Takes(d)
	if not d.prep or d.cache then return nil end
	if ns.Stock.bankOpen and (d.bank or 0) > 0 then return "bank" end
	if ns.Stock.mailOpen and (d.mail or 0) > 0 then return "mail" end
end

-- At the mailbox, the surplus too: the line says how many, the click accepts it.
function TransferUI.RowClick(d)
	local from = TransferUI.Takes(d)
	if from == "bank" then ns.Transfer.TakeFromBank(d.id)
	elseif from == "mail" then ns.Transfer.TakeFromMail(d.id, true) end
end

local GREEN, RED = { 0.4, 0.87, 0.4 }, { 1, 0.25, 0.25 }
local SOON = 3 -- days: an expiring mail is told under that

-- What it adds to the line's tooltip.
function TransferUI.RowLines(d)
	local lines, from = {}, TransferUI.Takes(d)
	local function Add(text, color) lines[#lines + 1] = { text, color[1], color[2], color[3] } end
	if from then
		local n, missing, _ = d.bank, nil, nil
		if from == "bank" then _, missing = ns.Transfer.PlanBank(d.id)
		else
			_, missing = ns.Transfer.PlanMail(d.id, true)
			n = ns.Transfer.MailTotal(d.id, d.mail)
		end
		if n == 0 then Add(L["Cash on delivery: to take by hand."], { 1, 0.6, 0.2 })
		elseif missing > 0 then Add(L["Not enough bag room: %d more free slot(s) needed."]:format(missing), RED)
		else Add((from == "bank" and L["Click: take %d from bank"] or L["Click: take %d from mail"]):format(n), GREEN) end
	end
	local key = (d.mail or 0) > 0 and ns.CharKey() or (d.theirMail or 0) > 0 and ns.Presets.PreparingFor() or nil
	local days = key and ns.Stock.MailDays(key, d.id)
	if days and days < SOON then
		Add(days < 1 and L["This mail expires in less than a day."] or L["This mail expires in %d day(s)."]:format(math.floor(days)), { 0.7, 0.7, 0.7 })
	end
	return lines
end
