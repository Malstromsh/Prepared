-- ShConsums - TransferUI
-- The button of the open bank or mailbox, only in a mode (preparing, putting away), on its
-- window or in the tracker's footer. The windows, the game's or another
-- addon's: which one is in sight, for the tracker to sit beside it too. No addon is
-- needed: an unknown window is only not recognized.
local _, ns = ...
local L = ns.L -- the client's language (Locales.lua)
local W = ns.Widgets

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

-- The recipient and the subject of the mail being filled, in the window that
-- sends it: the game's and, when it is in use, Kerzo Postal Suite's own, which
-- sends from its own boxes. Opened empty when it is not yet (before anything is
-- attached: opening it empties the mail); without them, the game's only.
function TransferUI.WriteMail(to, subject)
	if SendMailNameEditBox then SendMailNameEditBox:SetText(to) end
	if SendMailSubjectEditBox then SendMailSubjectEditBox:SetText(subject) end
	local kerzo = rawget(_G, "KPE_MarcoRedaccion")
	if type(kerzo) ~= "table" or not (InSight(kerzo) or InSight(rawget(_G, "KPE_BandejaEntrada"))) then return end
	if not InSight(kerzo) and type(kerzo.AbrirNuevo) == "function" then pcall(kerzo.AbrirNuevo, kerzo) end
	for name, text in pairs({ KPE_InputPara = to, KPE_InputAsunto = subject }) do
		local box = rawget(_G, name)
		if type(box) == "table" and type(box.SetText) == "function" then pcall(box.SetText, box, text) end
	end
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

-------------------------------------------------------------------------------
-- The button: one at a time, as the bank and the mailbox are never open
-- together. Above the window in sight (its tabs are often under it), else in
-- the tracker's footer, which always works.
-------------------------------------------------------------------------------
local ORANGE = { 1, 0.6, 0.2 }

local function Items(items)
	for _, item in ipairs(items) do GameTooltip:AddLine(item.n .. " " .. W.IconName(item.id), 0.8, 0.8, 0.8) end
end
local function Line(text, color) GameTooltip:AddLine(text, color[1], color[2], color[3], true) end
local function NoRoom(missing)
	if missing > 0 then Line(L["Not enough bag room: %d more free slot(s) needed."]:format(missing), RED) end
end

local ACTIONS = {
	takeBank = { window = "bank", text = L["Take from bank"],
		click = function() ns.Transfer.TakeFromBank() end,
		tip = function()
			local _, missing, items = ns.Transfer.PlanBank()
			Line(L["What the preset lacks, to the exact count:"], { 1, 1, 1 })
			Items(items)
			NoRoom(missing)
		end },
	takeMail = { window = "mail", text = L["Take from mail"],
		click = function() ns.Transfer.TakeFromMail() end,
		tip = function()
			local _, missing, items = ns.Transfer.PlanMail()
			Line(L["What the preset lacks, without a surplus:"], { 1, 1, 1 })
			Items(items)
			NoRoom(missing)
			-- what would pass the need: by its line only
			local taken = {}
			for _, item in ipairs(items) do taken[item.id] = item.n end
			for _, item in ipairs(ns.Transfer.MailItems()) do
				local _, extra = ns.Transfer.MailTotal(item.id, item.n)
				if extra > 0 and (taken[item.id] or 0) < item.n then
					Line(L["%s: too many in one go, click its line in the tracker."]:format(ns.Catalog.Name(item.id)), ORANGE)
				end
			end
		end },
	store = { window = "bank", text = L["Store"],
		click = function() ns.Transfer.Store() end,
		tip = function()
			local _, missing, items = ns.Transfer.PlanStore()
			Line(L["To the bank, all that your bags hold of the preset:"], { 1, 1, 1 })
			Items(items)
			if missing > 0 then Line(L["Not everything fits in the bank: %d more free slot(s) needed."]:format(missing), ORANGE) end
		end },
	fill = { window = "mail", text = L["Fill mail"],
		click = function()
			if ns.Stock.BankAlt() then ns.MailPrep.Fill() else ns.ConfigUI.OpenSettings() end
		end,
		tip = function()
			local items, _, _, key = ns.MailPrep.PlanAway()
			if not items then
				Line(L["No bank alt chosen yet: the character that keeps your consumables. Settings, General section, Bank alt."], ORANGE)
				Line(L["Click: open the settings"], GREEN)
				return
			end
			Line(L["To %s, your bank alt: its name, a subject, and all that your bags hold of the preset. You check, then click Send."]
				:format(ns.db.chars[key].name or key), { 1, 1, 1 })
			Items(items)
			if ns.MailPrep.More(items) then Line(L["More than one mail: the next one is filled once this one is sent."], { 0.7, 0.7, 0.7 }) end
		end },
}

-- The one to show now, or nil. None in a fight.
function TransferUI.Action()
	if ns.InCombat() then return nil end
	if ns.Presets.PuttingAway() then
		if ns.Stock.bankOpen then return #(select(3, ns.Transfer.PlanStore())) > 0 and "store" or nil end
		if not ns.Stock.mailOpen or ns.Stock.BankAlt() == ns.CharKey() then return nil end
		local items = ns.MailPrep.PlanAway()
		return (not items or #items > 0) and "fill" or nil
	end
	if not ns.Presets.Preparing() then return nil end
	if ns.Stock.bankOpen then return #(ns.Transfer.PlanBank()) > 0 and "takeBank" or nil end
	if ns.Stock.mailOpen then return #(ns.Transfer.PlanMail()) > 0 and "takeMail" or nil end
end

-- Putting away, what it does (the tooltips of Put away).
TransferUI.AWAY_TEXT = L["The tracker lists what your bags still hold of this preset, to store in the bank or to mail, until nothing is left, you stop or you enter an instance."]

-- Where an item being put away goes: { full text, color, short text }.
function TransferUI.AwayTo(id)
	local alt, mailOpen = ns.Stock.BankAlt(), ns.Stock.mailOpen
	if alt == ns.CharKey() then alt = nil end
	local name = alt and (ns.db.chars[alt].name or alt)
	local moves = ns.Catalog.Tradable(id) ~= false
	if mailOpen and not moves then return { L["Bound: it cannot be mailed, only stored in the bank"], "farm", L["cannot be mailed"] } end
	if mailOpen and name then return { L["To mail to %s"]:format(name), "mail", L["%s mail"]:format(name) } end
	if name and moves and not ns.Stock.bankOpen then
		return { L["To store in the bank, or to mail to %s"]:format(name), "bank", L["bank or %s"]:format(name) }
	end
	return { L["To store in the bank"], "bank", L["bank"] }
end

-- A button that does the action it was given last (SetAction).
function TransferUI.CreateButton(parent)
	local b = W.Button(parent, "", 80, 18)
	if b.SetNormalFontObject then b:SetNormalFontObject("GameFontNormalSmall") end
	if b.SetHighlightFontObject then b:SetHighlightFontObject("GameFontHighlightSmall") end
	local function Tip()
		local a = ACTIONS[b.action]
		if not a then return end
		W.TooltipAbove(b)
		GameTooltip:SetText(a.text)
		a.tip()
		GameTooltip:Show()
	end
	b:SetScript("OnClick", function() if ACTIONS[b.action] then ACTIONS[b.action].click() end end)
	b:SetScript("OnEnter", function() b.hover = true; Tip() end)
	b:SetScript("OnLeave", function() b.hover = nil; GameTooltip:Hide() end)
	b:SetScript("OnHide", function() if b.hover then b.hover = nil; GameTooltip:Hide() end end)
	function b:SetAction(key)
		b.action = key
		b:SetText(ACTIONS[key].text)
		if b.hover then Tip() end -- what is left, as it moves
	end
	b:Hide()
	return b
end

-- Before each redraw of the tracker: TransferUI.footer, the action its footer
-- must hold (nil: none, or on a window).
function TransferUI.Update()
	local key = TransferUI.Action()
	local host = key and TransferUI.Window(ACTIONS[key].window)
	TransferUI.footer = not host and key or nil
	local b = TransferUI.button
	if not host then
		if b then b:Hide() end
		return
	end
	if not b then
		b = TransferUI.CreateButton(UIParent)
		TransferUI.button = b
		b:SetHeight(22)
		b:SetClampedToScreen(true)
	end
	b:SetAction(key)
	b:ClearAllPoints()
	b:SetPoint("BOTTOMLEFT", host, "TOPLEFT", 0, 2)
	b:SetFrameStrata(host:GetFrameStrata())
	b:SetFrameLevel((tonumber(host:GetFrameLevel()) or 1) + 10)
	b:Show()
end

function TransferUI.OnLogin()
	-- (the bank opened or closed: Stock.Changed redraws, as for the bags)
	ns.On("PLAYER_REGEN_DISABLED", function() if TransferUI.button then TransferUI.button:Hide() end end)
	ns.On("PLAYER_REGEN_ENABLED", function()
		if ns.Presets.Mode() then ns.TrackerUI.RequestRefresh() end
	end)
end
ns.RegisterModule(TransferUI)
