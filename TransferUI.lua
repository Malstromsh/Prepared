-- ShConsums - TransferUI
-- The buttons of the open bank or mailbox, in the tracker's footer, only in a
-- mode (preparing, putting away). The windows, the game's or another addon's:
-- which one is in sight, for the tracker to sit beside it. No addon is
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

-- Baganator's bank: a name by skin and by view, all in the list of the
-- windows Escape closes.
local function Baganator()
	for _, name in ipairs(UISpecialFrames or {}) do
		local f = type(name) == "string" and name:find("^Baganator_.*BankViewFrame") and rawget(_G, name)
		if f then
			Follow(f)
			if InSight(f) then return f end
		end
	end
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

-- How far the bank's tabs stick out of its window's right edge, on the screen:
-- what starts about there and goes a little past it. 0 without any.
local TAB_START, TAB_MOST = 12, 120
function TransferUI.BankTabsWidth(window)
	local scale = tonumber(window:GetEffectiveScale()) or 1
	local edge, most = tonumber(window:GetRight()), 0
	if not edge then return 0 end
	edge = edge * scale
	local function Visit(...)
		for i = 1, select("#", ...) do
			local child = select(i, ...)
			if not child.overWindow and not (child.IsForbidden and child:IsForbidden() == true) and child:IsShown() then
				local s = tonumber(child:GetEffectiveScale()) or 1
				local left, right = tonumber(child:GetLeft()), tonumber(child:GetRight())
				if left and right and left * s >= edge - TAB_START * scale and right * s <= edge + TAB_MOST * scale then
					most = math.max(most, right * s - edge)
				end
				Visit(child:GetChildren())
			end
		end
	end
	Visit(window:GetChildren())
	return math.floor(most + 0.5)
end

-- The recipient and the subject of the mail being filled, in the window that
-- sends it: the game's and, when it is in use, Kerzo Postal Suite's own, which
-- sends from its own boxes. Opened empty when it is not yet (before anything is
-- attached: opening it empties the mail); without them, the game's only.
-- to nil: the name is the player's to write; only one written here before goes.
local written
function TransferUI.WriteMail(to, subject)
	local name = SendMailNameEditBox
	if name and (to or (written and name:GetText() == written)) then name:SetText(to or "") end
	written = to
	if SendMailSubjectEditBox then SendMailSubjectEditBox:SetText(subject) end
	local kerzo = rawget(_G, "KPE_MarcoRedaccion")
	if type(kerzo) ~= "table" or not (InSight(kerzo) or InSight(rawget(_G, "KPE_BandejaEntrada"))) then return end
	if not InSight(kerzo) and type(kerzo.AbrirNuevo) == "function" then pcall(kerzo.AbrirNuevo, kerzo) end
	for box, text in pairs({ KPE_InputPara = to, KPE_InputAsunto = subject }) do
		box = rawget(_G, box)
		if type(box) == "table" and type(box.SetText) == "function" then pcall(box.SetText, box, text) end
	end
end

-------------------------------------------------------------------------------
-- A line of the tracker, preparing: "5 bank" at the open bank, "5 mail" at the
-- open mailbox, a click takes them; "+5 extra" there, a click puts them away.
-------------------------------------------------------------------------------
-- The surplus of the bags that can leave them where the character is: to the
-- open bank, or by the open mailbox.
local function Choice() return (ns.Transfer.ModeChoice()) end
function TransferUI.ExtraHere()
	local choice = Choice()
	if not choice then return {} end
	if ns.Stock.bankOpen then return ns.Transfer.ExtraItems(choice) end
	if ns.Stock.mailOpen then return ns.Transfer.Mailable(ns.Transfer.ExtraItems(choice)) end
	return {}
end

-- What a click on it does: takes from the "bank" or the "mail", puts its
-- surplus away ("store", "fill"), or nil.
function TransferUI.Takes(d)
	if not d.prep or d.cache then return nil end
	if ns.Stock.bankOpen and (d.bank or 0) > 0 then return "bank" end
	if ns.Stock.mailOpen and (d.mail or 0) > 0 then return "mail" end
	if (d.extra or 0) > 0 then return ns.Stock.bankOpen and "store" or ns.Stock.mailOpen and "fill" or nil end
end

-- At the mailbox, the surplus too: the line says how many, the click accepts it.
function TransferUI.RowClick(d)
	local from = TransferUI.Takes(d)
	if from == "bank" then ns.Transfer.TakeFromBank(Choice(), d.id)
	elseif from == "mail" then ns.Transfer.TakeFromMail(Choice(), d.id)
	elseif from == "store" then ns.Transfer.Store(Choice(), false, d.id)
	elseif from == "fill" then ns.MailPrep.Fill(Choice(), false, d.id) end
end

local GREEN, RED = { 0.4, 0.87, 0.4 }, { 1, 0.25, 0.25 }
local SOON = 3 -- days: an expiring mail is told under that

-- What it adds to the line's tooltip.
function TransferUI.RowLines(d)
	local lines, from = {}, TransferUI.Takes(d)
	local function Add(text, color) lines[#lines + 1] = { text, color[1], color[2], color[3] } end
	if from == "store" then
		local moves, missing = ns.Transfer.PlanStore(Choice(), false, d.id)
		if #moves > 0 then Add(L["Click: store %d in the bank"]:format(d.extra), GREEN) end
		if missing > 0 then Add(L["Not everything fits in the bank: %d more free slot(s) needed."]:format(missing), { 1, 0.6, 0.2 }) end
	elseif from == "fill" then
		local alt = ns.Stock.BankAlt()
		Add(alt and L["Click: fill a mail to %s with %d"]:format(ns.Stock.FullName(alt) or alt, d.extra) or L["Click: add %d to a mail"]:format(d.extra), GREEN)
	elseif from then
		local n, missing, _ = d.bank, nil, nil
		if from == "bank" then _, missing = ns.Transfer.PlanBank(Choice(), d.id)
		else
			_, missing = ns.Transfer.PlanMail(Choice(), d.id)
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
-- The buttons: in the tracker's footer, with its own (TrackerUI). Not on the
-- bank's or the mailbox's window: there they looked like another addon's.
-------------------------------------------------------------------------------
local ORANGE = { 1, 0.6, 0.2 }

local function Items(items)
	for _, item in ipairs(items) do GameTooltip:AddLine(item.n .. " " .. W.IconName(item.id), 0.8, 0.8, 0.8) end
end
local function Line(text, color) GameTooltip:AddLine(text, color[1], color[2], color[3], true) end
local function NoRoom(missing)
	if missing > 0 then Line(L["Not enough bag room: %d more free slot(s) needed."]:format(missing), RED) end
end

-- label: the button's text, and a short one for a tracker too narrow for it
-- (its tooltip has the whole text as its title).
local ACTIONS = {
	takeBank = { label = function() return L["Take from bank"], L["Take"] end,
		click = function() ns.Transfer.TakeFromBank(Choice()) end,
		tip = function()
			local _, missing, items = ns.Transfer.PlanBank(Choice())
			Line(L["What the preset lacks, to the exact count:"], { 1, 1, 1 })
			Items(items)
			NoRoom(missing)
		end },
	takeMail = { label = function()
			local extra = select(4, ns.Transfer.PlanMail(Choice()))
			if extra == 0 then return L["Take from mail"], L["Take"] end
			return L["Take from mail (+%d extra)"]:format(extra), L["Mail (+%d)"]:format(extra)
		end,
		click = function() ns.Transfer.TakeFromMail(Choice()) end,
		tip = function()
			local list, missing, extras = ns.Transfer.PlanMail(Choice())
			Line(L["What the preset lacks, the attachments taken:"], { 1, 1, 1 })
			Items(list)
			for _, item in ipairs(extras) do
				Line(L["+%d extra"]:format(item.n) .. ": " .. ns.Catalog.Name(item.id), ORANGE)
			end
			NoRoom(missing)
		end },
}

-- Store, Store soulbound, Store extra: the same, with their own words.
local function StoreAction(label, text, bound)
	return { label = label,
		click = function() ns.Transfer.Store(Choice(), select(2, ns.Transfer.ModeChoice()), nil, bound) end,
		tip = function()
			local _, missing, items = ns.Transfer.PlanStore(Choice(), select(2, ns.Transfer.ModeChoice()), nil, bound)
			Line(text, { 1, 1, 1 })
			Items(items)
			if missing > 0 then Line(L["Not everything fits in the bank: %d more free slot(s) needed."]:format(missing), ORANGE) end
		end }
end
ACTIONS.store = StoreAction(function() return L["Store"] end, L["To the bank, all that your bags hold of the preset:"])
ACTIONS.storeBound = StoreAction(function() return L["Store soulbound"], L["Soulbound"] end,
	L["To the bank, the soulbound ones alone: the others can go by mail."], true)
ACTIONS.storeExtra = StoreAction(function() return L["Store extra"], L["Extra"] end, L["To the bank, what your bags hold past the count to keep:"])

-- Fill mail, putting away or for the surplus: what goes in it, and to whom.
local function FillAction(short, text)
	return { label = function() return L["Fill mail"], short end,
		click = function() ns.MailPrep.Fill(ns.Transfer.ModeChoice()) end,
		tip = function()
			local items, key = ns.MailPrep.Plan(ns.Transfer.ModeChoice())
			Line(text, { 1, 1, 1 })
			Items(items)
			if key then Line(L["To %s, your bank alt. You check, then click Send."]:format(ns.Stock.FullName(key) or key), { 1, 1, 1 })
			else
				Line(L["You write who it goes to, then click Send."], { 1, 1, 1 })
				Line(L["Always the same character: Settings, General section, Bank alt."], { 0.7, 0.7, 0.7 })
			end
			if ns.MailPrep.More(items) then Line(L["More than one mail: the next one is filled once this one is sent."], { 0.7, 0.7, 0.7 }) end
		end }
end
ACTIONS.fill = FillAction(nil, L["In a mail, all that your bags hold of the preset:"])
ACTIONS.fillExtra = FillAction(L["Extra"], L["In a mail, what your bags hold past the count to keep:"])

-- Those to show now, by their key. None in a fight.
function TransferUI.Actions()
	local out = {}
	if ns.InCombat() then return out end
	local function Add(key, shown) if shown then out[#out + 1] = key end end
	if ns.Presets.PuttingAway() then
		if ns.Stock.bankOpen then
			-- some soulbound, some not: a button for the first alone too
			local all, bound = #(select(3, ns.Transfer.PlanStore(Choice(), true))), #(select(3, ns.Transfer.PlanStore(Choice(), true, nil, true)))
			Add("store", all > 0)
			Add("storeBound", bound > 0 and bound < all)
		elseif ns.Stock.mailOpen then Add("fill", #(ns.MailPrep.Plan(Choice(), true)) > 0) end
	elseif ns.Presets.Preparing() then
		if ns.Stock.bankOpen then
			Add("takeBank", #(ns.Transfer.PlanBank(Choice())) > 0)
			Add("storeExtra", #TransferUI.ExtraHere() > 0)
		elseif ns.Stock.mailOpen then
			Add("takeMail", #(ns.Transfer.PlanMail(Choice())) > 0)
			Add("fillExtra", #TransferUI.ExtraHere() > 0)
		end
	end
	return out
end

-- Putting away, what it does (the tooltips of Put away).
TransferUI.AWAY_TEXT = L["The tracker lists what your bags still hold of this preset, to store in the bank or to mail, until nothing is left, you stop or you enter an instance."]

-- Where an item being put away goes: { full text, color, short text }.
function TransferUI.AwayTo(id)
	local alt = ns.Stock.BankAlt()
	-- the surname too in the tooltip, not on the line: it is narrow
	local name = alt and (ns.db.chars[alt].name or alt)
	local full = alt and ns.Stock.FullName(alt) or name
	local moves = ns.Catalog.Tradable(id) ~= false
	if ns.Stock.mailOpen then
		if not moves then return { L["Bound: it cannot be mailed, only stored in the bank"], "farm", L["cannot be mailed"] } end
		if name then return { L["To mail to %s"]:format(full), "mail", L["%s mail"]:format(name) } end
		return { L["To mail"], "mail", L["mail"] }
	end
	if moves and not ns.Stock.bankOpen then
		if name then return { L["To store in the bank, or to mail to %s"]:format(full), "bank", L["bank or %s"]:format(name) } end
		return { L["To store in the bank, or to mail"], "bank", L["bank or mail"] }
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
		GameTooltip:SetText((a.label()))
		a.tip()
		GameTooltip:Show()
	end
	b:SetScript("OnClick", function() if ACTIONS[b.action] then ACTIONS[b.action].click() end end)
	b:SetScript("OnEnter", function() b.hover = true; Tip() end)
	b:SetScript("OnLeave", function() b.hover = nil; GameTooltip:Hide() end)
	b:SetScript("OnHide", function() if b.hover then b.hover = nil; GameTooltip:Hide() end end)
	-- Fill mail without a bank alt: a cog on its right, to its setting
	local cog = CreateFrame("Button", nil, b)
	b.cog = cog
	cog:SetSize(16, 16)
	cog:SetPoint("LEFT", b, "RIGHT", 2, 0)
	cog:SetNormalTexture("Interface\\Buttons\\UI-OptionsButton")
	cog:SetScript("OnClick", function()
		GameTooltip:Hide()
		ns.ConfigUI.ShowBankAlt()
	end)
	cog:SetScript("OnEnter", function(self)
		W.TooltipAbove(self)
		GameTooltip:SetText(L["Bank alt"])
		GameTooltip:AddLine(L["Click: choose a default recipient"], 0.4, 0.87, 0.4, true)
		GameTooltip:Show()
	end)
	cog:SetScript("OnLeave", function() GameTooltip:Hide() end)
	cog:Hide()
	function b:SetAction(key, short)
		b.action = key
		-- (no other character known: nothing to choose yet)
		local ask = (key == "fill" or key == "fillExtra") and not ns.Stock.BankAlt() and #ns.Stock.OtherChars() > 0
		cog:SetShown(ask)
		b.beside = ask and 18 or 0
		local full, brief = ACTIONS[key].label()
		b:SetText(short and brief or full)
		if b.hover then Tip() end -- what is left, as it moves
	end
	b:Hide()
	return b
end

function TransferUI.OnLogin()
	-- (the bank opened or closed: Stock.Changed redraws, as for the bags)
	local function Redraw() if ns.Presets.Mode() or ns.Stock.bankOpen or ns.Stock.mailOpen then ns.TrackerUI.RequestRefresh() end end
	ns.On("PLAYER_REGEN_DISABLED", function() if ns.Stock.bankOpen or ns.Stock.mailOpen then Redraw() end end)
	ns.On("PLAYER_REGEN_ENABLED", Redraw)
end
ns.RegisterModule(TransferUI)
