-- ShConsums - Widgets
-- Small UI helpers shared by the tracker and the configuration window.
local _, ns = ...
local L = ns.L -- the client's language (Locales.lua)

local W = {}
ns.Widgets = W

-- A frame the game hides in combat and shows out of it (a visibility state
-- driver), over the whole screen: the parent of what can only act out of
-- combat (the rebuff button, the tracker's line buttons). Its children are
-- shown or hidden by the addon out of combat, as before.
function W.CombatHider(name)
	local ok, holder = pcall(CreateFrame, "Frame", name, UIParent, "SecureHandlerStateTemplate")
	if not ok then holder = CreateFrame("Frame", name, UIParent) end
	holder:SetAllPoints(UIParent)
	holder:EnableMouse(false)
	if RegisterStateDriver then RegisterStateDriver(holder, "visibility", "[combat] hide; show") end
	return holder
end

function W.Button(parent, text, width, height)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	-- never narrower than its text (a longer translation): the width given
	-- is a minimum
	local setText, setWidth = b.SetText, b.SetWidth
	local function Fit(self)
		local fs = self.GetFontString and self:GetFontString()
		local w = fs and tonumber(fs:GetStringWidth())
		setWidth(self, math.max(self.minWidth, w and (w + 20) or 0))
	end
	function b:SetText(t) setText(self, t); Fit(self) end
	function b:SetWidth(w) self.minWidth = w; Fit(self) end
	b.minWidth = width or 80
	b:SetSize(b.minWidth, height or 22)
	b:SetText(text)
	return b
end

function W.Check(parent, label, onClick)
	local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	cb:SetSize(24, 24)
	cb.label = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	cb.label:SetPoint("LEFT", cb, "RIGHT", 2, 0)
	cb.label:SetText(label)
	cb:SetHitRectInsets(0, -((cb.label:GetStringWidth() or 60) + 4), 0, 0)
	if onClick then cb:SetScript("OnClick", function(self) onClick(self:GetChecked() and true or false) end) end
	-- disabled: the label greys out with the box
	local enable = cb.SetEnabled
	function cb:SetEnabled(on)
		enable(self, on)
		if on then self.label:SetTextColor(1, 1, 1) else self.label:SetTextColor(0.5, 0.5, 0.5) end
	end
	return cb
end

-------------------------------------------------------------------------------
-- Tooltips. One of an element of a window of the addon opens against that window,
-- outside it, level with the element; it grows upwards rather than under the
-- window. On the right, or the side its tipSide says: "near", the nearest to the
-- element (the editor), "left" for all in it (its Order drawer: a row of icons
-- keeps one side). The other one without room there or with another window of the
-- addon in the way. Never further than against the window: with no free side it
-- covers the other one, near the mouse. W.TipOpen(owner), its lines, then
-- W.TipShow() (again after a line added later).
-------------------------------------------------------------------------------
local TIP_GAP, TIP_LINES = 4, 10 -- from the window; the lines of a list
local TIP_ROOM = 300 -- the width a side is chosen for: the same whatever the tooltip
local tipWindows, tipOwner = {}, nil
local tipFill -- what fills it again instead of its owner (W.TipRefill)
local tipFilling, tipLong = false, false -- between W.TipOpen and W.TipShow; a list cut short in it

-- f is one of these windows; side: its tipSide (a part of it may have its own).
function W.TipWindow(f, side)
	f.tipWindow, f.tipSide = true, side
	tipWindows[#tipWindows + 1] = f
	return f
end

-- On the screen, in pixels; nil without a rect.
local function Rect(f)
	local scale = tonumber(f:GetEffectiveScale()) or 1
	local left, right, top, bottom = tonumber(f:GetLeft()), tonumber(f:GetRight()), tonumber(f:GetTop()), tonumber(f:GetBottom())
	if not (left and right and top and bottom) then return nil end
	return { left = left * scale, right = right * scale, top = top * scale, bottom = bottom * scale }
end

local function WindowOf(owner)
	local f = owner
	while f and not f.tipWindow do f = f:GetParent() end
	return f or owner
end

-- The side asked for: that of the closest of its parents with one, up to the window.
local function RightFirst(owner, window, o, rect)
	local f = owner
	while f ~= window and not f.tipSide do f = f:GetParent() end
	if f.tipSide == "near" then return rect.right - o.right <= o.left - rect.left end
	return f.tipSide ~= "left"
end

-- Whether that side of the window has that width on the screen.
local function OnScreen(rect, screen, right, width)
	if right then return rect.right + width <= screen.right end
	return rect.left - width >= screen.left
end
-- And no other window of the addon there, at any height of this one.
local function Free(window, rect, right, width)
	local left = right and rect.right or rect.left - width
	for _, f in ipairs(tipWindows) do
		local o = f ~= window and f:IsVisible() and Rect(f)
		if o and o.top > rect.bottom and o.bottom < rect.top and o.left < left + width and o.right > left then return false end
	end
	return true
end

local function PlaceTip()
	local tip, window = GameTooltip, WindowOf(tipOwner)
	local scale = tonumber(tip:GetEffectiveScale()) or 1
	local width, height = tonumber(tip:GetWidth()), tonumber(tip:GetHeight())
	local o, rect, screen = Rect(tipOwner), Rect(window), Rect(UIParent)
	tip:ClearAllPoints()
	if not (o and rect and screen and width and height) then
		return tip:SetPoint("TOPLEFT", window, "TOPRIGHT", TIP_GAP, 0)
	end
	width, height = (width + TIP_GAP) * scale, height * scale
	local first, room, right = RightFirst(tipOwner, window, o, rect), (TIP_ROOM + TIP_GAP) * scale, nil
	for _, free in ipairs({ true, false }) do
		for _, side in ipairs({ first, not first }) do
			if right == nil and OnScreen(rect, screen, side, room) and (not free or Free(window, rect, side, room)) then right = side end
		end
	end
	-- a wider one than that, or no room for that much on either side
	if right == nil or not OnScreen(rect, screen, right, width) then
		right = screen.right - rect.right >= rect.left - screen.left
	end
	local x = right and rect.right / scale + TIP_GAP or rect.left / scale - TIP_GAP
	local side = right and "LEFT" or "RIGHT"
	-- no lower than its window (nor than the screen): held by its bottom then
	local floor = math.max(math.min(rect.bottom, o.bottom), screen.bottom)
	if o.top - height < floor then
		tip:SetPoint("BOTTOM" .. side, UIParent, "BOTTOMLEFT", x, math.max(math.min(floor, screen.top - height), screen.bottom) / scale)
	else
		tip:SetPoint("TOP" .. side, UIParent, "BOTTOMLEFT", x, math.min(o.top, screen.top) / scale)
	end
end

function W.TipOpen(owner)
	tipOwner, tipFill, tipFilling, tipLong = owner, nil, true, false
	GameTooltip:SetOwner(owner, "ANCHOR_NONE")
	GameTooltip:ClearAllPoints()
	GameTooltip:SetPoint("TOPLEFT", WindowOf(owner), "TOPRIGHT", TIP_GAP, 0)
end
-- Shift pressed or released over a list cut short: the tooltip filled again, by
-- its element's own OnEnter. Listened to only while such a one shows.
local shiftWatch = CreateFrame("Frame")
shiftWatch:SetScript("OnEvent", function(self, _, key)
	if not (tipLong and GameTooltip:IsShown() and GameTooltip:IsOwned(tipOwner)) then
		return self:UnregisterEvent("MODIFIER_STATE_CHANGED")
	end
	if key ~= "LSHIFT" and key ~= "RSHIFT" then return end
	local by = tipFill or tipOwner
	local fill = by:GetScript("OnEnter")
	if fill then fill(by) end
end)
-- Asked by a tooltip with more to show with Shift (between W.TipOpen and W.TipShow).
function W.TipLong() tipLong = true end
-- An element over the owner that adds its lines to the tooltip: filled again by
-- its OnEnter, which calls the owner's.
function W.TipRefill(by) tipFill = by end

-- Placed once shown: its size is known then.
function W.TipShow()
	tipFilling = false
	-- its element's menu open (a right-click on it): never over it
	if W.MenuOpenFor and W.MenuOpenFor(tipOwner) then return GameTooltip:Hide() end
	GameTooltip:Show()
	PlaceTip()
	if tipLong then shiftWatch:RegisterEvent("MODIFIER_STATE_CHANGED") end
end

-- A window of the addon just shown while one of its tooltips is open (the note
-- of the rebuff button): the tooltip placed again, off it if there is room.
function W.TipPlace()
	if tipOwner and GameTooltip:IsShown() and GameTooltip:IsOwned(tipOwner) then PlaceTip() end
end

-- How many of a list of n a tooltip shows: most lines at most, the last one for the
-- rest (W.TipMore); all of them with Shift.
function W.TipCount(n, most)
	if n <= most then return n end
	if tipFilling then tipLong = true end
	return IsShiftKeyDown() and n or most - 1
end
-- That line. In a menu's tooltip, filled by the game once: nothing about Shift.
function W.TipMore(n)
	return (tipFilling and L["and %d more (Shift: all)"] or L["and %d more"]):format(n)
end

-- A list in a tooltip: draw(row) for each, TIP_LINES lines at most (or most).
-- Returns how many were drawn.
function W.TipList(tooltip, rows, draw, most)
	local shown = W.TipCount(#rows, most or TIP_LINES)
	for i = 1, shown do draw(rows[i]) end
	if shown < #rows then tooltip:AddLine(W.TipMore(#rows - shown), 0.6, 0.6, 0.6) end
	return shown
end

-- { { id, n } } with one entry for each item, its counts added up.
function W.SumItems(items)
	local out, byId = {}, {}
	for _, item in ipairs(items) do
		local sum = byId[item.id]
		if not sum then
			sum = { id = item.id, n = 0 }
			byId[item.id], out[#out + 1] = sum, sum
		end
		sum.n = sum.n + item.n
	end
	return out
end

-- What a label does not say, in its tooltip: on a menu's entry, on a box.
local function Explanation(tooltip, title, text)
	tooltip:SetText(title)
	tooltip:AddLine(text, 1, 1, 1, true)
end
function W.ExplainEntry(entry, title, text)
	if entry and entry.SetTooltip then
		entry:SetTooltip(function(tooltip) Explanation(tooltip, title, text) end)
	end
	return entry
end
-- An entry greyed, its tooltip saying why (nil: not greyed).
function W.GreyEntry(entry, title, why)
	if not (entry and why) then return end
	if entry.SetEnabled then entry:SetEnabled(false) end
	if entry.SetTooltip then
		entry:SetTooltip(function(tooltip)
			tooltip:SetText(title)
			tooltip:AddLine(why, 1, 0.6, 0.2, true)
		end)
	end
end
-- The same for a box: why() as it is hovered (nil: no tooltip).
function W.GreyBox(cb, title, why)
	if cb.SetMotionScriptsWhileDisabled then cb:SetMotionScriptsWhileDisabled(true) end
	cb:HookScript("OnEnter", function(self)
		local text = why()
		if not text then return end
		W.TipOpen(self)
		GameTooltip:SetText(title)
		GameTooltip:AddLine(text, 1, 0.6, 0.2, true)
		W.TipShow()
	end)
	cb:HookScript("OnLeave", function() GameTooltip:Hide() end)
	return cb
end

-- The cogs' menus (and the minimap button's), in one order: Settings, the
-- placement and its lock, the content, the appearance, the scale or the size,
-- Hide on this character (the rebuff button has none: hidden only by Key only,
-- in Settings).
-- section: the one of the Settings tab it opens at (ConfigUI.OpenSettings).
-- A cog before the label, in every menu: alone above a divider, the entry would
-- read as a header.
function W.SettingsEntry(root, section)
	local label = "|TInterface\\Buttons\\UI-OptionsButton:16:16:0:0|t " .. L["Settings"]
	root:CreateButton(label, function() ns.ConfigUI.OpenSettings(section) end)
	root:CreateDivider()
end
-- Docked or Floating, the same words for each; to what it is docked: in the
-- tooltip. window: a window, feminine in French.
function W.DockedText(docked, window)
	if window then return docked and L["Docked (window)"] or L["Floating (window)"] end
	return docked and L["Docked"] or L["Floating"]
end
function W.DockRadios(root, docked, set, to, window)
	local text = W.DockedText(true, window)
	-- the element moves away from under its menu: closed
	local function Set(on) set(on); return MenuResponse and MenuResponse.CloseAll or nil end
	W.ExplainEntry(root:CreateRadio(text, function() return docked() end, function() return Set(true) end), text, to)
	return root:CreateRadio(W.DockedText(false, window), function() return not docked() end, function() return Set(false) end)
end
-- A lock's box, with a padlock open or closed as it is (the menu is built again by
-- a click: the lock is in its W.StaysOpen's shape). why: greyed, its reason.
local function Padlock(locked) -- tools/gen_media.py
	return "Interface\\AddOns\\Prepared\\Media\\" .. (locked and "lock" or "unlock")
end
W.Padlock = Padlock
function W.LockEntry(root, label, locked, toggle, why)
	local icon = "|T" .. Padlock(locked()) .. ":16:16:0:0|t "
	W.GreyEntry(root:CreateCheckbox(icon .. label, locked, toggle), label, why)
end
-- The same in the Settings tab: the padlock before the label, as the box is.
-- why(): greyed, its reason.
local LOCK_W = 16
function W.LockBox(parent, label, onClick, why)
	local cb = W.Check(parent, label, onClick)
	cb.padlock = cb:CreateTexture(nil, "ARTWORK")
	cb.padlock:SetSize(LOCK_W, LOCK_W)
	cb.padlock:SetPoint("LEFT", cb, "RIGHT", 2, 0)
	cb.label:SetPoint("LEFT", cb.padlock, "RIGHT", 4, 0)
	cb:SetHitRectInsets(0, -((cb.label:GetStringWidth() or 60) + LOCK_W + 8), 0, 0)
	local check, enable = cb.SetChecked, cb.SetEnabled
	function cb:SetChecked(on)
		check(self, on)
		self.padlock:SetTexture(Padlock(on))
	end
	function cb:SetEnabled(on)
		enable(self, on)
		self.padlock:SetDesaturated(not on)
		self.padlock:SetAlpha(on and 1 or 0.5)
	end
	return W.GreyBox(cb, label, why)
end
function W.HideEntry(root, hide, back)
	root:CreateDivider()
	W.ExplainEntry(root:CreateButton(L["Hide on this character"], hide), L["Hide on this character"], back)
end

function W.ExplainBox(cb, title, text)
	cb:HookScript("OnEnter", function(self)
		W.TipOpen(self)
		Explanation(GameTooltip, title, text)
		W.TipShow()
	end)
	cb:HookScript("OnLeave", function() GameTooltip:Hide() end)
	return cb
end

function W.Text(parent, template, text)
	local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlightSmall")
	if text then fs:SetText(text) end
	return fs
end

-- The width a text takes as drawn (the font and the UI scale change it),
-- rounded up with a pixel to spare: cut at its exact width, the game may
-- write "..." at some scales. Only for a text whose width is free (one anchor).
function W.TextWidth(fs)
	local w = tonumber(fs:GetStringWidth()) or 0
	return w > 0 and math.ceil(w) + 1 or 0
end

-- An item in a list of a tooltip: its icon, then its name.
function W.IconName(id)
	return "|T" .. ns.Catalog.Icon(id) .. ":14:14:0:0:64:64:5:59:5:59|t " .. ns.Catalog.Name(id)
end

-- more(): adds the last lines itself (a list).
function W.ItemTooltip(owner, itemID, extra, more)
	W.TipOpen(owner)
	if GameTooltip.SetItemByID then GameTooltip:SetItemByID(itemID) else GameTooltip:SetHyperlink("item:" .. itemID) end
	for _, line in ipairs(extra or {}) do
		-- a fifth value: shown on the right (a price)
		if line[5] then
			GameTooltip:AddDoubleLine(line[1], line[5], line[2] or 1, line[3] or 1, line[4] or 1, 1, 1, 1)
		else
			GameTooltip:AddLine(line[1], line[2] or 1, line[3] or 1, line[4] or 1, true)
		end
	end
	if more then more() end
	W.TipShow()
end

-------------------------------------------------------------------------------
-- Thin borders. A backdrop's edge of 1 is one unit of the interface, 0.8 or 1.3
-- pixel by the scale: the game rounds each side apart, one is then drawn twice
-- as thick as the other. These are a whole number of pixels, measured again
-- when the scale changes (W.FitBorders, or the frame shown again).
-------------------------------------------------------------------------------
local borders = {}

-- The size of points units, as the nearest whole number of pixels (1 at least),
-- in the units of a frame at that scale.
function W.PixelSize(points, scale)
	local _, height = nil, nil
	if GetPhysicalScreenSize then _, height = GetPhysicalScreenSize() end
	height = tonumber(height)
	if not (height and height > 0 and scale and scale > 0) then return points end
	local pixel = 768 / height / scale -- the interface is 768 units high at scale 1
	return math.max(1, math.floor(points / pixel + 0.5)) * pixel
end

local function FitBorder(frame)
	local edge = frame.pixelEdge
	local size = W.PixelSize(edge.points, tonumber(frame:GetEffectiveScale()) or 1)
	if edge.size == size then return end
	edge.size = size
	edge.top:SetHeight(size)
	edge.bottom:SetHeight(size)
	-- between the two others: a pale color is not drawn twice in the corners
	for _, side in ipairs({ "left", "right" }) do
		local t, point = edge[side], side:upper()
		t:ClearAllPoints()
		t:SetPoint("TOP" .. point, frame, "TOP" .. point, 0, -size)
		t:SetPoint("BOTTOM" .. point, frame, "BOTTOM" .. point, 0, size)
		t:SetWidth(size)
	end
end

-- A border of that color, 1 unit thick or as given, inside the frame's edge.
-- SetBackdropBorderColor changes its color, as a backdrop's.
function W.PixelBorder(frame, r, g, b, a, points)
	local edge = { points = points or 1 }
	frame.pixelEdge = edge
	for _, side in ipairs({ "top", "bottom", "left", "right" }) do edge[side] = frame:CreateTexture(nil, "OVERLAY") end
	edge.top:SetPoint("TOPLEFT")
	edge.top:SetPoint("TOPRIGHT")
	edge.bottom:SetPoint("BOTTOMLEFT")
	edge.bottom:SetPoint("BOTTOMRIGHT")
	function frame:SetBackdropBorderColor(cr, cg, cb, ca)
		for _, side in ipairs({ "top", "bottom", "left", "right" }) do edge[side]:SetColorTexture(cr, cg, cb, ca or 1) end
	end
	frame:SetBackdropBorderColor(r, g, b, a)
	FitBorder(frame)
	frame:HookScript("OnShow", FitBorder)
	borders[#borders + 1] = frame
end

-- What can be moved, unlocked: a translucent green veil, a green edge, over
-- parent (the compact tracker's overlay, the rebuff button, the places it can
-- dock to). Returns a frame of its own, as large as parent, hidden; the mouse
-- left to what is under it unless the caller takes it.
W.MOVE_FILL, W.MOVE_EDGE = { 0.1, 0.7, 0.25, 0.4 }, { 0.25, 0.95, 0.4, 1 }
function W.MoveVeil(parent, frameType)
	local v = CreateFrame(frameType or "Frame", nil, parent)
	v:SetAllPoints(parent)
	v:EnableMouse(false)
	v.veil = v:CreateTexture(nil, "BACKGROUND")
	v.veil:SetAllPoints()
	v.veil:SetColorTexture(unpack(W.MOVE_FILL))
	W.PixelBorder(v, unpack(W.MOVE_EDGE))
	v:Hide()
	return v
end

-- After a scale changed (a window's, the tracker's, the game's).
function W.FitBorders()
	for _, frame in ipairs(borders) do FitBorder(frame) end
end
for _, event in ipairs({ "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }) do
	ns.On(event, function() C_Timer.After(0, W.FitBorders) end) -- once the frames have it
end

function W.Color(hex, text) return "|cff" .. hex .. text .. "|r" end
-- The color of the addon's links to a setting (a note's, the chat's).
W.LINK_COLOR, W.LINK_RGB = "70d6ff", { 0.44, 0.84, 1 }

-------------------------------------------------------------------------------
-- Menus (Blizzard Menu API), opened under their button; a second click on
-- the same button closes the menu. Blizzard closes an open menu on any mouse
-- down outside it, before the button's OnClick: a click arriving right after
-- the menu of the same button closed is that toggle.
-------------------------------------------------------------------------------
local TOGGLE_WINDOW = 0.25
local openMenu, openOwner, closedOwner, closedAt

local function MenuClosed(owner)
	if openOwner == owner then
		closedOwner, closedAt = owner, GetTime()
		openMenu, openOwner = nil, nil
	end
end

local function CanAnchorMenus()
	return MenuUtil.CreateRootMenuDescription and MenuVariants and MenuVariants.GetDefaultContextMenuMixin
		and Menu and Menu.GetManager and Menu.PopulateDescription and CreateAnchor
end

-- A menu of owner's is open (its tooltip kept off it, W.TipShow).
function W.MenuOpenFor(owner)
	return owner ~= nil and openOwner == owner and openMenu ~= nil and openMenu.IsShown ~= nil and openMenu:IsShown() and true or false
end

local function CloseOpenMenu()
	local manager = Menu and Menu.GetManager and Menu.GetManager()
	if manager and manager.CloseMenus then manager:CloseMenus()
	elseif openMenu and openMenu.Hide then openMenu:Hide() end
	openMenu, openOwner = nil, nil
end

-- Size steps in a menu (80 to 120 %, or the steps given), the same for
-- every window's cog; a size set elsewhere (the Settings tab's slider)
-- shows checked among them.
local SIZE_STEPS = { 0.8, 0.9, 1, 1.1, 1.2 }
local function Percent(v) return ("%d%%"):format(math.floor(v * 100 + 0.5)) end
function W.SizeRadios(root, get, set, sizes, fmt, default)
	sizes, fmt, default = sizes or SIZE_STEPS, fmt or Percent, default or 1
	local now = get() or default
	local steps, custom = {}, true
	for _, v in ipairs(sizes) do
		steps[#steps + 1] = v
		if math.abs(v - now) < 0.001 then custom = false end
	end
	if custom then
		steps[#steps + 1] = now
		table.sort(steps)
	end
	for _, v in ipairs(steps) do
		root:CreateRadio(fmt(v), function() return math.abs((get() or default) - v) < 0.001 end,
			function() set(v) end)
	end
end

-- A numbered choice in a menu (lines, scale, size), or a short list of words:
-- one entry, its label on the left, its value in grey on the right; its choices
-- in its submenu. fill(menu) adds them as radios (the
-- Settings tab's fillers, as they are; their tooltips kept). A choice keeps the
-- menu open (the submenu is out of W.StaysOpen's reach) and writes the new value
-- in the entry. The values of a menu share one column, from the labels' left
-- (anchored to the entry's right edge, the game's measure of the entry would
-- feed on itself): as far as the longest label, a gap and the widest value.
-- short: a choice's text -> its words in the submenu and the entry, the context
-- given by the label ("Below", not "Below the tracker").
-- after(): the menu's response after a choice (nil: it stays open), e.g. built
-- again when other entries depend on it, or closed with its owner.
local VALUE_GAP = 16 -- at least, between a label and its value
local VALUE_GREY = { 0.6, 0.6, 0.6 }
-- A text's width in a font, on a font string of its own (never sized: whole).
local measure
local function TextWidthIn(font, text)
	measure = measure or UIParent:CreateFontString(nil, "BACKGROUND")
	if font and measure.SetFontObject then measure:SetFontObject(font) end
	measure:SetText(text)
	local w = measure.GetUnboundedStringWidth and tonumber(measure:GetUnboundedStringWidth())
	if not w or w <= 0 then w = tonumber(measure:GetStringWidth()) or 0 end
	return w
end
function W.ValueEntry(root, label, fill, short, after)
	local choices, now = {}, nil
	local function Short(text) return short and short[text] or text end
	fill({ CreateRadio = function(_, text, selected, set, ...)
		local c = { text = Short(text), selected = selected, set = set, n = select("#", ...), ... }
		choices[#choices + 1] = c
		if not now and selected() then now = c.text end
		return { SetTooltip = function(_, fn) c.tooltip = fn end, SetEnabled = function(_, on) c.disabled = not on end }
	end })
	-- the menu's value entries, for their column
	local group = root.prepValues
	if not group then group = {}; root.prepValues = group end
	group[#group + 1] = { label = label, choices = choices }
	local entry = root:CreateButton(label)
	local value -- the value as drawn
	if entry.AddInitializer then
		-- nothing returned: the game measures the entry, the spacer counted
		entry:AddInitializer(function(frame)
			local fs = frame.fontString
			if not (fs and frame.AttachFontString and frame.AttachTexture) then
				-- no room of its own: after the label, grey
				if fs and now then fs:SetText(label .. "   " .. W.Color("999999", now)) end
				return
			end
			value = frame:AttachFontString()
			local font = fs.GetFontObject and fs:GetFontObject() or GameFontHighlight
			if value.SetFontObject then value:SetFontObject(font) end
			value:SetTextColor(VALUE_GREY[1], VALUE_GREY[2], VALUE_GREY[3])
			-- measured apart: the label's own text is not fitted yet (0 wide)
			local column, own = 0, 0
			for _, g in ipairs(group) do
				local widest = 0
				for _, c in ipairs(g.choices) do widest = math.max(widest, TextWidthIn(font, c.text)) end
				if g.choices == choices then own = widest end
				column = math.max(column, TextWidthIn(font, g.label) + VALUE_GAP + widest)
			end
			column = math.ceil(column)
			-- a font string of the pool keeps its last width: its own, right-justified
			value:SetText(now or "")
			if value.SetWordWrap then value:SetWordWrap(false) end
			if value.SetJustifyH then value:SetJustifyH("RIGHT") end
			value:SetWidth(math.ceil(own) + 2)
			value:ClearAllPoints()
			value:SetPoint("RIGHT", fs, "LEFT", column, 0)
			local spacer = frame:AttachTexture()
			spacer:ClearAllPoints()
			spacer:SetPoint("LEFT", fs, "LEFT", 0, 0)
			spacer:SetSize(column, 1)
		end)
	end
	for _, c in ipairs(choices) do
		local radio = entry:CreateRadio(c.text, c.selected, function(...)
			c.set(...)
			now = c.text
			if value then value:SetText(now) end
			local response = after and after()
			if response ~= nil then return response end
			return MenuResponse and MenuResponse.Refresh or nil
		end, unpack(c, 1, c.n))
		if radio and c.tooltip and radio.SetTooltip then radio:SetTooltip(c.tooltip) end
		if radio and c.disabled and radio.SetEnabled then radio:SetEnabled(false) end
	end
	return entry
end

-- The owner's half of the screen: on the right, at the bottom.
local function ScreenSide(owner)
	local x, y = owner:GetCenter()
	local cx, cy = UIParent:GetCenter()
	x, y, cx, cy = tonumber(x), tonumber(y), tonumber(cx), tonumber(cy)
	if not (x and y and cx and cy) then return false, false end
	local s, us = tonumber(owner:GetEffectiveScale()) or 1, tonumber(UIParent:GetEffectiveScale()) or 1
	return x * s > cx * us, y * s < cy * us
end

-- An entry of a menu whose submenus open to the left: its arrow turned and
-- moved before the text, the text (its box first) set back by as much; an
-- entry without an arrow is set back too, all stay aligned. Added last: the
-- game has placed all of it, and measures the entry after.
local ARROW = 16
local function ArrowToLeft(frame)
	local content = frame.leftTexture1 or frame.fontString
	if not content then return end -- a divider: the whole width
	local _, _, _, x, y = content:GetPoint(1)
	content:SetPoint("LEFT", frame, "LEFT", (tonumber(x) or 0) + ARROW, tonumber(y) or 0)
	-- without an arrow, an empty texture in its place: the width counts it
	local arrow = frame.arrow or frame:AttachTexture()
	arrow:ClearAllPoints()
	arrow:SetSize(ARROW, ARROW)
	arrow:SetPoint("LEFT", frame, "LEFT", 0, 0)
	if frame.arrow then arrow:SetTexCoord(1, 0, 0, 1) end
end

-- The submenus of root opened to its left, their arrows on that side. The game
-- has no setting for it (to the right, flipped only when out of room), but
-- an entry's initializer gets its menu before the game checks the screen's
-- edges: a submenu's first entry anchors it there, its top on its parent's.
local function SubmenusToLeft(root)
	if not root.EnumerateElementDescriptions then return end
	local arrows = false
	for _, entry in root:EnumerateElementDescriptions() do arrows = arrows or entry:HasElements() end
	if not arrows then return end
	for _, entry in root:EnumerateElementDescriptions() do
		-- nothing returned: a size returned would replace the measured one
		entry:AddInitializer(function(frame) ArrowToLeft(frame) end)
		if entry:HasElements() then
			local parent
			entry:AddInitializer(function(frame) parent = frame end)
			for _, first in entry:EnumerateElementDescriptions() do
				first:AddInitializer(function(_, _, menu)
					menu:ClearAllPoints()
					menu:SetPoint("TOPRIGHT", parent, "TOPLEFT")
				end)
				break
			end
			SubmenusToLeft(entry)
		end
	end
end

-- Whether other is level with the menu beside frame: the menu starts level with
-- frame's top and grows down (bottom: with its bottom, growing up). Unknown: it is.
-- (A rebuff button under the tracker: its menu beside the button, the tracker above it.)
local function InTheWay(frame, other)
	local s, so = tonumber(frame:GetEffectiveScale()) or 1, tonumber(other:GetEffectiveScale()) or 1
	local _, bottom = ScreenSide(frame)
	if bottom then
		local top, from = tonumber(other:GetTop()), tonumber(frame:GetBottom())
		return not (top and from) or top * so > from * s
	end
	local low, from = tonumber(other:GetBottom()), tonumber(frame:GetTop())
	return not (low and from) or low * so < from * s
end

-- How far the others stick out of frame on one side (left or right), in
-- UIParent's units: the menu beside frame goes past those level with it too.
local function Overhang(frame, others, left)
	local us = tonumber(UIParent:GetEffectiveScale()) or 1
	local function Edge(f)
		local s = tonumber(f:GetEffectiveScale()) or 1
		local x = tonumber(left and f:GetLeft() or f:GetRight())
		return x and x * s / us
	end
	local edge, out = Edge(frame), 0
	if not edge then return 0 end
	for _, other in ipairs(others) do
		local x = (not other.IsVisible or other:IsVisible()) and InTheWay(frame, other) and Edge(other)
		if x then out = math.max(out, left and edge - x or x - edge) end
	end
	return out
end

-- The width of the last menu opened by an owner beside its frame, in screen
-- pixels: where the next one fits is known before it opens.
local besideWidth = setmetatable({}, { __mode = "k" })
-- Its widest submenu seen, the same way; until one is measured, room kept
-- for a list of values (10 / 15 / 20 / All, a scale, Button / Both).
local besideSub = setmetatable({}, { __mode = "k" })
local SUB_RESERVE = 120

-- A menu w wide (screen pixels) and its submenus fit to the right of frame,
-- past the others.
local function FitsRight(owner, frame, others, w)
	local s, us = tonumber(frame:GetEffectiveScale()) or 1, tonumber(UIParent:GetEffectiveScale()) or 1
	local right, screen = tonumber(frame:GetRight()), tonumber(UIParent:GetRight())
	if not (right and screen and w) then return true end
	local sub = besideSub[owner] or SUB_RESERVE * us
	return right * s + (Overhang(frame, others, false) + 2) * us + w + sub <= screen * us
end

-- Each submenu of root, once shown, measured (next frame: the game lays it
-- out first) into besideSub[owner].
local function MeasureSubmenus(owner, root)
	if not root.EnumerateElementDescriptions then return end
	for _, entry in root:EnumerateElementDescriptions() do
		if entry:HasElements() then
			for _, first in entry:EnumerateElementDescriptions() do
				first:AddInitializer(function(_, _, menu)
					if not (menu and C_Timer) then return end
					C_Timer.After(0, function()
						local w = menu.GetWidth and tonumber(menu:GetWidth())
						if not (w and w > 0) then return end
						w = w * (tonumber(menu:GetEffectiveScale()) or 1)
						besideSub[owner] = math.max(besideSub[owner] or 0, w)
					end)
				end)
				break
			end
		end
	end
end

-- force: open even if this button's menu was just closed (a reopen).
-- inward: the menu and its submenus open toward the middle of the screen.
-- beside (with inward): a function returning the frame the menu changes, then
-- those around it: the menu opens outside them, level with the first, never
-- over them: on the right when it fits there, its submenus too (the game's
-- way), else on the left, its submenus to the left.
function W.OpenMenu(owner, generator, force, inward, beside)
	if not (MenuUtil and MenuUtil.CreateContextMenu) then
		return ns.Print(L["menus are not available on this client"])
	end
	if force then
		CloseOpenMenu()
		closedOwner = nil
	end
	local isOpen = openOwner == owner and ((openMenu and openMenu.IsShown and openMenu:IsShown())
		or (not openMenu and Menu and Menu.GetManager and Menu.GetManager():IsAnyMenuOpen()))
	if isOpen then
		CloseOpenMenu()
		closedOwner = nil
		return
	end
	if closedOwner == owner and closedAt and GetTime() - closedAt < TOGGLE_WINDOW then
		closedOwner = nil
		return
	end
	-- the tooltip of what was hovered: never over the menu (the game draws
	-- tooltips above menus)
	GameTooltip:Hide()
	local fill = generator
	local point, relative, x, y, to = "TOPLEFT", "BOTTOMLEFT", 0, -2, owner
	local frames = {}
	if beside and inward then frames = { beside() } end
	local frame, others, toLeft = frames[1], {}, false
	if inward and frame then
		for i = 2, #frames do others[#others + 1] = frames[i] end
		local w = owner and besideWidth[owner]
		toLeft = w ~= nil and not FitsRight(owner, frame, others, w)
		local _, bottom = ScreenSide(frame)
		local edge = bottom and "BOTTOM" or "TOP"
		point, relative, to = edge .. (toLeft and "RIGHT" or "LEFT"), edge .. (toLeft and "LEFT" or "RIGHT"), frame
		x, y = (Overhang(frame, others, toLeft) + 2) * (toLeft and -1 or 1), 0
	elseif inward and owner then
		local right, bottom = ScreenSide(owner)
		toLeft = right
		local side = right and "RIGHT" or "LEFT"
		point, relative, y = "TOP" .. side, "BOTTOM" .. side, -2
		if bottom then point, relative, y = relative, point, 2 end
	end
	if toLeft then
		generator = function(o, root) fill(o, root); SubmenusToLeft(root) end
	elseif frame and owner then
		-- on the right, the game's submenus: their width kept for the next time
		-- (one flipped now stays so, nothing reopened under the mouse)
		generator = function(o, root) fill(o, root); MeasureSubmenus(owner, root) end
	end
	-- beside, opened on the right: its width kept; past the screen's edge,
	-- opened again on the left (at once when measured now, else next frame)
	local function Check(menu)
		local w = menu and menu.GetWidth and tonumber(menu:GetWidth())
		if not (w and w > 0) then return false end
		besideWidth[owner] = w * (tonumber(menu:GetEffectiveScale()) or 1)
		if not FitsRight(owner, frame, others, besideWidth[owner]) then W.OpenMenu(owner, fill, true, inward, beside) end
		return true
	end
	local function Opened(menu)
		if not (frame and owner) or toLeft or not menu then return menu end
		if not Check(menu) and C_Timer then
			C_Timer.After(0, function() if openMenu == menu and menu:IsShown() then Check(menu) end end)
		end
		return openMenu
	end
	if CanAnchorMenus() then
		local ok, result = pcall(function()
			local root = MenuUtil.CreateRootMenuDescription(MenuVariants.GetDefaultContextMenuMixin())
			if root.AddMenuReleasedCallback then root:AddMenuReleasedCallback(function() MenuClosed(owner) end) end
			Menu.PopulateDescription(generator, owner, root)
			return Menu.GetManager():OpenMenu(owner, root, CreateAnchor(point, to, relative, x, y)) or false
		end)
		if ok then
			openMenu, openOwner = result or nil, owner
			return Opened(result or nil)
		end
	end
	local menu = MenuUtil.CreateContextMenu(owner, generator)
	openMenu, openOwner = menu, owner
	if menu and menu.HookScript then menu:HookScript("OnHide", function() MenuClosed(owner) end) end
	return menu
end

-- Rebuilds an open menu whose content depends on an option just changed
-- in it (a filter): called from the entry's callback, whose return value
-- (MenuResponse.CloseAll) closes the menu; it opens again on the next frame.
function W.ReopenMenu(owner, generator, inward, beside)
	C_Timer.After(0, function() W.OpenMenu(owner, generator, true, inward, beside) end)
	return MenuResponse and MenuResponse.CloseAll or nil
end

-- A menu of settings (the cogs', the minimap button's) that stays open when one
-- of its own boxes or choices is clicked; its buttons and submenus close it (but a
-- submenu's entry that answers MenuResponse.Refresh itself). A choice that moves
-- what the menu hangs from (compact, docked, a side) answers CloseAll itself:
-- the menu is not opened again elsewhere. Its owner hidden by the change: closed.
-- shape(): what its entries depend on (a lock greyed when docked): when a click
-- changes it, the menu is built again.
-- beside: as W.OpenMenu's, for the menu built again.
function W.StaysOpen(generator, shape, inward, beside)
	local function Seen(f) return f == nil or not f.IsVisible or f:IsVisible() end
	local function Build(owner, root)
		-- the game's menu, its own methods left as they are
		local menu = setmetatable({}, { __index = function(_, key)
			local method = root[key]
			if type(method) ~= "function" then return method end
			return function(_, ...) return method(root, ...) end
		end })
		for _, name in ipairs({ "CreateRadio", "CreateCheckbox" }) do
			menu[name] = function(_, text, selected, set, ...)
				return root[name](root, text, selected, function(...)
					local before = shape and shape()
					local response = set(...)
					if response ~= nil then return response end
					if not Seen(owner) then return MenuResponse and MenuResponse.CloseAll or nil end
					if shape and shape() ~= before then return W.ReopenMenu(owner, Build, inward, beside) end
					return MenuResponse and MenuResponse.Refresh or nil
				end, ...)
			end
		end
		generator(owner, menu)
	end
	return Build
end

-- Toggles key in a set stored at holder[field]; an emptied set is removed.
function W.ToggleSet(holder, field, key)
	holder[field] = holder[field] or {}
	if holder[field][key] then holder[field][key] = nil else holder[field][key] = true end
	if next(holder[field]) == nil then holder[field] = nil end
end

-------------------------------------------------------------------------------
-- Panels and dropdown-like buttons
-------------------------------------------------------------------------------
-- A sunken panel that frames one element of a window (a list, a section).
function W.Panel(parent)
	local ok, p = pcall(CreateFrame, "Frame", nil, parent, "InsetFrameTemplate")
	if ok and p then return p end
	p = CreateFrame("Frame", nil, parent, "BackdropTemplate")
	if p.SetBackdrop then
		p:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			edgeSize = 10, insets = { left = 2, right = 2, top = 2, bottom = 2 } })
		p:SetBackdropColor(0, 0, 0, 0.45)
		p:SetBackdropBorderColor(0.45, 0.45, 0.45, 0.9)
	end
	return p
end

-- A flat button that reads as a dropdown: current value and an arrow; it
-- opens generator's menu under itself.
function W.DropButton(parent, width, generator)
	local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
	b:SetSize(width, 22)
	if b.SetBackdrop then
		b:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" })
		b:SetBackdropColor(0, 0, 0, 0.55)
	end
	W.PixelBorder(b, 0.4, 0.4, 0.4, 1)
	b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	b.label:SetPoint("LEFT", 8, 0)
	b.label:SetPoint("RIGHT", b, "RIGHT", -22, 0)
	b.label:SetJustifyH("LEFT")
	if b.label.SetWordWrap then b.label:SetWordWrap(false) end
	b.arrow = b:CreateTexture(nil, "ARTWORK")
	b.arrow:SetSize(16, 16)
	b.arrow:SetPoint("RIGHT", -3, 0)
	b.arrow:SetTexture("Interface\\Buttons\\UI-ScrollBar-ScrollDownButton-Up")
	b:SetHighlightTexture("Interface\\Buttons\\UI-Listbox-Highlight2", "ADD")
	function b:SetText(t) self.label:SetText(t); self.text = t end
	b:SetScript("OnClick", function(self) W.OpenMenu(self, generator) end)
	-- disabled: dimmed box, grey value and label (rowLabel: the text naming
	-- it on its row), no arrow
	local enable = b.SetEnabled
	function b:SetEnabled(on)
		enable(self, on)
		on = on and true or false
		if self.SetBackdrop then
			self:SetBackdropColor(0, 0, 0, on and 0.55 or 0.25)
			self:SetBackdropBorderColor(0.4, 0.4, 0.4, on and 1 or 0.35)
		end
		if on then self.label:SetTextColor(1, 1, 1) else self.label:SetTextColor(0.5, 0.5, 0.5) end
		self.arrow:SetShown(on)
		if self.rowLabel then
			if on then self.rowLabel:SetTextColor(1, 1, 1) else self.rowLabel:SetTextColor(0.5, 0.5, 0.5) end
		end
	end
	return b
end

-- A section title with a thin line under it.
function W.Heading(parent, text)
	local h = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	h:SetText(text)
	h.line = parent:CreateTexture(nil, "ARTWORK")
	h.line:SetHeight(1)
	h.line:SetColorTexture(1, 0.82, 0, 0.25)
	h.line:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -3)
	return h
end

-- Asks for a line of text (a name); onAccept(text). Without the game's
-- dialogs (tests) the default is accepted.
-- A yes / no question; onAccept runs on yes.
-- yes, no: the buttons' texts (nil: the game's Yes and No).
function W.Confirm(text, onAccept, yes, no)
	if not (StaticPopup_Show and StaticPopupDialogs) then return onAccept() end
	StaticPopupDialogs.SHCONSUMS_CONFIRM = StaticPopupDialogs.SHCONSUMS_CONFIRM or {
		OnAccept = function(_, data) if data and data.onAccept then data.onAccept() end end,
		timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
	}
	local dialog = StaticPopupDialogs.SHCONSUMS_CONFIRM
	dialog.text, dialog.button1, dialog.button2 = text, yes or YES or "Yes", no or NO or "No"
	StaticPopup_Show("SHCONSUMS_CONFIRM", nil, nil, { onAccept = onAccept })
end

-- A text to copy (a link): shown selected in a dialog's box; Ctrl+C copies
-- and closes it (Enter or Escape close it too). The box keeps the text
-- whatever is typed.
function W.CopyBox(text, value)
	if not (StaticPopup_Show and StaticPopupDialogs) then return ns.Print(value) end
	StaticPopupDialogs.SHCONSUMS_COPY = StaticPopupDialogs.SHCONSUMS_COPY or {
		button1 = CLOSE or "Close", hasEditBox = true, editBoxWidth = 340, maxLetters = 0,
		timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
		OnShow = function(self, data)
			local box = self.editBox or self.EditBox
			if not box then return end
			box:SetText(data.value); box:HighlightText(); box:SetFocus()
			-- closes itself once copied (Ctrl+C, Cmd+C on a Mac); the popups'
			-- boxes are shared, so the hook acts only while this dialog shows
			box.shcCopyPopup = self
			if not box.shcCopyHooked then
				box.shcCopyHooked = true
				box:HookScript("OnKeyDown", function(b, key)
					local popup = b.shcCopyPopup
					if not (popup and key == "C") then return end
					if not (IsControlKeyDown() or (IsMetaKeyDown and IsMetaKeyDown())) then return end
					C_Timer.After(0.05, function()
						if b.shcCopyPopup == popup and popup:IsShown() then popup:Hide() end
					end)
				end)
			end
		end,
		OnHide = function(self)
			local box = self.editBox or self.EditBox
			if box then box.shcCopyPopup = nil end
		end,
		EditBoxOnTextChanged = function(self, data)
			if data and self:GetText() ~= data.value then self:SetText(data.value); self:HighlightText() end
		end,
		EditBoxOnEnterPressed = function(self) self:GetParent():Hide() end,
		EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
	}
	StaticPopupDialogs.SHCONSUMS_COPY.text = text .. "\n" .. L["Ctrl+C to copy (closes by itself)"]
	StaticPopup_Show("SHCONSUMS_COPY", nil, nil, { value = value })
end

function W.Prompt(text, default, onAccept)
	if not (StaticPopup_Show and StaticPopupDialogs) then return onAccept(default) end
	StaticPopupDialogs.SHCONSUMS_PROMPT = StaticPopupDialogs.SHCONSUMS_PROMPT or {
		button1 = ACCEPT or "Accept", button2 = CANCEL or "Cancel", hasEditBox = true, maxLetters = 40,
		timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
		OnShow = function(self, data)
			local box = self.editBox or self.EditBox
			if box then box:SetText(data.default or ""); box:HighlightText(); box:SetFocus() end
		end,
		OnAccept = function(self, data)
			local box = self.editBox or self.EditBox
			local value = box and box:GetText()
			if value and value:match("%S") then data.onAccept(value) end
		end,
		EditBoxOnEnterPressed = function(self, data)
			local popup = self:GetParent()
			local value = self:GetText()
			if value and value:match("%S") then data.onAccept(value) end
			popup:Hide()
		end,
		EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
	}
	StaticPopupDialogs.SHCONSUMS_PROMPT.text = text
	StaticPopup_Show("SHCONSUMS_PROMPT", nil, nil, { default = default, onAccept = onAccept })
end

-- Names suggested under a box as it is typed in (the Send summary, the Settings'
-- bank alt and favorites): a click, or the arrows then Enter or Tab. The box's
-- scripts become its own. o.list(text): { { name, class, from } } (Stock.Suggest);
-- o.pick(name): one chosen; o.parent: the list's parent (outside a scroll frame,
-- which would cut it); o.right: the frame its right edge follows (else the box's);
-- o.changed(box): typed by the player, false: no list; o.enter(box): Enter or Tab
-- without a list (default: the focus left); o.escape(box): Escape without a list;
-- o.gained(box), o.left(box): the focus taken, lost (not for the list); o.focusList:
-- the list as soon as the box is focused (with what it holds). o.list may return
-- a second value, true: none lit (Enter keeps what is typed). o.scroll: the scroll
-- frame the box is in: its wheel closes the list and leaves the box (as a click
-- elsewhere), the list would follow the box out of it.
-- Returns the list's frame (Hide, Refresh).
local SUGGEST, SUGGEST_H = 8, 18
function W.SuggestBox(box, o)
	local FROM = { char = L["character"], favorite = L["favorite"], guild = L["guild"] }
	local parent = o.parent or box:GetParent()
	local s = CreateFrame("Frame", nil, parent, "BackdropTemplate")
	if s.SetBackdrop then
		s:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" })
		s:SetBackdropColor(0.05, 0.05, 0.05, 0.98)
	end
	W.PixelBorder(s, 0.4, 0.4, 0.4, 1)
	s:SetPoint("TOPLEFT", box, "BOTTOMLEFT", -6, 0)
	if o.right then s:SetPoint("RIGHT", o.right, "RIGHT", -10, 0) else s:SetPoint("RIGHT", box, "RIGHT", 0, 0) end
	s:EnableMouse(true) -- not through it, to what it covers
	s.rows = {}
	local function Highlight(at)
		s.at = at
		for i, row in ipairs(s.rows) do row.on:SetShown(i == at) end
	end
	local function Pick(name)
		s:Hide()
		box:SetText(name)
		box:ClearFocus()
		o.pick(name)
	end
	for i = 1, SUGGEST do
		local row = CreateFrame("Button", nil, s)
		s.rows[i] = row
		row:SetHeight(SUGGEST_H)
		row:SetPoint("TOPLEFT", s, "TOPLEFT", 2, -2 - (i - 1) * SUGGEST_H)
		row:SetPoint("RIGHT", s, "RIGHT", -2, 0)
		row.on = row:CreateTexture(nil, "BACKGROUND")
		row.on:SetAllPoints(row)
		row.on:SetColorTexture(1, 0.82, 0, 0.2)
		row.from = W.Text(row, "GameFontDisableSmall")
		row.from:SetPoint("RIGHT", row, "RIGHT", -4, 0)
		row.name = W.Text(row, "GameFontHighlightSmall")
		row.name:SetPoint("LEFT", row, "LEFT", 4, 0)
		row.name:SetPoint("RIGHT", row.from, "LEFT", -6, 0)
		row.name:SetJustifyH("LEFT")
		if row.name.SetWordWrap then row.name:SetWordWrap(false) end
		row:SetScript("OnEnter", function() Highlight(i) end)
		-- as it is pressed: a click ends after the box lost the focus
		row:SetScript("OnMouseDown", function(self, button)
			if button == "LeftButton" then Pick(self.pick) end
		end)
	end
	s:Hide()
	function s.Refresh()
		local typed = box:GetText()
		local list, unlit = o.list(typed)
		-- written in full already: nothing to complete
		if #list == 0 or (#list == 1 and list[1].name == typed and not unlit) then return s:Hide() end
		-- over the window's own border and tabs, which it may pass (under the tooltips)
		s:SetFrameStrata("FULLSCREEN_DIALOG")
		s:SetFrameLevel((tonumber(parent:GetFrameLevel()) or 1) + 30)
		for i, row in ipairs(s.rows) do
			local c = list[i]
			row:SetShown(c ~= nil)
			if c then
				local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[c.class or ""]
				row.pick = c.name
				row.name:SetText(color and color.colorStr and ("|c" .. color.colorStr .. c.name .. "|r") or c.name)
				row.from:SetText(FROM[c.from])
			end
		end
		s.count = math.min(#list, SUGGEST)
		s:SetHeight(s.count * SUGGEST_H + 4)
		s:Show()
		Highlight(unlit and 0 or 1)
	end
	box:SetScript("OnTextChanged", function(self, user)
		if not user then return end
		if o.changed and o.changed(self) == false then return s:Hide() end
		s.Refresh()
	end)
	-- Enter, Tab: the one lit; without any, the box is left (or o.enter)
	local function Validate(self)
		if s:IsShown() and s.at > 0 then return Pick(s.rows[s.at].pick) end
		s:Hide()
		if o.enter then o.enter(self) else self:ClearFocus() end
	end
	box:SetScript("OnEnterPressed", Validate)
	box:SetScript("OnTabPressed", Validate)
	if box.SetAltArrowKeyMode then box:SetAltArrowKeyMode(false) end -- the arrows without Alt
	box:SetScript("OnArrowPressed", function(_, key)
		local step = key == "DOWN" and 1 or key == "UP" and -1
		if not (step and s:IsShown()) then return end
		if s.at == 0 then return Highlight(step == 1 and 1 or s.count) end
		Highlight((s.at - 1 + step) % s.count + 1)
	end)
	box:SetScript("OnEscapePressed", function(self)
		if s:IsShown() then return s:Hide() end
		if o.escape then o.escape(self) end
		self:ClearFocus()
	end)
	box:SetScript("OnEditFocusGained", function(self)
		if o.gained then o.gained(self) end
		if o.focusList then s.Refresh() end
	end)
	-- the mouse pressed on a name takes the focus first: the list stays for it
	box:SetScript("OnEditFocusLost", function(self)
		if s:IsShown() and s:IsMouseOver() == true then return end
		s:Hide()
		if o.left then o.left(self) end
	end)
	if o.scroll then
		o.scroll:HookScript("OnMouseWheel", function()
			if not (s:IsShown() or box:HasFocus()) then return end
			s:Hide()
			box:ClearFocus()
		end)
	end
	return s
end

-- The light mode's switch (the tracker's header, the editor's Order drawer):
-- a grey feather, or the "Light" label once on, as the editor's pill, a thin
-- border and no background. preset() gives the preset it switches. Draw() as
-- the mode is, as wide in both: nothing moves when it is clicked.
function W.LightSwitch(parent, height, preset)
	local P = ns.Presets
	local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
	b:SetSize(height, height)
	W.PixelBorder(b, P.LIGHT_RGB[1], P.LIGHT_RGB[2], P.LIGHT_RGB[3], 0)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetSize(height - 4, height - 4)
	b.icon:SetPoint("CENTER")
	b.icon:SetTexture(P.LIGHT_ICON)
	b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	if b.icon.SetDesaturated then b.icon:SetDesaturated(true) end
	b.icon:SetAlpha(0.6)
	b.text = W.Text(b, "GameFontHighlightSmall", L["Light"])
	b.text:SetPoint("CENTER")
	b.text:SetTextColor(P.LIGHT_RGB[1], P.LIGHT_RGB[2], P.LIGHT_RGB[3])
	b:Hide()
	function b:Draw()
		local on = P.LightMode(preset())
		self.icon:SetShown(not on)
		self.text:SetShown(on)
		self:SetBackdropBorderColor(P.LIGHT_RGB[1], P.LIGHT_RGB[2], P.LIGHT_RGB[3], on and 1 or 0)
		self:SetWidth(W.TextWidth(self.text) + 12)
	end
	b:SetScript("OnClick", function(self)
		if self.dragged then self.dragged = nil; return end -- the tracker's moves it
		GameTooltip:Hide()
		P.ToggleLight(preset())
	end)
	b:SetScript("OnEnter", function(self)
		local p = preset()
		local on = P.LightMode(p)
		W.TipOpen(self)
		GameTooltip:SetText(on and L["Light mode"] or L["Normal mode"])
		GameTooltip:AddLine(on and L["The rebuff button uses only the consumables marked Light."] or L["The rebuff button uses every consumable of the preset."], 1, 1, 1, true)
		if ns.InCombat() then GameTooltip:AddLine(L["Not during a fight"], 1, 0.6, 0.2, true)
		else GameTooltip:AddLine(on and L["Click: back to normal mode"] or L["Click: light mode, only those marked Light"], 0.4, 0.87, 0.4, true) end
		local key = GetBindingKey and GetBindingKey("SHCONSUMS_LIGHT")
		GameTooltip:AddLine(key and L["Key: %s"]:format((GetBindingText and GetBindingText(key, "KEY_")) or key)
			or L["No key: set one in Settings"], 0.7, 0.7, 0.7, true)
		if key and p ~= P.KeyTarget() then GameTooltip:AddLine(L["The key switches the active preset, not this one."], 0.7, 0.7, 0.7, true) end
		W.TipShow()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return b
end

-- A small two-state button: flat and grey when off, filled orange when on
-- (labels for each state).
-- A row of the game's buttons of which one is selected (Auto / Off /
-- Forced): the selected one stays pressed and lit, its label in its own
-- color. options: { key, label, color = { r, g, b }, tooltip = { title,
-- text } }; onSelect(key).
function W.Segmented(parent, options, width, height, onSelect)
	local seg = CreateFrame("Frame", nil, parent)
	seg:SetSize(width, height)
	seg.buttons = {}
	local w = math.floor((width + 2 * (#options - 1)) / #options)
	for i, o in ipairs(options) do
		local b = W.Button(seg, o.label, w, height)
		b:SetPoint("LEFT", seg, "LEFT", (i - 1) * (w - 2), 0)
		b.key, b.color = o.key, o.color
		b:SetScript("OnClick", function() onSelect(o.key) end)
		if o.tooltip then
			b:SetScript("OnEnter", function(self)
				W.TipOpen(self)
				GameTooltip:SetText(o.tooltip[1])
				GameTooltip:AddLine(o.tooltip[2], 1, 1, 1, true)
				W.TipShow()
			end)
			b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		end
		seg.buttons[i] = b
		seg[o.key] = b
	end
	function seg:SetValue(key)
		self.value = key
		for _, b in ipairs(self.buttons) do
			local on = b.key == key
			local label = b.GetFontString and b:GetFontString()
			if on then
				if b.SetButtonState then b:SetButtonState("PUSHED", true) end
				if b.LockHighlight then b:LockHighlight() end
				local c = b.color or { 1, 0.82, 0 }
				if label and label.SetTextColor then label:SetTextColor(c[1], c[2], c[3]) end
			else
				if b.SetButtonState then b:SetButtonState("NORMAL", false) end
				if b.UnlockHighlight then b:UnlockHighlight() end
				if label and label.SetTextColor then label:SetTextColor(0.75, 0.75, 0.75) end
			end
		end
	end
	return seg
end

-- A color swatch: get() returns { r, g, b, a }, set(color) stores it. A
-- click opens the game's color picker (with opacity).
function W.Swatch(parent, get, set)
	local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
	b:SetSize(36, 18)
	if b.SetBackdrop then
		b:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" })
		b:SetBackdropColor(0, 0, 0, 1)
	end
	W.PixelBorder(b, 0.6, 0.6, 0.6, 1)
	b.color = b:CreateTexture(nil, "ARTWORK")
	b.color:SetPoint("TOPLEFT", 2, -2)
	b.color:SetPoint("BOTTOMRIGHT", -2, 2)
	function b:Refresh()
		local c = get()
		self.color:SetColorTexture(c[1], c[2], c[3], c[4] or 1)
	end
	b:SetScript("OnClick", function(self)
		local c = get()
		local old = { c[1], c[2], c[3], c[4] }
		local function apply()
			local r, g, bl = ColorPickerFrame:GetColorRGB()
			local a = old[4]
			if ColorPickerFrame.GetColorAlpha then a = ColorPickerFrame:GetColorAlpha()
			elseif OpacitySliderFrame then a = 1 - OpacitySliderFrame:GetValue() end
			set({ r, g, bl, a })
			self:Refresh()
		end
		if not (ColorPickerFrame and ColorPickerFrame.SetupColorPickerAndShow) then return end
		ColorPickerFrame:SetupColorPickerAndShow({
			r = old[1], g = old[2], b = old[3], opacity = old[4], hasOpacity = old[4] ~= nil,
			swatchFunc = apply, opacityFunc = apply,
			cancelFunc = function() set(old); self:Refresh() end,
		})
	end)
	local enable = b.SetEnabled
	function b:SetEnabled(on)
		enable(self, on)
		self:SetAlpha(on and 1 or 0.35)
		if self.rowLabel then
			if on then self.rowLabel:SetTextColor(1, 1, 1) else self.rowLabel:SetTextColor(0.5, 0.5, 0.5) end
		end
	end
	return b
end

-- Smooth mouse wheel scrolling for a scroll frame: each notch moves `step`
-- pixels (the template moves half the visible height), eased over a few
-- frames. The scroll bar's arrows use the same step. horizontal: the wheel
-- goes left (up) and right (down).
-- A dark track behind a scroll frame's bar (the classic look), so it reads
-- as a scroll bar.
function W.ScrollTrack(scroll)
	local bar = scroll.ScrollBar or (scroll.GetName and scroll:GetName() and _G[scroll:GetName() .. "ScrollBar"])
	if not bar or scroll.track then return end
	local t = bar:CreateTexture(nil, "BACKGROUND")
	t:SetPoint("TOPLEFT", bar, "TOPLEFT", -2, 18)
	t:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 2, -18)
	t:SetColorTexture(0, 0, 0, 0.45)
	scroll.track = t
end

function W.SmoothScroll(scroll, step, horizontal)
	step = step or 40
	local bar = scroll.ScrollBar or (scroll.GetName and scroll:GetName() and _G[scroll:GetName() .. "ScrollBar"])
	if bar then bar.scrollStep = step end
	local animating = false
	local axis = horizontal and "Horizontal" or "Vertical"
	local get, set, range = "Get" .. axis .. "Scroll", "Set" .. axis .. "Scroll", "Get" .. axis .. "ScrollRange"
	local function Range() return tonumber(scroll[range](scroll)) or 0 end
	local function Animate(self, elapsed)
		local current = tonumber(self[get](self)) or 0
		local target = math.max(0, math.min(Range(), self.scrollTarget or current))
		local diff = target - current
		if math.abs(diff) < 0.5 then
			self[set](self, target)
			animating = false
			self:SetScript("OnUpdate", self.baseOnUpdate)
			return
		end
		self[set](self, current + diff * math.min(1, (elapsed or 0.016) * 14))
		if self.baseOnUpdate then self.baseOnUpdate(self, elapsed) end
	end
	scroll:SetScript("OnMouseWheel", function(self, delta)
		local from = animating and self.scrollTarget or (tonumber(self[get](self)) or 0)
		self.scrollTarget = math.max(0, math.min(Range(), from - delta * step))
		if not animating then
			animating = true
			self.baseOnUpdate = self:GetScript("OnUpdate")
			self:SetScript("OnUpdate", Animate)
		end
	end)
	return scroll
end

-- A horizontal slider with its value written beside it and - / + steppers:
-- a finer control than a list of choices. get() reads the value, set(v)
-- applies it (on every step while dragging), fmt(v) writes it. Not
-- the mouse wheel: it scrolls the page, over a slider too.
function W.Slider(parent, width, min, max, step, get, set, fmt)
	local holder = CreateFrame("Frame", nil, parent)
	holder:SetSize(width, 20)
	fmt = fmt or tostring
	local minus = W.Button(holder, "-", 20, 18)
	minus:SetPoint("LEFT", holder, "LEFT", 0, 0)
	local value = W.Text(holder, "GameFontHighlightSmall")
	value:SetWidth(44)
	value:SetJustifyH("RIGHT")
	value:SetPoint("RIGHT", holder, "RIGHT", 0, 0)
	local plus = W.Button(holder, "+", 20, 18)
	plus:SetPoint("RIGHT", value, "LEFT", -4, 0)
	local slider = CreateFrame("Slider", nil, holder, "BackdropTemplate")
	slider:SetOrientation("HORIZONTAL")
	slider:SetHeight(16)
	slider:SetPoint("LEFT", minus, "RIGHT", 6, 0)
	slider:SetPoint("RIGHT", plus, "LEFT", -6, 0)
	if slider.SetBackdrop then
		slider:SetBackdrop({ bgFile = "Interface\\Buttons\\UI-SliderBar-Background",
			edgeFile = "Interface\\Buttons\\UI-SliderBar-Border", tile = true, tileSize = 8, edgeSize = 8,
			insets = { left = 3, right = 3, top = 6, bottom = 6 } })
	end
	slider:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
	slider:SetMinMaxValues(min, max)
	slider:SetValueStep(step)
	if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
	holder.slider, holder.value, holder.minus, holder.plus = slider, value, minus, plus
	local function Snap(v)
		v = math.floor((v - min) / step + 0.5) * step + min
		return math.max(min, math.min(max, v))
	end
	slider:SetScript("OnValueChanged", function(self, v)
		v = Snap(v)
		value:SetText(fmt(v))
		if holder.updating then return end
		if math.abs(v - (get() or v)) > step / 1000 then set(v) end
	end)
	local function Step(dir) slider:SetValue(Snap((get() or min) + dir * step)) end
	minus:SetScript("OnClick", function() Step(-1) end)
	plus:SetScript("OnClick", function() Step(1) end)
	-- reads the value back (after a reset, another change)
	function holder:Refresh()
		local v = Snap(get() or min)
		self.updating = true
		slider:SetValue(v)
		self.updating = nil
		value:SetText(fmt(v))
	end
	function holder:SetEnabled(on)
		slider:SetEnabled(on); minus:SetEnabled(on); plus:SetEnabled(on)
		value:SetTextColor(on and 1 or 0.5, on and 1 or 0.5, on and 1 or 0.5)
		if self.rowLabel then self.rowLabel:SetTextColor(on and 1 or 0.5, on and 1 or 0.5, on and 1 or 0.5) end
	end
	return holder
end

-- The thin bar beside lines drawn a few at a time (the tracker preparing, the bank
-- and mail window). bar:Set({ offset, room, lines }, height); a click or a drag on
-- it: moved(offset), only when that changes.
function W.LineBar(parent, moved)
	local bar = CreateFrame("Button", nil, parent)
	bar:SetWidth(6)
	bar.track = bar:CreateTexture(nil, "BACKGROUND")
	bar.track:SetPoint("TOP"); bar.track:SetPoint("BOTTOM")
	bar.track:SetWidth(3)
	bar.track:SetColorTexture(1, 1, 1, 0.12)
	bar.thumb = bar:CreateTexture(nil, "ARTWORK")
	bar.thumb:SetWidth(3)
	bar.thumb:SetColorTexture(1, 0.82, 0, 0.8)
	bar:SetHitRectInsets(-4, -4, 0, 0)
	local function Follow(self)
		local i = self.info
		if not (i and GetCursorPosition) then return end
		local _, cy = GetCursorPosition()
		local scale = tonumber(self:GetEffectiveScale()) or 1
		local top, h = tonumber(self:GetTop()), tonumber(self:GetHeight())
		if not (top and h and h > 0) then return end
		local at = (top - cy / scale) / h -- 0 at the top, 1 at the bottom
		local offset = math.max(0, math.min(i.lines - i.room, math.floor(at * i.lines - i.room / 2 + 0.5)))
		if offset ~= i.offset then moved(offset) end
	end
	local function Drop(self) self:SetScript("OnUpdate", nil) end
	bar:SetScript("OnMouseDown", function(self)
		Follow(self)
		self:SetScript("OnUpdate", Follow)
	end)
	bar:SetScript("OnMouseUp", Drop)
	bar:SetScript("OnHide", Drop)
	function bar:Set(info, h)
		self.info = info
		self:SetHeight(h)
		self.thumb:ClearAllPoints()
		self.thumb:SetPoint("TOP", self, "TOP", 0, -h * info.offset / info.lines)
		self.thumb:SetHeight(math.max(8, h * info.room / info.lines))
		self:Show()
	end
	return bar
end

-------------------------------------------------------------------------------
-- A frame of the addon in another window (the mailbox, the bank), as its child:
-- the game brings both to the front at a click on either, and other windows over
-- both. (Which one is in front does not show in GetFrameLevel: it cannot be
-- followed.) frame.overWindow marks them.
-------------------------------------------------------------------------------
local OVER_WINDOW, TOP_LEVEL = 10, 9900 -- the game's highest is 10000
-- The highest level in a window: its border, portrait, title and close button
-- are some 500 over the window itself on the modern client. Read again when the
-- window's level changes, and every few seconds (a tab, a panel shown): hundreds
-- of frames in some.
local tops = setmetatable({}, { __mode = "k" })
local function TopLevel(window)
	local level, now, top = tonumber(window:GetFrameLevel()) or 1, GetTime(), tops[window]
	if top and top.level == level and now - top.at < 3 then return top.highest end
	local highest, strata = level, window:GetFrameStrata()
	local function Visit(...)
		for i = 1, select("#", ...) do
			local child = select(i, ...)
			if not rawget(child, "overWindow") and not (child.IsForbidden and child:IsForbidden() == true) and child:IsShown() then
				if child:GetFrameStrata() == strata then highest = math.max(highest, tonumber(child:GetFrameLevel()) or 1) end
				Visit(child:GetChildren())
			end
		end
	end
	Visit(window:GetChildren())
	tops[window] = { level = level, at = now, highest = highest }
	return highest
end

-- The highest of what the window holds; window nil: its own level again.
function W.SyncOver(f, window)
	if window then
		f.ownLevel = f.ownLevel or tonumber(f:GetFrameLevel()) or 1
		local want = math.min(TopLevel(window) + OVER_WINDOW, TOP_LEVEL)
		if f:GetFrameLevel() ~= want then f:SetFrameLevel(want) end
	elseif f.ownLevel then
		f:SetFrameLevel(f.ownLevel)
		f.ownLevel = nil
	end
end

-- The scale that keeps a frame at its own size in a window (nil: UIParent).
function W.ScaleIn(window, own)
	if not window then return own end
	return own * (tonumber(UIParent:GetEffectiveScale()) or 1) / (tonumber(window:GetEffectiveScale()) or 1)
end

-------------------------------------------------------------------------------
-- The shell of a window that sits beside one of the game's (Craft or buy, the
-- bank and the mail): its backdrop, its title as the tracker's (an icon, a name,
-- a line under it), a close button, a cog. Drawn by its owner, with
-- TrackerUI.PaintLike for its colors.
-------------------------------------------------------------------------------
-- menu: the cog's. dragged(f): once dropped. pad: its inner margin.
-- around(): the frames its menu must not cover either (what it is docked to),
-- returned as a list; the menu opens beside the window (W.OpenMenu's beside).
function W.SideWindow(name, width, pad, menu, dragged, around)
	local f = W.TipWindow(CreateFrame("Frame", name, UIParent, "BackdropTemplate"))
	ns.Skin.Track("frame", f)
	if f.SetBackdrop then
		f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
	end
	f:SetSize(width, 100)
	f:SetFrameStrata("MEDIUM")
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function(self)
		self.dragging = true
		self:StartMoving()
	end)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		self.dragging = nil
		dragged(self)
	end)
	local function Text(template)
		local t = W.Text(f, template)
		t:SetJustifyH("LEFT")
		if t.SetWordWrap then t:SetWordWrap(false) end
		return t
	end
	f.titleIcon = f:CreateTexture(nil, "ARTWORK")
	f.titleIcon:SetSize(14, 14)
	f.titleIcon:SetPoint("TOPLEFT", pad, -pad + 1)
	f.titleIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	f.name = Text("GameFontNormal")
	f.name:SetPoint("TOPLEFT", pad + 18, -pad)
	f.name:SetPoint("RIGHT", f, "RIGHT", -46, 0)
	f.sub = Text("GameFontDisableSmall")
	f.sub:SetPoint("TOPLEFT", f.name, "BOTTOMLEFT", 0, -2)
	f.sub:SetPoint("RIGHT", f, "RIGHT", -pad, 0)
	f.titleDesc = f.sub
	-- closed by itself (the game's way is refused in combat)
	f.close = ns.Skin.Track("close", CreateFrame("Button", nil, f, "UIPanelCloseButton"))
	f.close:SetSize(20, 20)
	f.close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -2, -2)
	f.close:SetScript("OnClick", function() f:Hide() end)
	f.CloseButton = f.close
	f.gear = CreateFrame("Button", nil, f)
	f.gear:SetSize(14, 14)
	f.gear:SetPoint("RIGHT", f.close, "LEFT", -2, 0)
	f.gear:SetNormalTexture("Interface\\Buttons\\UI-OptionsButton")
	-- beside the window, never over it nor over what it is docked to
	local function Beside() return f, unpack(around and around() or {}) end
	menu = W.StaysOpen(menu, nil, true, Beside)
	-- no tooltip: a cog needs no name, its menu starts with Settings
	f.gear:SetScript("OnClick", function(self) W.OpenMenu(self, menu, nil, true, Beside) end)
	return f
end
