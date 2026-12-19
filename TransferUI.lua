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
	for _, item in ipairs(items) do GameTooltip:AddLine(item.n .. " " .. W.IconName(item.id), 0.8, 0.8, 0.8) end
end
local function Line(text, color) GameTooltip:AddLine(text, color[1], color[2], color[3], true) end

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

-- The preset prepared, else the active one, else the first with something to do,
-- and whether there is (opens: asked only when that may open the window).
local function DefaultChoice(kind, opens)
	local P = ns.Presets
	local p, forKey = P.Preparing(), P.PreparingFor()
	if not p then p, forKey = P.Active(), nil end
	if p then
		local choice = { p = p, forKey = forKey }
		return choice, opens and HasWork(kind, choice)
	end
	for _, p in ipairs(P.Mine()) do
		if HasWork(kind, { p = p }, true) then return { p = p }, true end
	end
	return P.Mine()[1] and { p = P.Mine()[1] } or nil, false
end

local function PrepKey() return tostring(ns.char.preparing) .. "/" .. tostring(ns.char.preparingFor) end

local function Choose(choice, picked)
	local old = visit.choice
	if not (old and choice and old.p == choice.p and old.forKey == choice.forKey) then ns.MailPrep.Forget() end
	if not (old and choice and old.p == choice.p) then visit.offset = 0 end
	visit.choice, visit.picked = choice, picked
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
	if kind == "mail" then lines[#lines + 1] = Expiry(ns.CharKey(), d.id) end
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
	-- in the tracker's cog's order: the settings first, the place, its own, the size
	root:CreateButton(L["Settings"], function() ns.ConfigUI.OpenSettings() end)
	root:CreateDivider()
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
	root:CreateTitle(L["Mail"])
	-- in a menu of its own: an account may have twenty characters
	ns.ConfigUI.BankAltMenu(root:CreateButton(L["Bank alt: %s"]:format(ns.ConfigUI.BankAltText())))
	root:CreateTitle(L["Scale"])
	W.SizeRadios(root, function() return ns.settings.transferScale or 1 end, function(v)
		ns.settings.transferScale = math.abs(v - 1) > 0.001 and v or nil
		TransferUI.Update()
	end)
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
		TransferUI.Scroll((visit.offset or 0) - delta)
	end)
	f.bar = W.LineBar(f, function(offset) TransferUI.Scroll(offset) end)
	f.bar:Hide()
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
	if f:GetParent() ~= (host or UIParent) then f:SetParent(host or UIParent) end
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
			-- they show a little after the window: measured until then, not each time
			if not visit.tabs or GetTime() - visit.since < 2 then
				local ok, w = pcall(TransferUI.BankTabsWidth, host)
				visit.tabs = ok and w or 0
			end
			tabs = visit.tabs / (tonumber(f:GetEffectiveScale()) or 1)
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

-- The lines in sight, from visit.offset; returns the y under them.
local function DrawLines(f, kind)
	local lines = visit.lines
	local most = f.underTracker and MAX_UNDER or MAX_ROWS
	local shown = math.min(#lines, most)
	visit.offset = math.max(0, math.min(visit.offset or 0, #lines - shown))
	f.more:SetText(#lines > most and L["%d-%d of %d"]:format(visit.offset + 1, visit.offset + shown, #lines) or "")
	local top = -PAD - 72
	local y = top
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
	offset = math.max(0, math.min(offset, #visit.lines - (f.underTracker and MAX_UNDER or MAX_ROWS)))
	if offset == visit.offset then return end
	visit.offset = offset
	DrawLines(f, kind)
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
	visit.lines = TransferUI.Lines(kind, choice)
	local y = DrawLines(f, kind)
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
	if not visit or visit.kind ~= kind then visit = { kind = kind, since = GetTime() } end
	local p = visit.choice and visit.choice.p
	local known = p and ns.Presets.Get(p.id) == p
	-- the preparation changed: its preset, whatever was chosen
	local same = known and visit.prep == PrepKey()
	-- once open, the first preset with something to do stays, done or not
	local stays = same and (visit.picked or (visit.open and not ns.Presets.Preparing() and not ns.Presets.Active()))
	if not stays then
		local choice, work = DefaultChoice(kind, not visit.open and not visit.closed)
		Choose(choice, false)
		if work and not visit.closed then visit.open = true end
		visit.prep = PrepKey()
	end
	if not (visit.open and visit.choice) then
		if f then f:Hide() end
		return
	end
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
	TransferUI.Update()
	visit.open, visit.closed = true, false
	TransferUI.Update()
end

function TransferUI.OnLogin()
	ns.Stock.Listen(TransferUI.RequestUpdate)
	ns.Presets.Listen(TransferUI.RequestUpdate)
	ns.On("MAIL_SHOW", TransferUI.RequestUpdate)
	-- an item of its lines loaded; not one the game has not (asked for again at
	-- each drawing, it would draw without end)
	local loaded = ns.Debounce(0.3, TransferUI.RequestUpdate, "bank and mail window (item data)")
	ns.On("GET_ITEM_INFO_RECEIVED", function(_, id, success)
		if success == false or not (visit and visit.open) then return end
		for _, d in ipairs(visit.lines or {}) do if d.id == id then return loaded() end end
	end)
	-- the bank's tabs, shown a little after its window
	ns.On("BANKFRAME_OPENED", function() C_Timer.After(0.5, TransferUI.RequestUpdate) end)
	ns.On("PLAYER_REGEN_DISABLED", function() if TransferUI.frame then TransferUI.frame:Hide() end end)
	ns.On("PLAYER_REGEN_ENABLED", TransferUI.RequestUpdate)
end
ns.RegisterModule(TransferUI)
