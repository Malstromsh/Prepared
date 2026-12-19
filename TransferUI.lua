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
	local function Changed()
		ns.TrackerUI.RequestRefresh()
		TransferUI.RequestUpdate()
	end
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

-------------------------------------------------------------------------------
-- The Bank / Mail window: one window, named after what is open, beside it. One
-- preset, chosen there: a line for each of its consumables (in the bags, here,
-- the surplus), and what can be done: take what is missing, put away the surplus
-- or all of it. Opened by itself when there is something to take or too much.
-------------------------------------------------------------------------------
local PAD, ROW_H, WIDTH, MIN_WIDTH = 10, 18, 340, 300
local MAX_ROWS, MAX_UNDER = 12, 8 -- lines before it scrolls; fewer under the tracker
local COLS = { { key = "bags", w = 52 }, { key = "here", w = 58 }, { key = "extra", w = 50 } }
local GREEN_HEX, ORANGE_HEX, GREY_HEX, RED_HEX = "66dd66", "ff9933", "999999", "ff4040"
local WHITE, GREY = { 1, 1, 1 }, { 0.7, 0.7, 0.7 }

-- One visit of the bank or the mailbox: choice = { p, forKey }, picked (by the
-- player), open (wanted open), closed (by the player: not opened again by itself).
local visit = nil
local function Kind() return ns.Stock.bankOpen and "bank" or ns.Stock.mailOpen and "mail" or nil end
TransferUI.Kind = Kind

-- Whether a preset has something to do here. all: emptying the bags of it too.
local function HasWork(kind, choice, all)
	local T = ns.Transfer
	if kind == "bank" then
		return #T.BankItems(choice) > 0 or #T.Leaving(choice, all) > 0
	end
	return #(T.PlanMail(choice)) > 0 or #(ns.MailPrep.Plan(choice, all)) > 0
end

-- The preset prepared, else the active one, else the first with something to do.
local function DefaultChoice(kind)
	local P = ns.Presets
	if P.Preparing() then return { p = P.Preparing(), forKey = P.PreparingFor() }, HasWork(kind, { p = P.Preparing(), forKey = P.PreparingFor() }) end
	local active = P.Active()
	if active then return { p = active }, HasWork(kind, { p = active }) end
	for _, p in ipairs(P.Mine()) do
		if HasWork(kind, { p = p }, true) then return { p = p }, true end
	end
	return P.Mine()[1] and { p = P.Mine()[1] } or nil, false
end

local function PrepKey() return tostring(ns.char.preparing) .. "/" .. tostring(ns.char.preparingFor) end

local function Choose(choice, picked)
	local old = visit.choice
	if not (old and choice and old.p == choice.p and old.forKey == choice.forKey) then ns.MailPrep.Forget() end
	visit.choice, visit.picked, visit.offset = choice, picked, 0
end

local function CharName(key) return key and (ns.db.chars[key] and ns.db.chars[key].name or key) end
local function ChoiceName(choice)
	return choice.forKey and L["%s (for %s)"]:format(choice.p.name, CharName(choice.forKey)) or choice.p.name
end

-- The lines: { id, bags, want, here, take (missing, here), over (of the
-- attachments taken), extra, cache }.
function TransferUI.Lines(kind, choice)
	local out, T, S = {}, ns.Transfer, ns.Stock
	local extras = {}
	for _, item in ipairs(T.ExtraItems(choice)) do extras[item.id] = item.n end
	for _, item in ipairs(T.BankItems(choice, ns.Catalog.MAUARI_CACHE)) do
		out[1] = { id = item.id, bags = 0, want = 1, here = 1, take = 1, cache = true }
	end
	for _, r in ipairs(ns.Presets.Shopping(choice.p, choice.forKey)) do
		if not r.source then
			local d = { id = r.id, bags = r.bags, want = r.want, here = kind == "bank" and S.Bank(r.id) or S.Mail(r.id),
				take = kind == "bank" and T.HereBank(r, choice.forKey) or T.HereMail(r, choice.forKey), extra = extras[r.id] }
			if kind == "mail" and d.take > 0 then d.total, d.over = T.MailTotal(r.id, d.take) end
			out[#out + 1] = d
		end
	end
	return out
end

-- What a click on a line does: "take", "extra" or nil.
local function LineAction(kind, d)
	if d.take > 0 and not (kind == "mail" and d.total == 0) then return "take" end
	if d.extra and (kind == "bank" or ns.Catalog.Tradable(d.id) ~= false) then return "extra" end
end

local function TakeHere(kind, choice, id)
	if kind == "bank" then ns.Transfer.TakeFromBank(choice, id) else ns.Transfer.TakeFromMail(choice, id) end
end
local function PutHere(kind, choice, all, id)
	if kind == "bank" then ns.Transfer.Store(choice, all, id) else ns.MailPrep.Fill(choice, all, id) end
end

local function LineTooltip(row)
	local d, kind, choice = row.data, Kind(), visit and visit.choice
	if not (d and kind and choice) then return end
	local T, lines = ns.Transfer, {}
	local function Add(text, color) lines[#lines + 1] = { text, color[1], color[2], color[3] } end
	Add(L["In bags: %d (keep %d)"]:format(d.bags, d.want), GREY)
	if d.cache then Add(L["%s must be in the bags to use the Jujus."]:format(ns.Catalog.Name(d.id)), WHITE) end
	local action = LineAction(kind, d)
	if action == "take" then
		local missing = select(2, (kind == "bank" and T.PlanBank or T.PlanMail)(choice, d.id))
		if (d.over or 0) > 0 then Add(L["+%d extra: the attachments come whole."]:format(d.over), ORANGE) end
		if missing > 0 then Add(L["Not enough bag room: %d more free slot(s) needed."]:format(missing), RED)
		else Add((kind == "bank" and L["Click: take %d from bank"] or L["Click: take %d from mail"]):format(d.total or d.take), GREEN) end
	elseif action == "extra" then
		Add((kind == "bank" and L["Click: store %d in the bank"] or L["Click: add %d to a mail"]):format(d.extra), GREEN)
	elseif d.take > 0 then Add(L["Cash on delivery: to take by hand."], ORANGE)
	elseif d.extra then Add(L["Bound: it cannot be mailed, only stored in the bank"], ORANGE) end
	local days = kind == "mail" and ns.Stock.MailDays(ns.CharKey(), d.id)
	if days and days < SOON then
		Add(days < 1 and L["This mail expires in less than a day."] or L["This mail expires in %d day(s)."]:format(math.floor(days)), GREY)
	end
	W.ItemTooltip(row, d.id, lines)
end

-- The buttons. Each: { text, why (greyed, the reason) or nil, tip() }.
local function ToWhom(key)
	if key then return Line(L["To %s, your bank alt. You check, then click Send."]:format(ns.Stock.FullName(key) or key), WHITE) end
	Line(L["You write who it goes to, then click Send."], WHITE)
	Line(L["Always the same character: the cog, Bank alt."], GREY)
end

local function TakeState(kind, choice)
	local T = ns.Transfer
	local text = L["Take what's missing"]
	if kind == "bank" then
		local _, missing, items = T.PlanBank(choice)
		local why = #items == 0 and L["Nothing of what is missing is in the bank."]
			or missing > 0 and L["Not enough bag room: %d more free slot(s) needed."]:format(missing) or nil
		return { text = text, why = why, tip = function() Items(items) end }
	end
	local list, missing, extras, extra = T.PlanMail(choice)
	local why = #list == 0 and (#T.MailItems(choice) > 0 and L["Cash on delivery: to take by hand."] or L["Nothing of what is missing is in the mail."])
		or missing > 0 and L["Not enough bag room: %d more free slot(s) needed."]:format(missing) or nil
	return { text = extra > 0 and text .. " (+" .. extra .. ")" or text, why = why, tip = function()
		Items(list)
		for _, item in ipairs(extras) do Line(L["+%d extra"]:format(item.n) .. ": " .. ns.Catalog.Name(item.id), ORANGE) end
	end }
end

local function PutState(kind, choice, all)
	local T = ns.Transfer
	local items = T.Leaving(choice, all)
	local why = choice.forKey and L["The counts are %s's: nothing here is too many."]:format(CharName(choice.forKey))
		or #items == 0 and (all and L["None of its consumables in your bags."] or L["Nothing past the counts to keep."]) or nil
	if kind == "bank" then
		local moves, missing = T.PlanStore(choice, all)
		if not why and #moves == 0 then why = L["The bank is full: %d more free slot(s) needed."]:format(missing) end
		return { text = all and L["Store all"] or L["Store extra"], why = why, tip = function()
			Items(select(3, T.PlanStore(choice, all)))
			if missing > 0 then Line(L["Not everything fits in the bank: %d more free slot(s) needed."]:format(missing), ORANGE) end
		end }
	end
	local plan, key = ns.MailPrep.Plan(choice, all)
	if not why and #plan == 0 then why = L["Bound: it cannot be mailed, only stored in the bank"] end
	return { text = all and L["Fill mail: all"] or L["Fill mail: extra"], why = why, tip = function()
		Items(plan)
		ToWhom(key)
		if ns.MailPrep.More(plan) then Line(L["More than one mail: the next one is filled once this one is sent."], GREY) end
	end }
end

-- For another character: what it needs, in a mail to it.
local function ForState(choice)
	local plan, _, inMail = ns.MailPrep.Plan(choice)
	local name = CharName(choice.forKey)
	local why = #plan == 0 and (inMail > 0 and L["%d in your mailbox: take them first."]:format(inMail)
		or L["nothing in the bags to send to %s."]:format(name)) or nil
	return { text = L["Fill mail to %s"]:format(name), why = why, tip = function()
		Line(L["Its name, a subject, and what your bags hold of what it needs. You check, then click Send."], WHITE)
		Items(plan)
		if inMail > 0 then Line(L["%d in your mailbox: take them first."]:format(inMail), ORANGE) end
	end }
end

local function SetState(b, state, click)
	b.state, b.click = state, click
	b:SetText(state.text)
	b:SetEnabled(state.why == nil)
	if b.hover then b.Tip() end -- what is left, as it moves
end

local function CreateAction(f)
	local b = W.Button(f, "", 60, 20)
	if b.SetNormalFontObject then b:SetNormalFontObject("GameFontNormalSmall") end
	if b.SetHighlightFontObject then b:SetHighlightFontObject("GameFontHighlightSmall") end
	if b.SetDisabledFontObject then b:SetDisabledFontObject("GameFontDisableSmall") end
	if b.SetMotionScriptsWhileDisabled then b:SetMotionScriptsWhileDisabled(true) end
	function b.Tip()
		if not b.state then return end
		W.TooltipAbove(b)
		GameTooltip:SetText(b.state.text)
		if b.state.why then Line(b.state.why, ORANGE) else b.state.tip() end
		GameTooltip:Show()
	end
	b:SetScript("OnClick", function() if b.state and not b.state.why then b.click() end end)
	b:SetScript("OnEnter", function() b.hover = true; b.Tip() end)
	b:SetScript("OnLeave", function() b.hover = nil; GameTooltip:Hide() end)
	b:SetScript("OnHide", function() if b.hover then b.hover = nil; GameTooltip:Hide() end end)
	return b
end

local function CreateLine(f, i)
	local row = CreateFrame("Button", nil, f)
	row:SetHeight(ROW_H)
	row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(14, 14)
	row.icon:SetPoint("LEFT", 0, 0)
	row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	row.cols = {}
	local right = 0
	for j = #COLS, 1, -1 do
		local t = W.Text(row, "GameFontHighlightSmall")
		t:SetJustifyH("RIGHT")
		t:SetWidth(COLS[j].w)
		t:SetPoint("RIGHT", row, "RIGHT", -right, 0)
		right = right + COLS[j].w
		row.cols[COLS[j].key] = t
	end
	row.name = W.Text(row, "GameFontHighlightSmall")
	row.name:SetJustifyH("LEFT")
	if row.name.SetWordWrap then row.name:SetWordWrap(false) end
	row.name:SetPoint("LEFT", row.icon, "RIGHT", 4, 0)
	row.name:SetPoint("RIGHT", row, "RIGHT", -right, 0)
	row:SetScript("OnClick", function(self)
		local kind, d = Kind(), self.data
		if not (d and kind and visit) or ns.InCombat() then return end
		if IsModifiedClick and IsModifiedClick() then return ns.ConfigUI.ModifiedItemClick(d.id) end
		local action = LineAction(kind, d)
		if action == "take" then TakeHere(kind, visit.choice, d.id)
		elseif action == "extra" then PutHere(kind, visit.choice, false, d.id) end
	end)
	row:SetScript("OnEnter", function(self) self.hover = true; LineTooltip(self) end)
	row:SetScript("OnLeave", function(self) self.hover = nil; GameTooltip:Hide() end)
	f.rows[i] = row
	return row
end

-- The cog: the mails' default recipient, the place, the size, all the settings.
local function CogMenu(_, root)
	root:CreateTitle(L["Bank alt"])
	ns.ConfigUI.BankAltMenu(root)
	root:CreateTitle(L["Placement"])
	local pos = ns.settings.transferPos
	local kind = Kind()
	root:CreateRadio(L["Beside its window"], function() return not (pos and pos[kind]) end, function()
		if ns.settings.transferPos and kind then ns.settings.transferPos[kind] = nil end
		TransferUI.Update()
	end)
	root:CreateRadio(L["Where I drag it"], function() return pos ~= nil and pos[kind] ~= nil end, function()
		TransferUI.KeepPlace()
	end)
	root:CreateTitle(L["Scale"])
	W.SizeRadios(root, function() return ns.settings.transferScale or 1 end, function(v)
		ns.settings.transferScale = math.abs(v - 1) > 0.001 and v or nil
		TransferUI.Update()
	end)
	root:CreateDivider()
	root:CreateButton(L["Settings"], function() ns.ConfigUI.OpenSettings() end)
end

-- Every preset of the character; first, the one prepared for another one.
local function PresetMenu(_, root)
	local P, kind = ns.Presets, Kind()
	if not (visit and kind) then return end
	local function Add(choice)
		root:CreateRadio("|T" .. ns.ConfigUI.PresetIcon(choice.p) .. ":14:14:0:0:64:64:5:59:5:59|t " .. ChoiceName(choice),
			function() return visit and visit.choice and visit.choice.p == choice.p and visit.choice.forKey == choice.forKey end,
			function()
				if not visit then return end
				Choose(choice, true)
				TransferUI.Update()
			end)
	end
	if P.Preparing() and P.PreparingFor() then Add({ p = P.Preparing(), forKey = P.PreparingFor() }) end
	for _, p in ipairs(P.Mine()) do Add({ p = p }) end
end

function TransferUI.KeepPlace()
	local f, kind = TransferUI.frame, Kind()
	local left, top = f and tonumber(f:GetLeft()), f and tonumber(f:GetTop())
	if not (kind and left and top) then return end
	ns.settings.transferPos = ns.settings.transferPos or {}
	ns.settings.transferPos[kind] = { left, top }
	TransferUI.Update()
end

local function Create()
	local f = W.SideWindow("PreparedTransfer", WIDTH, PAD, CogMenu, function() TransferUI.KeepPlace() end)
	TransferUI.frame = f
	f.overWindow = true -- W.SyncOver
	f.rows = {}
	-- closed by the player: not opened again before the next visit
	f.close:SetScript("OnClick", function()
		if visit then visit.open, visit.closed = false, true end
		f:Hide()
	end)
	f.preset = W.DropButton(f, 120, PresetMenu)
	f.preset:SetPoint("TOPLEFT", PAD, -PAD - 30)
	f.preset:SetPoint("RIGHT", f, "RIGHT", -PAD, 0)
	f.heads = {}
	local right = PAD
	for j = #COLS, 1, -1 do
		local t = W.Text(f, "GameFontDisableSmall")
		t:SetJustifyH("RIGHT")
		t:SetWidth(COLS[j].w)
		t:SetPoint("TOPRIGHT", f, "TOPRIGHT", -right, -PAD - 58)
		right = right + COLS[j].w
		f.heads[COLS[j].key] = t
	end
	f.heads.bags:SetText(L["bags"])
	f.heads.extra:SetText(L["extra"])
	f.more = W.Text(f, "GameFontDisableSmall")
	f.more:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -PAD - 58)
	f.take, f.extra, f.all = CreateAction(f), CreateAction(f), CreateAction(f)
	if f.EnableMouseWheel then f:EnableMouseWheel(true) end
	f:SetScript("OnMouseWheel", function(_, delta)
		if not visit then return end
		visit.offset = math.max(0, (visit.offset or 0) - delta)
		TransferUI.Update()
	end)
	local since = 0
	f:SetScript("OnUpdate", function(self, elapsed)
		since = since + (elapsed or 0)
		if since < 0.2 or ns.InCombat() then return end
		since = 0
		W.SyncOver(self, self.host)
	end)
	f:SetScript("OnHide", function(self)
		self.drawnHeight = nil
		if self.underTracker then -- the tracker gets its room back
			self.underTracker = false
			ns.TrackerUI.RequestRefresh()
		end
	end)
	f:Hide()
	return f
end

-- Beside the window of the bank or the mailbox, in it (W.SyncOver); preparing at
-- the mailbox, under the tracker that sits there, as Craft or buy at the auction
-- house; where the player dragged it; unknown windows: the middle of the screen.
local function Place(f, kind)
	local host = TransferUI.Window(kind) or nil
	f.host = host
	f:SetParent(host or UIParent)
	if f.SetIgnoreParentAlpha then f:SetIgnoreParentAlpha(host ~= nil) end
	f:SetScale(W.ScaleIn(host, ns.settings.transferScale or 1))
	f:SetFrameStrata(host and host:GetFrameStrata() or "HIGH")
	f:ClearAllPoints()
	local pos = (ns.settings.transferPos or {})[kind]
	local tracker, width = ns.TrackerUI.frame, WIDTH
	f.underTracker = false
	if pos then
		f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", pos[1], pos[2])
	elseif kind == "mail" and tracker and ns.TrackerUI.docked and tracker:IsVisible() then
		f:SetPoint("TOPLEFT", tracker, "BOTTOMLEFT", 0, -4)
		f.underTracker = true
		local tw, ts, fs = tonumber(tracker:GetWidth()), tonumber(tracker:GetEffectiveScale()) or 1, tonumber(f:GetEffectiveScale()) or 1
		if tw then width = math.max(MIN_WIDTH, tw * ts / fs) end
	elseif host then
		-- past the tabs of the game's bank
		local tabs = 0
		if host == rawget(_G, "BankFrame") then
			local ok, w = pcall(TransferUI.BankTabsWidth, host)
			tabs = ok and w / (tonumber(f:GetEffectiveScale()) or 1) or 0
		end
		f:SetPoint("TOPLEFT", host, "TOPRIGHT", 4 + tabs, 0)
	else
		f:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
	end
	f:SetWidth(width)
	W.SyncOver(f, host)
	return width
end

-- The window when it is under the tracker (it leaves it room), else nil.
function TransferUI.Docked()
	local f = TransferUI.frame
	return f and f:IsShown() and f.underTracker and f or nil
end

local function DrawLine(row, kind, d)
	row.data = d
	row.icon:SetTexture(ns.Catalog.Icon(d.id))
	local action = LineAction(kind, d)
	local name = ns.Catalog.Name(d.id)
	row.name:SetText(action and name or W.Color(GREY_HEX, name))
	local count = d.want > 0 and d.bags .. "/" .. d.want or tostring(d.bags)
	row.cols.bags:SetText(W.Color(d.bags < d.want and (d.take > 0 and ORANGE_HEX or RED_HEX) or GREEN_HEX, count))
	row.cols.here:SetText(d.here > 0 and tostring(d.here) or W.Color(GREY_HEX, "-"))
	local extra = d.extra or ((d.over or 0) > 0 and d.over) or nil
	row.cols.extra:SetText(extra and W.Color(ORANGE_HEX, "+" .. extra) or "")
	if row.hover then LineTooltip(row) end
end

local function DrawWindow(f, kind)
	local choice = visit.choice
	local width = Place(f, kind)
	ns.TrackerUI.PaintLike(f)
	f.titleIcon:SetTexture(ns.ICON)
	f.name:SetText(kind == "bank" and L["Bank"] or L["Mail"])
	f.sub:SetText(ns.DISPLAY_NAME)
	f.heads.here:SetText(kind == "bank" and L["bank"] or L["mail"])
	f.preset:SetText(ChoiceName(choice))
	local lines = TransferUI.Lines(kind, choice)
	local most = f.underTracker and MAX_UNDER or MAX_ROWS
	local shown = math.min(#lines, most)
	visit.offset = math.max(0, math.min(visit.offset or 0, #lines - shown))
	f.more:SetText(#lines > most and L["%d to %d of %d"]:format(visit.offset + 1, visit.offset + shown, #lines) or "")
	local y = -PAD - 72
	for i = 1, shown do
		local row = f.rows[i] or CreateLine(f, i)
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, y)
		row:SetPoint("RIGHT", f, "RIGHT", -PAD, 0)
		DrawLine(row, kind, lines[visit.offset + i])
		row:Show()
		y = y - ROW_H
	end
	for i = shown + 1, #f.rows do f.rows[i]:Hide(); f.rows[i].data = nil end
	y = y - 6
	local room = width - 2 * PAD
	local function Put(b, x, w)
		b:SetWidth(w)
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", f, "TOPLEFT", PAD + x, y)
	end
	Put(f.take, 0, room)
	SetState(f.take, TakeState(kind, choice), function() TakeHere(Kind(), choice) end)
	y = y - 24
	-- for another character at the mailbox: the mail to it, alone
	local owed = kind == "mail" and choice.forKey ~= nil
	local half = math.floor((room - 6) / 2)
	Put(f.extra, 0, owed and room or half)
	Put(f.all, half + 6, half)
	f.all:SetShown(not owed)
	SetState(f.extra, owed and ForState(choice) or PutState(kind, choice, false), function() PutHere(Kind(), choice, false) end)
	if not owed then SetState(f.all, PutState(kind, choice, true), function() PutHere(Kind(), choice, true) end) end
	y = y - 20
	f:SetHeight(-y + PAD)
	if f.underTracker and f.drawnHeight ~= f:GetHeight() then
		f.drawnHeight = f:GetHeight()
		ns.TrackerUI.RequestRefresh()
	end
end

-- Everything from here: what is open, the preset, opened or not, drawn.
function TransferUI.Update()
	local kind, f = Kind(), TransferUI.frame
	if not kind then
		if visit then ns.MailPrep.Forget() end
		visit = nil
		if f then f:Hide() end
		return
	end
	if ns.InCombat() then
		if f then f:Hide() end
		return
	end
	if not visit or visit.kind ~= kind then visit = { kind = kind } end
	local p = visit.choice and visit.choice.p
	local known = p and ns.Presets.Get(p.id) == p
	-- the preparation changed: its preset, whatever was chosen
	if not known or not visit.picked or visit.prep ~= PrepKey() then
		local choice, work = DefaultChoice(kind)
		-- once open, the first preset with something to do stays, done or not
		if not (known and visit.open and visit.prep == PrepKey() and not ns.Presets.Preparing() and not ns.Presets.Active()) then
			Choose(choice, false)
		end
		if work and not visit.closed then visit.open = true end
		visit.prep = PrepKey()
	end
	if not (visit.open and visit.choice) then
		if f then f:Hide() end
		return
	end
	f = f or Create()
	f:Show()
	DrawWindow(f, kind)
end

local pending
function TransferUI.RequestUpdate()
	if pending or not (visit or Kind()) then return end
	pending = true
	C_Timer.After(0, function()
		pending = false
		ns.SafeCall("bank and mail window", TransferUI.Update)
	end)
end

-- By the player (/prep bank, the minimap button's menu): the bank or the mailbox
-- must be open.
function TransferUI.Open()
	if ns.InCombat() then return end
	if not Kind() then return ns.Print(L["open the bank or the mailbox first."]) end
	if #ns.Presets.Mine() == 0 and not ns.Presets.Preparing() then return ns.Print(L["no active preset"]) end
	TransferUI.Update()
	visit.open, visit.closed = true, false
	TransferUI.Update()
end

function TransferUI.OnLogin()
	-- (the bank opened or closed: Stock.Changed redraws, as for the bags)
	local function Redraw() if ns.Presets.Mode() or ns.Stock.bankOpen or ns.Stock.mailOpen then ns.TrackerUI.RequestRefresh() end end
	ns.On("PLAYER_REGEN_DISABLED", function() if ns.Stock.bankOpen or ns.Stock.mailOpen then Redraw() end end)
	ns.On("PLAYER_REGEN_ENABLED", Redraw)
	ns.Stock.Listen(TransferUI.RequestUpdate)
	ns.Presets.Listen(TransferUI.RequestUpdate)
	ns.On("MAIL_SHOW", TransferUI.RequestUpdate)
	ns.On("GET_ITEM_INFO_RECEIVED", ns.Debounce(0.3, TransferUI.RequestUpdate, "bank and mail window (item data)"))
	-- the bank's tabs, shown a little after its window
	ns.On("BANKFRAME_OPENED", function() C_Timer.After(0.5, TransferUI.RequestUpdate) end)
	ns.On("PLAYER_REGEN_DISABLED", function() if TransferUI.frame then TransferUI.frame:Hide() end end)
	ns.On("PLAYER_REGEN_ENABLED", TransferUI.RequestUpdate)
end
ns.RegisterModule(TransferUI)
