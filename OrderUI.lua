-- ShConsums - OrderUI
-- The editor's Order drawer: the consumables of the selected preset from left
-- to right, as the rebuff button would use them for a full rebuff with no
-- buff on (Rebuff.Order), those its mode skips muted (light mode, set on the
-- tracker). On the active preset, those it skips on the move are pale. Opened
-- by a small button on its upper edge, it goes up from the footer over the bottom of the list, which keeps its
-- size. Worked out only when the preset changed, never in combat; the pale
-- ones follow the button's own refresh.
local _, ns = ...
local L = ns.L -- the client's language (Locales.lua)
local W = ns.Widgets

local OrderUI = { name = "OrderUI" }
ns.OrderUI = OrderUI

local ICON, GAP, LINE_H = 20, 2, 26 -- an icon, between two of them, a line of them
local PAD, SEP = 8, 8 -- inside the drawer's edge; on each side of a separator
local BAR_W = 22 -- the scroll bar, when there is one
local PALE, MUTED = 0.35, 0.45
local TAB_W, TAB_H = 28, 16 -- the button that opens it
-- The steps of the button, in a word each (Rebuff.PHASE_TEXT has the whole
-- text); the food and the elixirs taken with it are one. Without a food or a
-- drink nobody sits.
local SEATED, ELIXIRS = L["seated"], L["elixirs"]
local STAGES = { L["instant"], L["standing still"], SEATED, SEATED, L["after the meal"], L["flask"] }
local FOOD_PHASE = 3

-------------------------------------------------------------------------------
-- The drawer's parts
-------------------------------------------------------------------------------
local function IconTooltip(b)
	local row = b.row
	if not row then return end
	GameTooltip:SetOwner(b, "ANCHOR_TOP")
	GameTooltip:SetText(ns.Catalog.Name(row.id))
	if row.c and ns.Catalog.WEAPON_KINDS[row.c.k] and row.entry.slot ~= "auto" then
		GameTooltip:AddLine(row.entry.slot == "oh" and L["Off hand"] or L["Main hand"], 1, 1, 1)
	end
	if b.manual then
		GameTooltip:AddLine(L["Use manually"], unpack(ns.Presets.MANUAL_RGB))
		GameTooltip:AddLine(ns.Presets.MANUAL_TEXT, 1, 1, 1, true)
	elseif b.insteadOf then
		GameTooltip:AddLine(L["Instead of %s, when that one cannot be used."]:format(ns.Catalog.Name(b.insteadOf)), 1, 1, 1, true)
	elseif b.notLight then
		GameTooltip:AddLine(L["Not marked Light: the rebuff button skips it in light mode."], 1, 1, 1, true)
	else
		GameTooltip:AddLine(L["%d of %d"]:format(b.place, b.total), 1, 0.82, 0)
		GameTooltip:AddLine(ns.Rebuff.IsDrink(row) and L["drink (sit and drink)"] or ns.Rebuff.PhaseText(b.phase), 0.7, 0.7, 0.7, true)
	end
	if b.held then GameTooltip:AddLine(L["Skipped while you move."], 1, 0.6, 0.2, true) end
	GameTooltip:Show()
end

local function CreateIcon(parent)
	local b = CreateFrame("Frame", nil, parent)
	b:SetSize(ICON, ICON)
	b:EnableMouse(true)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetAllPoints()
	b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	b:SetScript("OnEnter", IconTooltip)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return b
end
local function CreateLabel(parent)
	local fs = W.Text(parent, "GameFontDisableSmall")
	if fs.SetWordWrap then fs:SetWordWrap(false) end
	return fs
end
local function CreateSeparator(parent)
	local t = parent:CreateTexture(nil, "ARTWORK")
	t:SetSize(1, ICON)
	t:SetColorTexture(1, 1, 1, 0.25)
	return t
end

-- Parts drawn again at each layout, kept from one to the next.
local function Take(d, kind, create)
	local pool = d[kind]
	pool.used = pool.used + 1
	local part = pool[pool.used]
	if not part then
		part = create(d.content)
		pool[pool.used] = part
	end
	part:ClearAllPoints()
	part:Show()
	return part
end
local KINDS = { "icons", "labels", "seps" }
local function Release(d)
	for _, kind in ipairs(KINDS) do
		for _, part in ipairs(d[kind]) do part:Hide() end
		d[kind].used = 0
	end
	d.none:Hide()
end

local function CreateDrawer(f)
	local d = CreateFrame("Frame", "PreparedOrder", f.presetsPage)
	OrderUI.drawer = d
	d:Hide()
	-- over the list's lines, under the drop zone and the questions
	local function Raise() d:SetFrameLevel((tonumber(f:GetFrameLevel()) or 1) + 20) end
	Raise()
	d:SetPoint("BOTTOMLEFT", f.footer, "TOPLEFT", 0, 0)
	d:SetPoint("BOTTOMRIGHT", f.footer, "TOPRIGHT", 0, 0)
	d:SetHeight(LINE_H)
	-- it covers the list: neither a click nor the wheel goes through
	d:EnableMouse(true)
	d:EnableMouseWheel(true)
	d.bg = d:CreateTexture(nil, "BACKGROUND")
	d.bg:SetAllPoints()
	d.bg:SetColorTexture(0.07, 0.07, 0.07, 1)
	d.line = d:CreateTexture(nil, "ARTWORK")
	d.line:SetHeight(1)
	d.line:SetPoint("TOPLEFT")
	d.line:SetPoint("TOPRIGHT")
	d.line:SetColorTexture(1, 0.82, 0, 0.35)
	ns.Skin.Track("band", d)
	-- its shadow on the list, paler upwards
	for i, alpha in ipairs({ 0.45, 0.28, 0.14, 0.06 }) do
		local s = d:CreateTexture(nil, "BACKGROUND")
		s:SetHeight(2)
		s:SetPoint("BOTTOMLEFT", d, "TOPLEFT", 0, (i - 1) * 2)
		s:SetPoint("BOTTOMRIGHT", d, "TOPRIGHT", 0, (i - 1) * 2)
		s:SetColorTexture(0, 0, 0, alpha)
	end
	d.scroll = ns.Skin.Track("scroll", CreateFrame("ScrollFrame", nil, d, "UIPanelScrollFrameTemplate"))
	d.scroll.scrollBarHideable = true
	W.SmoothScroll(d.scroll, LINE_H)
	d.content = CreateFrame("Frame", nil, d.scroll)
	d.content:SetSize(1, 1)
	d.scroll:SetScrollChild(d.content)
	for _, kind in ipairs(KINDS) do d[kind] = { used = 0 } end
	d.none = W.Text(d.content, "GameFontDisableSmall", L["Nothing here for the rebuff button to use."])
	d.none:SetPoint("LEFT", d.content, "TOPLEFT", 0, -ICON / 2)
	d.none:Hide()

	d:SetScript("OnShow", function()
		Raise()
		OrderUI.Mark() -- not followed while hidden
		ns.ConfigUI.FitEscape()
	end)
	d:SetScript("OnHide", function(self)
		-- closed by Escape: closed for the next time too (not when its window or
		-- its tab goes, it is then still shown itself)
		if not self:IsShown() and not self.quiet then
			ns.settings.orderOpen = nil
		end
		OrderUI.DrawTab()
		ns.ConfigUI.FitContent()
		ns.ConfigUI.FitEscape()
	end)
	return d
end

-------------------------------------------------------------------------------
-- Layout
-------------------------------------------------------------------------------
-- The order as runs of icons: { label, units = { { icon, ... }, ... } }, an icon
-- { row, phase, place, total, insteadOf, manual, notLight }; a unit is one press, with
-- those used in its place behind it.
local function Runs(steps, manual, light)
	local runs, sits, total, place = {}, false, 0, 0
	for _, step in ipairs(steps) do
		sits = sits or step.phase == FOOD_PHASE
		if not step.notLight then total = total + 1 end
	end
	local function Skipped(row) return light and not row.entry.light end
	for _, step in ipairs(steps) do
		if not step.notLight then place = place + 1 end
		local label = STAGES[step.phase]
		if label == SEATED and not sits then label = ELIXIRS end
		local run = runs[#runs]
		if not run or run.label ~= label then
			run = { label = label, units = {} }
			runs[#runs + 1] = run
		end
		local unit = { { row = step.row, phase = step.phase, place = place, total = total, notLight = step.notLight } }
		for _, row in ipairs(step.others) do unit[#unit + 1] = { row = row, insteadOf = step.row.id, notLight = Skipped(row) } end
		table.insert(run.units, unit)
	end
	if #manual > 0 then
		local run = { manual = true, units = {} }
		for _, row in ipairs(manual) do table.insert(run.units, { { row = row, manual = true, notLight = Skipped(row) } }) end
		runs[#runs + 1] = run
	end
	return runs
end

-- Draws the runs in room pixels, on as many lines as it takes: a label stays
-- with its first icon, a press with those used in its place. Returns the
-- number of lines.
local function Flow(d, room)
	Release(d)
	local x, line = 0, 0
	local function Put(part, width)
		part:SetPoint("LEFT", d.content, "TOPLEFT", x, -line * LINE_H - ICON / 2)
		x = x + width
	end
	for _, run in ipairs(d.runs) do
		local label, labelW = nil, 0
		if run.label then
			label = Take(d, "labels", CreateLabel)
			label:SetText(run.label)
			labelW = W.TextWidth(label)
		end
		for i, unit in ipairs(run.units) do
			local width = #unit * (ICON + GAP) - GAP
			local lead = i == 1 and (x > 0 and 2 * SEP + 1 - GAP or 0) + (label and labelW + 4 or 0) or 0
			if x > 0 and x + lead + width > room then x, line = 0, line + 1 end
			if i == 1 then
				-- none at the start of a line, but before the manual ones, always
				if x > 0 or (run.manual and line > 0) then
					x = x > 0 and x + SEP - GAP or 0
					Put(Take(d, "seps", CreateSeparator), 1 + SEP)
				end
				if label then Put(label, labelW + 4) end
			end
			for _, icon in ipairs(unit) do
				local b = Take(d, "icons", CreateIcon)
				b.row, b.phase, b.place, b.total = icon.row, icon.phase, icon.place, icon.total
				b.insteadOf, b.manual, b.notLight = icon.insteadOf, icon.manual, icon.notLight
				b.icon:SetTexture(ns.Catalog.Icon(icon.row.id))
				if b.icon.SetDesaturated then b.icon:SetDesaturated(icon.notLight and true or false) end
				Put(b, ICON + GAP)
			end
		end
	end
	d.none:SetShown(#d.runs == 0)
	return line + 1
end

-- Draws what was worked out: the icons, the height they take, at most half of the list's (scrolled past it).
function OrderUI.Layout()
	local d = OrderUI.drawer
	if not (d and d.runs) then return end
	local room = (tonumber(ns.ConfigUI.frame.footer:GetWidth()) or ns.ConfigUI.WIDTH - 8) - 2 * PAD
	local max = math.floor(ns.ConfigUI.ListHeight() / 2)
	local function Height(lines) return lines * LINE_H - (LINE_H - ICON) end
	local height = Height(Flow(d, room))
	d.full = height + 2 * PAD
	d.scrolls = d.full > max
	if d.scrolls then
		room = room - BAR_W
		height = Height(Flow(d, room))
	end
	d.max = max
	d:SetHeight(math.min(height + 2 * PAD, max))
	d.scroll:ClearAllPoints()
	d.scroll:SetPoint("TOPLEFT", d, "TOPLEFT", PAD, -PAD)
	d.scroll:SetPoint("BOTTOMRIGHT", d, "BOTTOMRIGHT", -PAD - (d.scrolls and BAR_W or 0), PAD)
	d.content:SetSize(math.max(1, room), height)
	local bar = d.scroll.ScrollBar
	if bar then bar:SetShown(d.scrolls) end
	if not d.scrolls then d.scroll:SetVerticalScroll(0) end
	OrderUI.Mark()
end

-- On the active preset, those the button skips on the move pale. Called by the
-- button's refresh (Rebuff.Refresh); none in a fight (off: one begins).
function OrderUI.Mark(off)
	local d = OrderUI.drawer
	if not (d and d:IsVisible()) then return end
	local p = not (off or ns.InCombat()) and not ns.Presets.Preparing() and ns.Presets.Active() or nil
	if p and p.id ~= d.id then p = nil end
	local held = p and ns.Rebuff.HeldPhases(p)
	for i = 1, d.icons.used do
		local b = d.icons[i]
		b.held = held and b.place and not b.notLight and held[b.phase] or false
		b:SetAlpha((b.insteadOf or b.manual or b.held) and PALE or b.notLight and MUTED or 1)
	end
end

-- The window's height changed: laid out again only when it matters.
function OrderUI.FitHeight()
	local d = OrderUI.drawer
	if not (d and d.runs) then return end
	local max = math.floor(ns.ConfigUI.ListHeight() / 2)
	if max == d.max or not (d.scrolls or d.full > max) then return end
	OrderUI.Layout()
	ns.ConfigUI.FitContent()
end

-------------------------------------------------------------------------------
-- State
-------------------------------------------------------------------------------
function OrderUI.Shown()
	local d = OrderUI.drawer
	return d ~= nil and d:IsVisible() and true or false
end
function OrderUI.UnderMouse() return OrderUI.Shown() and OrderUI.drawer:IsMouseOver() and true or false end

-- What it hides of the list, its tab included; the list's panel starts a
-- little above the footer.
function OrderUI.Covered()
	local d = OrderUI.drawer
	return d and d:IsShown() and math.max(0, (tonumber(d:GetHeight()) or 0) + TAB_H - 6) or 0
end

-- What the order depends on: the preset, its mode, and the weapons in hand
-- (a stone on Auto goes on one or both).
local function Signature(p, light)
	local hands = ns.Tracker.hands
	local out = { p.id, tostring(light), tostring(hands.mh), tostring(hands.oh) }
	for _, e in ipairs(p.items) do
		out[#out + 1] = table.concat({ e.id, e.slot or "", e.off and "x" or "", e.light and "l" or "", e.manual and "m" or "" }, ":")
	end
	return table.concat(out, " ")
end

local function HideQuietly(d)
	d.quiet = true
	d:Hide()
	d.quiet = nil
end

-- The editor was refreshed, p selected (nil: none).
function OrderUI.Refresh(p)
	OrderUI.preset = p
	local d = OrderUI.drawer
	if not (p and ns.settings.orderOpen) then
		if d and d:IsShown() then HideQuietly(d) end
		OrderUI.DrawTab()
		return
	end
	if ns.InCombat() then
		-- after the fight; nothing meanwhile rather than another preset's
		OrderUI.pending = true
		if d and d.id ~= p.id and d:IsShown() then HideQuietly(d) end
		return
	end
	d = d or CreateDrawer(ns.ConfigUI.frame)
	local light = ns.Presets.LightMode(p)
	local sig = Signature(p, light)
	if sig ~= d.sig then
		d.sig, d.id = sig, p.id
		local steps, manual = ns.Rebuff.Order(p)
		d.runs = Runs(steps, manual, light)
		OrderUI.Layout()
	end
	d:Show()
	OrderUI.DrawTab()
end

function OrderUI.Toggle()
	local p = OrderUI.preset
	if not p then return end
	if ns.settings.orderOpen then
		ns.settings.orderOpen = nil
	elseif ns.InCombat() then
		return ns.Print(L["Not during a fight"])
	else
		ns.settings.orderOpen = true
	end
	OrderUI.Refresh(p)
	ns.ConfigUI.FitContent()
end

-------------------------------------------------------------------------------
-- Its button: on the drawer's upper edge, centred; on the footer's while closed
-------------------------------------------------------------------------------
function OrderUI.CreateTab(f)
	local b = W.Button(f.presetsPage, "", TAB_W, TAB_H) -- an arrow, no word: its tooltip names it
	OrderUI.tab = b
	b:SetFrameLevel((tonumber(f:GetFrameLevel()) or 1) + 25) -- over the drawer too
	b.arrow = b:CreateTexture(nil, "OVERLAY")
	b.arrow:SetSize(16, 16)
	b.arrow:SetPoint("CENTER")
	b:SetScript("OnClick", function() GameTooltip:Hide(); OrderUI.Toggle() end)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(L["Order of the rebuff button"])
		GameTooltip:AddLine(L["What each press uses, from the first to the last, for a full rebuff with no buff on."], 1, 1, 1, true)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	OrderUI.DrawTab()
	return b
end

-- Its place and its arrow (the way it goes).
function OrderUI.DrawTab()
	local b, d = OrderUI.tab, OrderUI.drawer
	if not b then return end
	local open = d ~= nil and d:IsShown() and true or false
	b:ClearAllPoints()
	b:SetPoint("BOTTOM", open and d or ns.ConfigUI.frame.footer, "TOP", 0, -1)
	b.arrow:SetTexture(open and "Interface\\Buttons\\UI-ScrollBar-ScrollDownButton-Up" or "Interface\\Buttons\\UI-ScrollBar-ScrollUpButton-Up")
end

function OrderUI.OnLogin()
	ns.On("PLAYER_REGEN_DISABLED", function() OrderUI.Mark(true) end)
	ns.On("PLAYER_REGEN_ENABLED", function()
		if not OrderUI.pending then return end
		OrderUI.pending = nil
		ns.ConfigUI.Refresh()
	end)
end
ns.RegisterModule(OrderUI)
