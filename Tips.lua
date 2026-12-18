-- Prepared - tips: a yellow box with an arrow pointing at a part of the
-- window (lit, pulsing), as the game shows its own new things; Next goes to
-- the next tip, Got it closes them. Only in the editor, a step after another.
-- A tip may darken the rest of the screen (tip.veil): never in combat.
local _, ns = ...
local L = ns.L
local W = ns.Widgets

local Tips = {}
ns.Tips = Tips

local GOLD = { 1, 0.82, 0 }
local WIDTH = 240
local HUGE = 4000 -- past any screen's edges

-- The lit frame around the part pointed at: a gold border, pulsing while
-- shown (an OnUpdate only then).
local function Glow(parent)
	local g = CreateFrame("Frame", nil, parent, "BackdropTemplate")
	ns.Widgets.PixelBorder(g, GOLD[1], GOLD[2], GOLD[3], 1, 2)
	g.elapsed = 0
	g:SetScript("OnUpdate", function(self, dt)
		self.elapsed = self.elapsed + (dt or 0)
		self:SetAlpha(0.55 + 0.45 * math.abs(math.sin(self.elapsed * 3)))
	end)
	g:Hide()
	return g
end

local function Box(parent)
	local b = CreateFrame("Frame", nil, parent, "BackdropTemplate")
	b:SetWidth(WIDTH)
	b:SetFrameStrata("DIALOG")
	b:EnableMouse(true)
	if b.SetBackdrop then
		b:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
		b:SetBackdropColor(0.07, 0.06, 0.02, 0.97)
		b:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 1)
	end
	b.text = W.Text(b, "GameFontHighlight")
	b.text:SetPoint("TOPLEFT", 12, -12)
	b.text:SetWidth(WIDTH - 24)
	b.text:SetJustifyH("LEFT")
	if b.text.SetWordWrap then b.text:SetWordWrap(true) end
	b.step = W.Text(b, "GameFontDisableSmall")
	b.step:SetPoint("BOTTOMLEFT", 12, 12)
	b.next = W.Button(b, "", 80, 20)
	b.next:SetPoint("BOTTOMRIGHT", -10, 8)
	-- the arrow, between the box and what it points at
	b.arrow = b:CreateTexture(nil, "OVERLAY")
	b.arrow:SetSize(24, 24)
	b.arrow:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
	b.glow = Glow(parent)
	b:Hide()
	return b
end

-- The dark veil over the whole screen but the part pointed at: four bands
-- around it. It takes the clicks and the wheel; Escape is Got it, the other
-- keys go on to the game.
local function Veil(parent)
	local v = CreateFrame("Frame", nil, parent)
	v:SetFrameStrata("FULLSCREEN_DIALOG")
	v:SetAllPoints(UIParent)
	v:EnableMouse(true)
	if v.EnableMouseWheel then v:EnableMouseWheel(true) end
	v:SetScript("OnMouseWheel", function() end) -- without a script, the wheel goes on to what is under
	v.hole = CreateFrame("Frame", nil, v)
	local function Band(w, h)
		local t = v:CreateTexture(nil, "BACKGROUND")
		t:SetColorTexture(0, 0, 0, 0.7)
		t:SetSize(w, h)
		return t
	end
	Band(HUGE, 2 * HUGE):SetPoint("RIGHT", v.hole, "LEFT")
	Band(HUGE, 2 * HUGE):SetPoint("LEFT", v.hole, "RIGHT")
	local top, bottom = Band(1, HUGE), Band(1, HUGE)
	top:SetPoint("BOTTOMLEFT", v.hole, "TOPLEFT")
	top:SetPoint("BOTTOMRIGHT", v.hole, "TOPRIGHT")
	bottom:SetPoint("TOPLEFT", v.hole, "BOTTOMLEFT")
	bottom:SetPoint("TOPRIGHT", v.hole, "BOTTOMRIGHT")
	v:SetScript("OnKeyDown", function(self, key)
		if self.SetPropagateKeyboardInput then self:SetPropagateKeyboardInput(key ~= "ESCAPE") end
		if key == "ESCAPE" then self.close() end
	end)
	v:EnableKeyboard(true)
	v:Hide()
	return v
end

-- The list the line pointed at is in, held still (its wheel, its bar) while
-- the tip shows; nil: let go.
local held
local function Hold(scroll)
	if held == scroll then return end
	for _, s in ipairs({ held or false, scroll or false }) do
		if s then
			local bar = s.ScrollBar
			s:EnableMouseWheel(s ~= scroll)
			if bar and bar.EnableMouse then bar:EnableMouse(s ~= scroll) end
		end
	end
	held = scroll
end

-- Shows the tips one after another: list of { target, text, side, veil,
-- width, arrowTo, scroll } (side "below" or "above" the target; arrowTo: the part of
-- it, at mid-height, the arrow is level with, else near its right end;
-- scroll: the scroll frame the target is in, held still);
-- onDone once the last is closed.
function Tips.Show(parent, list, onDone)
	local b = Tips.box
	if not b or b:GetParent() ~= parent then
		b = Box(parent)
		b.veil = Veil(parent)
		Tips.box = b
		-- the window closed: the tips go (not shown again when it opens)
		if parent.HookScript then parent:HookScript("OnHide", Tips.Hide) end
	end
	local i = 0
	local function Step()
		i = i + 1
		local tip = list[i]
		if not tip then
			Tips.Hide()
			if onDone then onDone() end
			return
		end
		if not (tip.target and tip.target:IsShown()) then return Step() end
		local width = tip.width or WIDTH
		b:SetWidth(width)
		b.text:SetWidth(width - 24)
		b.text:SetText(tip.text)
		-- as tall as its text, measured again once drawn
		local function Fit() b:SetHeight((tonumber(b.text:GetStringHeight()) or 40) + 48) end
		Fit()
		C_Timer.After(0, Fit)
		b.step:SetText(#list > 1 and ("%d/%d"):format(i, #list) or "")
		b.next:SetText(i < #list and L["Next"] or L["Got it"])
		b:ClearAllPoints()
		b.arrow:ClearAllPoints()
		-- from the part's middle to past the target's edge
		local part = tip.arrowTo
		local edge = part and (tonumber(tip.target:GetHeight()) or 0) / 2 + 2
		if tip.side == "above" then
			b:SetPoint("BOTTOMRIGHT", tip.target, "TOPRIGHT", 0, 22)
			b.arrow:SetTexture("Interface\\Buttons\\Arrow-Down-Up")
			if part then b.arrow:SetPoint("BOTTOM", part, "CENTER", 0, edge)
			else b.arrow:SetPoint("TOP", b, "BOTTOMRIGHT", -40, 4) end
		else
			b:SetPoint("TOPRIGHT", tip.target, "BOTTOMRIGHT", 0, -22)
			b.arrow:SetTexture("Interface\\Buttons\\Arrow-Up-Up")
			if part then b.arrow:SetPoint("TOP", part, "CENTER", 0, -edge)
			else b.arrow:SetPoint("BOTTOM", b, "TOPRIGHT", -40, -4) end
		end
		b.glow:ClearAllPoints()
		b.glow:SetPoint("TOPLEFT", tip.target, "TOPLEFT", -4, 4)
		b.glow:SetPoint("BOTTOMRIGHT", tip.target, "BOTTOMRIGHT", 4, -4)
		b.glow:SetFrameLevel((tip.target:GetFrameLevel() or 1) + 5)
		b.glow:Show()
		b:SetFrameStrata(tip.veil and "FULLSCREEN_DIALOG" or "DIALOG")
		if tip.veil then
			b.veil.hole:ClearAllPoints()
			b.veil.hole:SetPoint("TOPLEFT", tip.target, "TOPLEFT", -4, 4)
			b.veil.hole:SetPoint("BOTTOMRIGHT", tip.target, "BOTTOMRIGHT", 4, -4)
			b:SetFrameLevel((tonumber(b.veil:GetFrameLevel()) or 1) + 10)
		end
		b.veil:SetShown(tip.veil == true)
		Hold(tip.scroll)
		b:Show()
		Tips.current = tip
	end
	b.next:SetScript("OnClick", Step)
	b.veil.close = Step
	Step()
end

function Tips.Hide()
	local b = Tips.box
	if b then b:Hide(); b.glow:Hide(); b.veil:Hide() end
	Hold(nil)
end

-- The window's layer changed, its children's with it: the tip's and its
-- veil's put back (layer: the one of the window's panels, for a tip without
-- a veil).
function Tips.SyncStrata(parent, layer)
	local b = Tips.box
	if not b or b:GetParent() ~= parent then return end
	b.veil:SetFrameStrata("FULLSCREEN_DIALOG")
	b:SetFrameStrata(b.veil:IsShown() and "FULLSCREEN_DIALOG" or layer)
end

function Tips.Shown() return Tips.box ~= nil and Tips.box:IsShown() end

-- a fight starts: the screen back at once (the tip is then still to read)
ns.On("PLAYER_REGEN_DISABLED", function()
	if Tips.box and Tips.box.veil:IsShown() then Tips.Hide() end
end)
