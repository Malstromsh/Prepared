-- ShConsums - TransferUI
-- The Bank / Mail window, beside the game's, and these windows, the game's or
-- another addon's: which one is in sight, for it to sit there. No addon is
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

-- Shown or hidden: ours follows. Hooked once, when first seen.
local hooked = {}
local function Follow(f)
	if hooked[f] or not f.HookScript then return f end
	hooked[f] = true
	local function Changed()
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

-- Everything shown in a window but ours: fn(left, right, top, bottom), on
-- the screen (top and bottom may be nil).
local function EachInside(window, fn)
	local function Visit(...)
		for i = 1, select("#", ...) do
			local child = select(i, ...)
			if not child.overWindow and not (child.IsForbidden and child:IsForbidden() == true) and child:IsShown() then
				local s = tonumber(child:GetEffectiveScale()) or 1
				local left, right = tonumber(child:GetLeft()), tonumber(child:GetRight())
				local top, bottom = tonumber(child:GetTop()), tonumber(child:GetBottom())
				if left and right then fn(left * s, right * s, top and top * s, bottom and bottom * s) end
				Visit(child:GetChildren())
			end
		end
	end
	Visit(window:GetChildren())
end

-- How far the bank's tabs stick out of its window's right edge, on the screen:
-- what starts about there and goes a little past it. 0 without any.
local TAB_START, TAB_MOST = 12, 120
function TransferUI.BankTabsWidth(window)
	local scale = tonumber(window:GetEffectiveScale()) or 1
	local edge, most = tonumber(window:GetRight()), 0
	if not edge then return 0 end
	edge = edge * scale
	EachInside(window, function(left, right)
		if left >= edge - TAB_START * scale and right <= edge + TAB_MOST * scale then most = math.max(most, right - edge) end
	end)
	return math.floor(most + 0.5)
end

-- Where a square of that size fits on a window's side, clear of its tabs and of the
-- panels beside it: at the top of its right edge, above its tabs (the next one would
-- come under them), a little over the window if it must; else the first room down
-- that edge; else the same on its left one (the right one full, or at the screen's); else past what is on the
-- right. Returns the side, x and y from that top corner, all on the screen.
local SLOT_TOP, SLOT_GAP, STICKS_OUT = 4, 4, 4
function TransferUI.EdgeSlot(window, size)
	local scale = tonumber(window:GetEffectiveScale()) or 1
	local l, r, t, b = tonumber(window:GetLeft()), tonumber(window:GetRight()), tonumber(window:GetTop()), tonumber(window:GetBottom())
	if not (l and r and t and b) then return "RIGHT", 0, -SLOT_TOP * scale end
	l, r, t, b = l * scale, r * scale, t * scale, b * scale
	local out, start, past = STICKS_OUT * scale, TAB_START * scale, 0
	local taken = { LEFT = {}, RIGHT = {} }
	EachInside(window, function(left, right, top, bottom)
		if not (top and bottom) then return end
		-- (its border, as wide as itself, is no control)
		if right > r + out and left < r + size and left > l + start then
			table.insert(taken.RIGHT, { top, bottom })
			past = math.max(past, right - r)
		end
		if left < l - out and right > l - size and right < r - start then table.insert(taken.LEFT, { top, bottom }) end
	end)
	local function Room(side)
		local y = t - SLOT_TOP * scale
		table.sort(taken[side], function(a, c) return a[1] > c[1] end)
		local first = taken[side][1]
		if first and first[1] > y - size then
			local above = first[1] + SLOT_GAP * scale + size
			if above <= t + size / 2 then return above - t end
		end
		for _, s in ipairs(taken[side]) do
			if s[1] > y - size and s[2] < y then y = s[2] - SLOT_GAP * scale end
		end
		return y - size >= b and y - t or nil
	end
	local screen = tonumber(UIParent:GetRight())
	screen = screen and screen * (tonumber(UIParent:GetEffectiveScale()) or 1) or math.huge
	local y = r + size <= screen and Room("RIGHT")
	if y then return "RIGHT", 0, y end
	y = l - size >= 0 and Room("LEFT")
	if y then return "LEFT", 0, y end
	return "RIGHT", past, -SLOT_TOP * scale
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

local GREEN, RED = { 0.4, 0.87, 0.4 }, { 1, 0.25, 0.25 }
local SOON = 3 -- days: an expiring mail is told under that

-- When the mail holding an item expires, soon: in a list of tooltip lines.
local function Expiry(key, id)
	local days = key and ns.Stock.MailDays(key, id)
	if not days or days >= SOON then return nil end
	return { days < 1 and L["This mail expires in less than a day."] or L["This mail expires in %d day(s)."]:format(math.floor(days)), 0.7, 0.7, 0.7 }
end
-- For a line of the tracker, preparing: this character's mail, or the one's of
-- the character prepared for.
function TransferUI.ExpiryLines(d)
	local key = (d.mail or 0) > 0 and ns.CharKey() or (d.theirMail or 0) > 0 and ns.Presets.PreparingFor() or nil
	return { Expiry(key, d.id) }
end

local ORANGE = { 1, 0.6, 0.2 }

local function Items(items)
	W.TipList(GameTooltip, W.SumItems(items), function(item)
		GameTooltip:AddLine(item.n .. " " .. W.IconName(item.id), 0.8, 0.8, 0.8)
	end)
end
local function Line(text, color) GameTooltip:AddLine(text, color[1], color[2], color[3], true) end

-------------------------------------------------------------------------------
-- The Bank / Mail window: one window, named after what is open, beside it. One
-- preset, chosen there: a line for each of its consumables with something to do
-- here (what is missing to take, what is too many to put away), and the buttons
-- that have something to do. Opened by itself when there is something to take or
-- too much.
-------------------------------------------------------------------------------
local PAD, ROW_H, MIN_WIDTH, MAX_WIDTH = 10, 18, 170, 360
local LEAST_ROWS, AROUND = 5, 200 -- a screen too short for the lines set: what it has room for (less that much), these at least
local ICON_W, GAP, BUTTON_H = 18, 8, 20 -- an icon and its gap; between a line's columns
local GREEN_HEX, ORANGE_HEX, GREY_HEX, RED_HEX, BLUE_HEX = "66dd66", "ff9933", "999999", "ff4040", "8888ff"
local ELSEWHERE_W = 220 -- that line does not widen the window past this: it wraps
local PREPARE_ICON = "|TInterface\\GossipFrame\\VendorGossipIcon:12:12:0:0|t "
local PREP_HEX = "6fa8ff" -- the tracker's, for a preparation
local WHITE, GREY = { 1, 1, 1 }, { 0.7, 0.7, 0.7 }

-- One visit of the bank or the mailbox: choice = { p, forKey }, picked (by the
-- player), active (the active preset when it was chosen).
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

local function PrepKey() return tostring(ns.char.preparing) .. "/" .. tostring(ns.char.preparingFor) end

-- The preset chosen last, in the window or by preparing it (Presets.SetPreparing),
-- kept from one visit to the next (char.transferPick); nil once the preset is gone.
local function Picked()
	local P, pick = ns.Presets, ns.char.transferPick
	local p = pick and P.Get(pick.id)
	local forKey = p and pick.forKey and P.PreparingFor() or nil
	if not p or not P.VisibleFor(p, forKey or ns.CharKey()) then return nil end
	return { p = p, forKey = forKey }
end

-- The preset the window shows: the one chosen last if it has something to do
-- here, else the one prepared, else the active one if it has, else the first
-- with something, else the one chosen, the active one or the first. Active or
-- not, the same work: emptying the bags of it counts too, but while preparing.
local function DefaultChoice(kind)
	local P = ns.Presets
	local picked = Picked()
	if picked and HasWork(kind, picked, not P.Preparing()) then return picked end
	if P.Preparing() then return { p = P.Preparing(), forKey = P.PreparingFor() } end
	local active = P.Active() and { p = P.Active() }
	if active and HasWork(kind, active, true) then return active end
	for _, p in ipairs(P.Mine()) do
		if HasWork(kind, { p = p }, true) then return { p = p } end
	end
	return picked or active or (P.Mine()[1] and { p = P.Mine()[1] }) or nil
end

local function Choose(choice, picked)
	local old = visit.choice
	if not (old and choice and old.p == choice.p and old.forKey == choice.forKey) then
		ns.MailPrep.Forget()
		if not ns.MailPrep.Sending() then ns.SendUI.Close() end
	end
	if not (old and choice and old.p == choice.p) then visit.offset = 0 end
	visit.choice, visit.picked = choice, picked
end

local function CharName(key) return key and (ns.db.chars[key] and ns.db.chars[key].name or key) end
local function ChoiceName(choice)
	return choice.forKey and L["%s (for %s)"]:format(choice.p.name, CharName(choice.forKey)) or choice.p.name
end

-- What a click on a line does: "take", "extra" or nil.
local function LineAction(kind, d)
	if d.take > 0 and not (kind == "mail" and d.total == 0) then return "take" end
	if d.extra and (kind == "bank" or ns.Catalog.Tradable(d.id) ~= false) then return "extra" end
end

-- The lines with something to do here: { id, bags, want, here, take (missing,
-- here), total and over (of the attachments taken), extra, cache }; and how many
-- are left out: { complete, away (not here), cod (cash on delivery) }.
function TransferUI.Lines(kind, choice)
	local out, left, T, S = {}, { complete = 0, away = 0, cod = 0 }, ns.Transfer, ns.Stock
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
			if LineAction(kind, d) then out[#out + 1] = d
			elseif d.take > 0 then left.cod = left.cod + 1
			elseif d.bags < d.want then left.away = left.away + 1
			elseif d.want > 0 then left.complete = left.complete + 1 end
		end
	end
	return out, left
end

-- Where the missing ones that are not here are: { { text, n, color } } by source,
-- as the tracker's column (the bank or the mail, the characters, to get), and by
-- consumable { { id, places = the same } }.
function TransferUI.Elsewhere(kind, choice)
	local sources, byKey, items, T = {}, {}, {}, ns.Transfer
	for _, r in ipairs(ns.Presets.Shopping(choice.p, choice.forKey)) do
		local places = {}
		local function Add(text, n, color)
			if (n or 0) <= 0 then return end
			places[#places + 1] = { text, n, color }
			local s = byKey[text]
			if not s then
				s = { text, 0, color }
				byKey[text], sources[#sources + 1] = s, s
			end
			s[2] = s[2] + n
		end
		if not r.source then
			if kind == "mail" then Add(L["bank"], T.HereBank(r, choice.forKey), ORANGE_HEX)
			else Add(L["mail"], T.HereMail(r, choice.forKey), ORANGE_HEX) end
			-- in the bank or the mailbox of the one prepared for
			if choice.forKey then Add(CharName(choice.forKey), r.fromBank + r.fromMail, ORANGE_HEX) end
			for _, a in ipairs(r.alts or {}) do Add(a.name, a.n, ORANGE_HEX) end
			if r.untradable == "conjured" then Add(L["to conjure"], r.toGet, BLUE_HEX)
			elseif r.untradable then Add(L["to farm"], r.toGet, BLUE_HEX)
			else Add(L["to buy"], r.toGet, RED_HEX) end
		end
		if #places > 0 then items[#items + 1] = { id = r.id, places = places } end
	end
	-- what is to get last
	local function Last(s) return s[3] ~= ORANGE_HEX and 1 or 0 end
	for i, s in ipairs(sources) do s.at = i end
	table.sort(sources, function(a, b)
		if Last(a) ~= Last(b) then return Last(a) < Last(b) end
		return a.at < b.at
	end)
	return sources, items
end
local function PlacesText(places)
	local parts = {}
	for _, s in ipairs(places) do parts[#parts + 1] = W.Color(s[3], s[1] .. " " .. s[2]) end
	return table.concat(parts, W.Color(GREY_HEX, ", "))
end

local function TakeHere(kind, choice, id)
	if kind == "bank" then ns.Transfer.TakeFromBank(choice, id) else ns.Transfer.TakeFromMail(choice, id) end
end
local function PutHere(kind, choice, all, id)
	if kind == "bank" then ns.Transfer.Store(choice, all, id) else ns.SendUI.Open(choice, all, id) end
end

local function LineTooltip(row)
	local d, kind, choice = row.data, Kind(), visit and visit.choice
	if not (d and kind and choice) then return end
	local T, lines = ns.Transfer, {}
	local function Add(text, color) lines[#lines + 1] = { text, color[1], color[2], color[3] } end
	Add((kind == "bank" and L["In the bank: %d"] or L["In the mail: %d"]):format(d.here), GREY)
	if d.cache then Add(L["%s must be in the bags to use the Jujus."]:format(ns.Catalog.Name(d.id)), WHITE) end
	local action = LineAction(kind, d)
	if action == "take" then
		local list, missing = (kind == "bank" and T.PlanBank or T.PlanMail)(choice, d.id)
		if kind == "mail" then
			local counts = {}
			for _, att in ipairs(list) do counts[#counts + 1] = att.n end
			Add(L["Attachments taken: %s"]:format(table.concat(counts, " + ")), WHITE)
		end
		if (d.over or 0) > 0 then Add(L["+%d extra: the attachments come whole."]:format(d.over), ORANGE) end
		if missing > 0 then Add(L["Not enough bag room: %d more free slot(s) needed."]:format(missing), RED)
		else Add((kind == "bank" and L["Click: take %d from bank"] or L["Click: take %d from mail"]):format(d.total or d.take), GREEN) end
	elseif action == "extra" then
		Add(L["%d past the count to keep"]:format(d.extra), ORANGE)
		Add((kind == "bank" and L["Click: store %d in the bank"] or L["Click: send %d by mail"]):format(d.extra), GREEN)
	end
	if kind == "mail" then lines[#lines + 1] = Expiry(ns.CharKey(), d.id) end
	W.ItemTooltip(row, d.id, lines)
end

-- The buttons with something to do. Each: { text, click(), tip() }; nil without.
-- tip: what the lines do not say, none when they say it all. One that cannot be
-- done now (no room) says so there, and at its click.
local function ToWhom()
	local alt = ns.Stock.BankAltName()
	Line(alt and L["To %s, your bank alt. You check, then click Send."]:format(alt) or L["You write who it goes to, then click Send."], WHITE)
end

local function TakeState(kind, choice)
	local T, _ = ns.Transfer, nil
	local text, list, missing, extra = L["Take what's missing"], nil, nil, 0
	if kind == "bank" then
		_, missing, list = T.PlanBank(choice)
	else
		list, missing, _, extra = T.PlanMail(choice)
	end
	if #list == 0 then return nil end
	-- the surplus in its text; a short one when the lines are narrower
	return { text = extra > 0 and L["Take what's missing (%d extra)"]:format(extra) or text,
		short = extra > 0 and L["Take (%d extra)"]:format(extra) or nil, click = function() TakeHere(Kind(), choice) end,
		tip = missing > 0 and function() Line(L["Not enough bag room: %d more free slot(s) needed."]:format(missing), RED) end or nil }
end

local function PutState(kind, choice, all)
	local T = ns.Transfer
	local click = function() PutHere(Kind(), choice, all) end
	if kind == "bank" then
		local moves, missing, items = T.PlanStore(choice, all)
		if #items == 0 then return nil end
		return { text = all and L["Store all"] or L["Store extra"], click = click, tip = (all or missing > 0) and function()
			if all then Items(items) end -- those under the count to keep have no line
			if #moves == 0 then Line(L["The bank is full: %d more free slot(s) needed."]:format(missing), RED)
			elseif missing > 0 then Line(L["Not everything fits in the bank: %d more free slot(s) needed."]:format(missing), ORANGE) end
		end or nil }
	end
	local plan = ns.MailPrep.Plan(choice, all)
	if #plan == 0 then return nil end
	return { text = all and L["Send all"] or L["Send extra"], click = click, tip = ToWhom }
end

-- For another character at the mailbox: what it needs, in a mail to it.
local function ForState(choice)
	local plan, _, inMail = ns.MailPrep.Plan(choice)
	if #plan == 0 then return nil end
	return { text = L["Send to %s"]:format(CharName(choice.forKey)), click = function() PutHere(Kind(), choice, false) end, tip = function()
		Line(L["What your bags hold of what it needs. You check, then click Send."], WHITE)
		if inMail > 0 then Line(L["%d in your mailbox: take them first."]:format(inMail), ORANGE) end
	end }
end

-- Not preparing: the tracker then shows where everything of it is. Preparing:
-- the same place stops it.
local function PrepareState(choice)
	if ns.Presets.Preparing() then
		return { text = PREPARE_ICON .. W.Color(PREP_HEX, L["Stop preparing"]), click = function() ns.Presets.SetPreparing(nil) end }
	end
	return { text = PREPARE_ICON .. L["Prepare"], click = function() ns.Presets.SetPreparing(choice.p.id) end, tip = function()
		Line(L["The tracker lists this preset's consumables with what is missing and where to find it: bank, mail, your other characters, or to get. Until you stop or enter an instance."], WHITE)
	end }
end

-- What there is to do, for the icon's tooltip: in the buttons' own words.
function TransferUI.Todo(kind, choice)
	local out, take, extra = {}, 0, 0
	for _, d in ipairs((TransferUI.Lines(kind, choice))) do
		local action = LineAction(kind, d)
		if action == "take" then take = take + (d.total or d.take)
		elseif action == "extra" then extra = extra + d.extra end
	end
	local function Count(label, items)
		local n = 0
		for _, item in ipairs(items) do n = n + item.n end
		if n > 0 then out[#out + 1] = L["%s: %d"]:format(label, n) end
	end
	local parts = {}
	if take > 0 then parts[#parts + 1] = L["%d to take"]:format(take) end
	if extra > 0 then parts[#parts + 1] = L["%d extra"]:format(extra) end
	if #parts > 0 then out[1] = table.concat(parts, ", ") end
	if choice.forKey then
		if kind == "mail" then Count(L["Send to %s"]:format(CharName(choice.forKey)), (ns.MailPrep.Plan(choice))) end
	elseif #parts == 0 and not (ns.Presets.Preparing() or ns.Presets.Active()) then
		if kind == "bank" then Count(L["Store all"], ns.Transfer.StoreItems(choice, true))
		else Count(L["Send all"], (ns.MailPrep.Plan(choice, true))) end
	end
	if #out == 0 then out[1] = L["Nothing to do here"] end
	return out
end

local function SetState(b, state)
	b.state = state
	b:SetShown(state ~= nil)
	if not state then return end
	b:SetEnabled(not state.disabled)
	b:SetText(state.text)
	b:SetWidth(1) -- never narrower than its text: its least width
	b.least = math.ceil(tonumber(b:GetWidth()) or 80)
	if b.hover then b.Tip() end -- what is left, as it moves
end

local function CreateAction(f)
	local b = W.Button(f, "", 60, BUTTON_H)
	if b.SetNormalFontObject then b:SetNormalFontObject("GameFontNormalSmall") end
	if b.SetHighlightFontObject then b:SetHighlightFontObject("GameFontHighlightSmall") end
	-- greyed, it still says why
	if b.SetMotionScriptsWhileDisabled then b:SetMotionScriptsWhileDisabled(true) end
	function b.Tip()
		if not (b.state and b.state.tip) then return GameTooltip:Hide() end
		W.TipOpen(b)
		GameTooltip:SetText(b.state.text)
		b.state.tip()
		W.TipShow()
	end
	b:SetScript("OnClick", function() if b.state and not b.state.disabled then b.state.click() end end)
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
	-- on the right: "15/20", then what moves: "+5" to take, "-3" to put away
	row.move = W.Text(row, "GameFontHighlightSmall")
	row.move:SetJustifyH("RIGHT")
	row.move:SetPoint("RIGHT", row, "RIGHT", 0, 0)
	row.count = W.Text(row, "GameFontDisableSmall")
	row.count:SetJustifyH("RIGHT")
	row.name = W.Text(row, "GameFontHighlightSmall")
	row.name:SetJustifyH("LEFT")
	if row.name.SetWordWrap then row.name:SetWordWrap(false) end
	row.name:SetPoint("LEFT", row, "LEFT", ICON_W, 0)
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

-- Its settings, here and in the Settings tab (same values, same words).
function TransferUI.GetScale() return ns.settings.transferScale or 1 end
function TransferUI.SetScale(v)
	ns.settings.transferScale = math.abs(v - 1) > 0.001 and v or nil
	TransferUI.Update()
	ns.ConfigUI.RefreshSettings()
end
-- The tracker's choices (Lines while preparing).
function TransferUI.LinesText()
	local n = tonumber(ns.settings.transferLines) or 15
	return n > 0 and tostring(n) or L["All"]
end
function TransferUI.LinesMenu(_, root)
	for _, c in ipairs(ns.ConfigUI.LOOK_CHOICES.prepLines) do
		root:CreateRadio(c[2], function() return ns.settings.transferLines == c[1] end, function()
			ns.settings.transferLines = c[1]
			TransferUI.Update()
			ns.ConfigUI.RefreshSettings()
		end)
	end
end

-- Its place, for the bank and for the mailbox apart.
function TransferUI.Docked(kind) return (ns.settings.transferPos or {})[kind] == nil end
function TransferUI.SetDocked(kind, docked)
	local pos = ns.settings.transferPos or {}
	if docked then
		pos[kind] = nil
	elseif pos[kind] == nil then
		-- where it is now; not shown: centered until dragged
		local f = TransferUI.frame
		local shown = f and f:IsShown() and Kind() == kind
		local left, top = shown and tonumber(f:GetLeft()), shown and tonumber(f:GetTop())
		pos[kind] = left and top and { left, top } or {}
	end
	ns.settings.transferPos = next(pos) and pos or nil
	TransferUI.Update()
	ns.ConfigUI.RefreshSettings()
end
function TransferUI.PlacementMenu(root, kind)
	W.DockRadios(root, function() return TransferUI.Docked(kind) end, function(docked) TransferUI.SetDocked(kind, docked) end,
		kind == "bank" and L["Beside the bank's window."] or L["Beside the mailbox's window."], true)
end

-- The cog: all the settings, the place, the mails' default recipient, the
-- lines, the size.
local function CogMenu(_, root)
	W.SettingsEntry(root, "transfer")
	local kind = Kind()
	if kind then
		root:CreateTitle(L["Placement"])
		TransferUI.PlacementMenu(root, kind)
	end
	root:CreateDivider()
	-- in a menu of its own: an account may have twenty characters
	local alt = ns.Stock.BankAltName()
	local entry = root:CreateButton(alt and L["Bank alt: %s"]:format(ns.ConfigUI.BankAltText()) or L["Bank alt: None"])
	if not alt then W.ExplainEntry(entry, L["Bank alt: None"], L["You type the recipient yourself."]) end
	ns.ConfigUI.BankAltMenu(entry)
	W.ValueEntry(root, L["Lines"], function(menu) TransferUI.LinesMenu(_, menu) end)
	root:CreateDivider()
	W.ValueEntry(root, L["Scale"], function(menu) W.SizeRadios(menu, TransferUI.GetScale, TransferUI.SetScale) end)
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
				ns.char.transferPick = { id = choice.p.id, forKey = choice.forKey ~= nil or nil }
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
	ns.ConfigUI.RefreshSettings()
end

-- Minimized: an icon in its place, kept for the bank and for the mail when
-- the player minimizes it. Else minimized while there is nothing to do there;
-- once expanded in a visit (something to do, the player's click), it stays so
-- until the bank or the mailbox closes: never minimized under the mouse.
local function Minimized(kind) return (ns.settings.transferMin or {})[kind] == true end
local function Idle(kind)
	if Minimized(kind) then return true end
	if visit.expanded or not visit.choice then return false end
	return not HasWork(kind, visit.choice, not ns.Presets.Preparing())
end
function TransferUI.SetMinimized(kind, on)
	local min = ns.settings.transferMin or {}
	min[kind] = on or nil
	ns.settings.transferMin = next(min) and min or nil
	if visit then visit.expanded = not on or nil end
	TransferUI.Update()
end

-- The mails being sent, their summary: not without the window.
local function StopMails()
	ns.MailPrep.Stop()
	ns.SendUI.Close()
end

-- fn every so many seconds, only while the frame shows: its script goes with it.
local function WhileShown(f, every, fn)
	local since = 0
	local function Tick(self, elapsed)
		since = since + (elapsed or 0)
		if since < every or ns.InCombat() then return end
		since = 0
		fn(self)
	end
	f:HookScript("OnShow", function(self) self:SetScript("OnUpdate", Tick) end)
	f:HookScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)
end

local function Create()
	local f = W.SideWindow("PreparedTransfer", MIN_WIDTH, PAD, CogMenu, function() TransferUI.KeepPlace() end)
	TransferUI.frame = f
	f.overWindow = true -- W.SyncOver
	f.rows = {}
	-- never closed: shown as long as the bank or the mailbox is, minimized in its
	-- place by the player
	f.close:Hide()
	f.close:SetScript("OnShow", f.close.Hide)
	f.min = CreateFrame("Button", nil, f)
	f.min:SetSize(14, 14)
	f.min:SetPoint("TOPRIGHT", f, "TOPRIGHT", -5, -5)
	f.gear:ClearAllPoints()
	f.gear:SetPoint("RIGHT", f.min, "LEFT", -4, 0)
	f.min.dash = f.min:CreateTexture(nil, "ARTWORK")
	f.min.dash:SetColorTexture(1, 0.82, 0, 1)
	f.min.dash:SetSize(10, 2)
	f.min.dash:SetPoint("BOTTOM", 0, 3)
	f.min:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	f.min:SetScript("OnClick", function()
		local kind = Kind()
		if not kind or ns.InCombat() then return end
		GameTooltip:Hide()
		StopMails()
		TransferUI.SetMinimized(kind, true)
	end)
	f.min:SetScript("OnEnter", function(self)
		W.TipOpen(self)
		GameTooltip:SetText(L["Minimize"])
		W.TipShow()
	end)
	f.min:SetScript("OnLeave", function() GameTooltip:Hide() end)
	f.name:SetPoint("RIGHT", f, "RIGHT", -46, 0) -- before the two buttons
	f.preset = W.DropButton(f, 120, PresetMenu)
	f.preset:SetPoint("TOPLEFT", PAD, -PAD - 20)
	f.preset:SetPoint("RIGHT", f, "RIGHT", -PAD, 0)
	f.sub:Hide()
	-- the title: what is not listed, in its tooltip; a drag moves the window too
	local hit = CreateFrame("Frame", nil, f)
	f.titleHit = hit
	hit:SetPoint("TOPLEFT", f.titleIcon, "TOPLEFT", -2, 2)
	hit:SetPoint("BOTTOMRIGHT", f.name, "BOTTOMRIGHT", 0, -2)
	hit:EnableMouse(true)
	hit:RegisterForDrag("LeftButton")
	hit:SetScript("OnDragStart", function() f:GetScript("OnDragStart")(f) end)
	hit:SetScript("OnDragStop", function() f:GetScript("OnDragStop")(f) end)
	hit:SetScript("OnEnter", function(self)
		local left = visit and visit.left
		if not left then return end
		local parts = {}
		if left.complete > 0 then parts[#parts + 1] = L["%d complete"]:format(left.complete) end
		if left.away > 0 then parts[#parts + 1] = L["%d not here"]:format(left.away) end
		if left.cod > 0 then parts[#parts + 1] = L["%d cash on delivery"]:format(left.cod) end
		if #parts == 0 then return end
		W.TipOpen(self)
		GameTooltip:SetText(f.name:GetText())
		GameTooltip:AddLine(L["Not listed: %s"]:format(table.concat(parts, ", ")), 1, 1, 1, true)
		W.TipShow()
	end)
	hit:SetScript("OnLeave", function() GameTooltip:Hide() end)
	f.empty = W.Text(f, "GameFontDisableSmall", L["Nothing to do here"])
	f.empty:SetPoint("TOPLEFT", PAD, -PAD - 50)
	-- as wide as the longest name and counts
	f.measure = { name = W.Text(f, "GameFontHighlightSmall"), count = W.Text(f, "GameFontDisableSmall"), move = W.Text(f, "GameFontHighlightSmall") }
	for _, t in pairs(f.measure) do t:Hide() end
	f.take, f.extra, f.all, f.prepare = CreateAction(f), CreateAction(f), CreateAction(f), CreateAction(f)
	-- under the lines: where what is not here is, in detail under the mouse
	f.elsewhere = CreateFrame("Frame", nil, f)
	f.elsewhere:EnableMouse(true)
	f.elsewhere.text = W.Text(f.elsewhere, "GameFontHighlightSmall")
	f.elsewhere.text:SetPoint("TOPLEFT")
	f.elsewhere.text:SetJustifyH("LEFT")
	if f.elsewhere.text.SetWordWrap then f.elsewhere.text:SetWordWrap(true) end
	f.elsewhere:SetScript("OnEnter", function(self)
		if not self.items then return end
		W.TipOpen(self)
		GameTooltip:SetText(L["Elsewhere"])
		W.TipList(GameTooltip, self.items, function(item)
			GameTooltip:AddDoubleLine(W.IconName(item.id), PlacesText(item.places), 1, 1, 1, 1, 1, 1)
		end)
		W.TipShow()
	end)
	f.elsewhere:SetScript("OnLeave", function() GameTooltip:Hide() end)
	if f.EnableMouseWheel then f:EnableMouseWheel(true) end
	f:SetScript("OnMouseWheel", function(_, delta)
		if not visit then return end
		TransferUI.Scroll((visit.offset or 0) - delta)
	end)
	f.bar = W.LineBar(f, function(offset) TransferUI.Scroll(offset) end)
	f.bar:Hide()
	WhileShown(f, 0.2, function(self) W.SyncOver(self, self.host) end)
	f:Hide()
	return f
end

-- In the window of the bank or the mailbox (nil: an unknown one), at its own size.
local function PutIn(f, host)
	f.host = host
	if f:GetParent() ~= (host or UIParent) then f:SetParent(host or UIParent) end
	if f.SetIgnoreParentAlpha then f:SetIgnoreParentAlpha(host ~= nil) end
	f:SetScale(W.ScaleIn(host, ns.settings.transferScale or 1))
	f:SetFrameStrata(host and host:GetFrameStrata() or "MEDIUM") -- alone: under the game's windows
	f:ClearAllPoints()
end
-- Without one: where the player dragged the window, else the middle of the screen.
local function PutAlone(f, pos)
	if pos and pos[1] then f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", pos[1], pos[2])
	else f:SetPoint("CENTER", UIParent, "CENTER", 0, 60) end
end

-------------------------------------------------------------------------------
-- Minimized: the addon's icon, as a tab on the side of the bank's or the
-- mailbox's window. Hidden and shown with it, as its child.
-------------------------------------------------------------------------------
local TAB_SIZE, EDGE_EVERY = 28, 3 -- seconds: a panel of that window opened since

local function TabTooltip(tab)
	local kind, choice = Kind(), visit and visit.choice
	if not (kind and choice) then return end
	W.TipOpen(tab)
	GameTooltip:SetText(L["%s: %s"]:format(ns.DISPLAY_NAME, kind == "bank" and L["Bank"] or L["Mail"]))
	for _, text in ipairs(TransferUI.Todo(kind, choice)) do Line(text, WHITE) end
	Line(L["Click: expand"], GREEN)
	W.TipShow()
end

-- On the side of its window, where there is room.
local function PlaceTab(tab)
	local host = tab.host
	tab.back:SetShown(host ~= nil and not tab.skinned)
	if not host then return end
	local scale = tonumber(tab:GetEffectiveScale()) or 1
	local ok, side, x, y = pcall(TransferUI.EdgeSlot, host, TAB_SIZE * scale)
	if not ok then side, x, y = "RIGHT", 0, -SLOT_TOP * scale end
	local left = side == "LEFT"
	tab:ClearAllPoints()
	tab:SetPoint(left and "TOPRIGHT" or "TOPLEFT", host, left and "TOPLEFT" or "TOPRIGHT", x / scale, y / scale)
	-- the game's side tab (the spell book's), turned over on the left
	tab.back:ClearAllPoints()
	tab.back:SetPoint(left and "TOPRIGHT" or "TOPLEFT", left and 3 or -3, 10)
	tab.back:SetTexCoord(left and 1 or 0, left and 0 or 1, 0, 1)
end

local function CreateTab()
	local tab = CreateFrame("Button", "PreparedTransferTab", UIParent)
	TransferUI.tab = tab
	tab.overWindow = true -- W.SyncOver
	tab:SetSize(TAB_SIZE, TAB_SIZE)
	tab:SetClampedToScreen(true)
	tab.back = tab:CreateTexture(nil, "BACKGROUND")
	tab.back:SetTexture("Interface\\SpellBook\\SpellBook-SkillLineTab")
	tab.back:SetSize(TAB_SIZE * 2, TAB_SIZE * 2)
	tab.icon = tab:CreateTexture(nil, "ARTWORK")
	tab.icon:SetAllPoints(tab)
	tab.icon:SetTexture(ns.ICON)
	tab:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	ns.Skin.Track("icon", tab)
	tab:SetScript("OnClick", function()
		local kind = Kind()
		if not kind or ns.InCombat() then return end
		TransferUI.SetMinimized(kind, false)
	end)
	tab:SetScript("OnEnter", function(self) self.hover = true; TabTooltip(self) end)
	tab:SetScript("OnLeave", function(self) self.hover = nil; GameTooltip:Hide() end)
	tab:SetScript("OnHide", function(self) if self.hover then self.hover = nil; GameTooltip:Hide() end end)
	local placed = 0
	WhileShown(tab, 0.2, function(self)
		W.SyncOver(self, self.host)
		if GetTime() - placed < EDGE_EVERY then return end
		placed = GetTime()
		PlaceTab(self)
	end)
	tab:Hide()
	return tab
end

local function ShowTab(kind)
	local tab = TransferUI.tab or CreateTab()
	local host = TransferUI.Window(kind) or nil
	PutIn(tab, host)
	if not host then PutAlone(tab, (ns.settings.transferPos or {})[kind]) end
	PlaceTab(tab)
	W.SyncOver(tab, host)
	tab:Show()
	if tab.hover then TabTooltip(tab) end -- what is left, as it moves
end

local function HideAll()
	if TransferUI.frame then TransferUI.frame:Hide() end
	if TransferUI.tab then TransferUI.tab:Hide() end
end

-- Beside the window of the bank or the mailbox, in it (W.SyncOver); where the
-- player dragged it; an unknown window: the middle of the screen.
local function Place(f, kind)
	local host = TransferUI.Window(kind) or nil
	PutIn(f, host)
	local pos = (ns.settings.transferPos or {})[kind]
	if host and not pos then
		-- past the tabs of the game's bank
		local tabs = 0
		if host == rawget(_G, "BankFrame") then
			-- they show a little after the window: measured until then, not each time
			if not visit.tabs or GetTime() - visit.since < 2 then
				local ok, w = pcall(TransferUI.BankTabsWidth, host)
				visit.tabs = ok and w or 0
			end
			tabs = visit.tabs / (tonumber(f:GetEffectiveScale()) or 1)
		end
		f:SetPoint("TOPLEFT", host, "TOPRIGHT", 4 + tabs, 0)
	else
		PutAlone(f, pos)
	end
	W.SyncOver(f, host)
end

local function CountText(d) return d.want > 0 and d.bags .. "/" .. d.want or tostring(d.bags) end
local function MoveText(kind, d)
	if LineAction(kind, d) == "take" then return W.Color(GREEN_HEX, "+" .. (d.total or d.take)) end
	return W.Color(ORANGE_HEX, "-" .. d.extra)
end

local function DrawLine(row, kind, d, moveW, countW)
	row.data = d
	row.icon:SetTexture(ns.Catalog.Icon(d.id))
	row.name:SetText(ns.Catalog.Name(d.id))
	row.count:SetText(CountText(d))
	row.count:SetPoint("RIGHT", row, "RIGHT", -moveW - GAP, 0)
	row.name:SetPoint("RIGHT", row, "RIGHT", -moveW - countW - 2 * GAP, 0)
	row.move:SetText(MoveText(kind, d))
	if row.hover then LineTooltip(row) end
end

-- The widths of the columns, over every line (the same as it scrolls).
local function Measure(f, kind)
	local w = { name = 0, count = 0, move = 0 }
	for _, d in ipairs(visit.lines) do
		for key, text in pairs({ name = ns.Catalog.Name(d.id), count = CountText(d), move = MoveText(kind, d) }) do
			f.measure[key]:SetText(text)
			w[key] = math.max(w[key], W.TextWidth(f.measure[key]))
		end
	end
	visit.widths = w
	return #visit.lines > 0 and ICON_W + w.name + w.count + w.move + 2 * GAP or 0
end

-- How many lines show before it scrolls: the setting (0: all), on this screen.
local function Rows(f)
	local set = tonumber(ns.settings.transferLines) or 15
	local height = (tonumber(UIParent:GetHeight()) or 0) * (tonumber(UIParent:GetEffectiveScale()) or 1) / (tonumber(f:GetEffectiveScale()) or 1)
	local room = height > 0 and math.max(LEAST_ROWS, math.floor((height - AROUND) / ROW_H)) or math.huge
	return math.min(set > 0 and set or math.huge, room)
end

-- The lines in sight, from visit.offset; returns the y under them.
local function DrawLines(f, kind)
	local lines = visit.lines
	local most = Rows(f)
	local shown = math.min(#lines, most)
	visit.offset = math.max(0, math.min(visit.offset or 0, #lines - shown))
	local top = -PAD - 48
	local y = top
	for i = 1, shown do
		local row = f.rows[i] or CreateLine(f, i)
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, y)
		row:SetPoint("RIGHT", f, "RIGHT", -PAD, 0)
		DrawLine(row, kind, lines[visit.offset + i], visit.widths.move, visit.widths.count)
		row:Show()
		y = y - ROW_H
	end
	for i = shown + 1, #f.rows do f.rows[i]:Hide(); f.rows[i].data = nil end
	if #lines > most then
		f.bar:ClearAllPoints()
		f.bar:SetPoint("TOPRIGHT", f, "TOPRIGHT", -2, top)
		f.bar:Set({ offset = visit.offset, room = shown, lines = #lines }, shown * ROW_H)
	else
		f.bar:Hide()
	end
	return y
end

-- The wheel, the bar: the lines alone are drawn again, as they were worked out.
function TransferUI.Scroll(offset)
	local f, kind = TransferUI.frame, Kind()
	if not (visit and visit.lines and kind and f and f:IsShown()) then return end
	offset = math.max(0, math.min(offset, #visit.lines - Rows(f)))
	if offset == visit.offset then return end
	visit.offset = offset
	DrawLines(f, kind)
end

-- That line, from y down; returns the y under it.
local function DrawElsewhere(f, y, room)
	local e = f.elsewhere
	if not e:IsShown() then return y end
	e.text:SetWidth(room)
	local height = tonumber(e.text:GetStringHeight()) or 0
	if height <= 0 then height = 12 * math.ceil(W.TextWidth(e.text) / room) end
	e:ClearAllPoints()
	e:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, y)
	e:SetSize(room, height)
	return y - height - 6
end

local function DrawWindow(f, kind)
	local choice = visit.choice
	Place(f, kind)
	ns.TrackerUI.PaintLike(f)
	f.titleIcon:SetTexture(ns.ICON)
	f.name:SetText(kind == "bank" and L["Bank"] or L["Mail"])
	f.preset:SetText(ChoiceName(choice))
	visit.lines, visit.left = TransferUI.Lines(kind, choice)
	SetState(f.take, TakeState(kind, choice))
	if choice.forKey then
		-- its counts are its own: nothing here is too many, but for a mail to it
		SetState(f.extra, kind == "mail" and ForState(choice) or nil)
		SetState(f.all, nil)
	else
		SetState(f.extra, PutState(kind, choice, false))
		-- preparing: the bags are filled, not emptied; greyed, to be found
		local all = PutState(kind, choice, true)
		if all and ns.Presets.Preparing() then
			local why = kind == "bank" and L["Not while preparing: stop the preparation to store everything."]
				or L["Not while preparing: stop the preparation to send everything."]
			all = { text = all.text, disabled = true, click = function() end, tip = function() Line(why, RED) end }
		end
		SetState(f.all, all)
	end
	SetState(f.prepare, PrepareState(choice))
	local sources, items = TransferUI.Elsewhere(kind, choice)
	local e = f.elsewhere
	e.items = items
	e:SetShown(#sources > 0)
	e.text:SetWidth(0)
	e.text:SetText(#sources > 0 and W.Color(GREY_HEX, L["Elsewhere: %s"]:format("")) .. PlacesText(sources) or "")
	local function Least(b) return b:IsShown() and b.least or 0 end
	local pair = f.extra:IsShown() and f.all:IsShown()
	local need = math.max(Measure(f, kind), Least(f.extra) + Least(f.all) + (pair and 6 or 0),
		W.TextWidth(f.preset.label) + 32, W.TextWidth(f.empty), Least(f.prepare),
		#sources > 0 and math.min(ELSEWHERE_W, W.TextWidth(e.text)) or 0, MIN_WIDTH - 2 * PAD)
	local short = f.take:IsShown() and f.take.state.short
	if short and f.take.least > need then
		f.take:SetText(short)
		f.take:SetWidth(1)
		f.take.least = math.ceil(tonumber(f.take:GetWidth()) or 80)
	end
	need = math.max(need, Least(f.take))
	local width = math.min(MAX_WIDTH, need + 2 * PAD)
	f:SetWidth(width)
	local y = DrawLines(f, kind)
	if #visit.lines > 0 then y = y - 6 end
	local room = width - 2 * PAD
	y = DrawElsewhere(f, y, room)
	local nothing = #visit.lines == 0 and #sources == 0 and not (f.take:IsShown() or f.extra:IsShown() or f.all:IsShown())
	f.empty:SetShown(nothing)
	if nothing then y = y - 20 end
	local function Put(b, x, w)
		b:SetWidth(w)
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", f, "TOPLEFT", PAD + x, y)
	end
	if f.take:IsShown() then
		Put(f.take, 0, room)
		y = y - BUTTON_H - 4
	end
	if pair then
		-- what is over shared between the two
		local more = math.floor((room - 6 - f.extra.least - f.all.least) / 2)
		Put(f.extra, 0, f.extra.least + more)
		Put(f.all, f.extra.least + more + 6, room - f.extra.least - more - 6)
	elseif f.extra:IsShown() then Put(f.extra, 0, room)
	elseif f.all:IsShown() then Put(f.all, 0, room) end
	if f.extra:IsShown() or f.all:IsShown() then y = y - BUTTON_H - 4 end
	if f.prepare:IsShown() then
		Put(f.prepare, 0, room)
		y = y - BUTTON_H - 4
	end
	f:SetHeight(-y + PAD - 4)
end

-- Everything from here: what is open, the preset, opened or not, drawn.
function TransferUI.Update()
	local kind, f = Kind(), TransferUI.frame
	if not kind then
		if visit then ns.MailPrep.Forget() end
		visit = nil
		return HideAll()
	end
	if ns.InCombat() then return HideAll() end
	if not visit or visit.kind ~= kind then visit = { kind = kind, since = GetTime() } end
	local p = visit.choice and visit.choice.p
	local known = p and ns.Presets.Get(p.id) == p
	-- the preparation changed: its preset, whatever was chosen
	local same = known and visit.prep == PrepKey()
	-- the preset first shown stays, done or not, until another is active
	local stays = same and (visit.picked or visit.active == ns.Presets.Active())
	-- a preparation stopped: the preset shown stays (for this character now)
	local stopped = known and not same and not ns.Presets.Preparing() and ns.Presets.VisibleFor(p, ns.CharKey())
	if stopped then
		Choose({ p = p }, visit.picked)
		visit.prep, visit.active = PrepKey(), ns.Presets.Active()
	elseif not stays then
		Choose(DefaultChoice(kind), false)
		visit.prep, visit.active = PrepKey(), ns.Presets.Active()
	end
	-- shown as long as the bank or the mailbox is: minimized by the player
	if not visit.choice then return HideAll() end
	if Idle(kind) then
		if f then f:Hide() end
		return ShowTab(kind)
	end
	if TransferUI.tab then TransferUI.tab:Hide() end
	visit.expanded = true
	f = f or Create()
	if f.dragging and f:IsShown() then return end -- drawn once dropped
	f.dragging = nil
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
	TransferUI.SetMinimized(Kind(), false) -- asked for: the window itself
end

function TransferUI.OnLogin()
	ns.Stock.Listen(TransferUI.RequestUpdate)
	ns.Presets.Listen(TransferUI.RequestUpdate)
	ns.On("MAIL_SHOW", TransferUI.RequestUpdate)
	-- an item of its lines loaded; not one the game has not (asked for again at
	-- each drawing, it would draw without end)
	local loaded = ns.Debounce(0.3, TransferUI.RequestUpdate, "bank and mail window (item data)")
	ns.On("GET_ITEM_INFO_RECEIVED", function(_, id, success)
		if success == false or not (visit and visit.choice) then return end
		for _, d in ipairs(visit.lines or {}) do if d.id == id then return loaded() end end
	end)
	-- the bank's tabs, shown a little after its window
	ns.On("BANKFRAME_OPENED", function() C_Timer.After(0.5, TransferUI.RequestUpdate) end)
	ns.On("PLAYER_REGEN_DISABLED", HideAll)
	ns.On("PLAYER_REGEN_ENABLED", TransferUI.RequestUpdate)
end
ns.RegisterModule(TransferUI)
