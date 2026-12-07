-- Prepared - tips: a yellow box with an arrow pointing at a part of the
-- window (lit, pulsing), as the game shows its own new things; Next goes to
-- the next tip, Got it closes them. Only in the editor, a step after another.
local _, ns = ...
local L = ns.L
local W = ns.Widgets

local Tips = {}
ns.Tips = Tips

local GOLD = { 1, 0.82, 0 }
local WIDTH = 240

-- The lit frame around the part pointed at: a gold border, pulsing while
-- shown (an OnUpdate only then).
local function Glow(parent)
	local g = CreateFrame("Frame", nil, parent, "BackdropTemplate")
	if g.SetBackdrop then
		g:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2 })
		g:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 1)
	end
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

-- Shows the tips one after another: list of { target, text, side }
-- (side "below" or "above" the target); onDone once the last is closed.
function Tips.Show(parent, list, onDone)
	local b = Tips.box
	if not b or b:GetParent() ~= parent then
		b = Box(parent)
		Tips.box = b
		-- the window closed: the tips go (not shown again when it opens)
		if parent.HookScript then parent:HookScript("OnHide", Tips.Hide) end
	end
	local i = 0
	local function Step()
		i = i + 1
		local tip = list[i]
		if not tip then
			b:Hide(); b.glow:Hide()
			if onDone then onDone() end
			return
		end
		if not (tip.target and tip.target:IsShown()) then return Step() end
		b.text:SetText(tip.text)
		b:SetHeight((tonumber(b.text:GetStringHeight()) or 40) + 48)
		b.step:SetText(#list > 1 and ("%d/%d"):format(i, #list) or "")
		b.next:SetText(i < #list and L["Next"] or L["Got it"])
		b:ClearAllPoints()
		b.arrow:ClearAllPoints()
		if tip.side == "above" then
			b:SetPoint("BOTTOMRIGHT", tip.target, "TOPRIGHT", 0, 22)
			b.arrow:SetTexture("Interface\\Buttons\\Arrow-Down-Up")
			b.arrow:SetPoint("TOP", b, "BOTTOMRIGHT", -40, 4)
		else
			b:SetPoint("TOPRIGHT", tip.target, "BOTTOMRIGHT", 0, -22)
			b.arrow:SetTexture("Interface\\Buttons\\Arrow-Up-Up")
			b.arrow:SetPoint("BOTTOM", b, "TOPRIGHT", -40, -4)
		end
		b.glow:ClearAllPoints()
		b.glow:SetPoint("TOPLEFT", tip.target, "TOPLEFT", -4, 4)
		b.glow:SetPoint("BOTTOMRIGHT", tip.target, "BOTTOMRIGHT", 4, -4)
		b.glow:SetFrameLevel((tip.target:GetFrameLevel() or 1) + 5)
		b.glow:Show()
		b:Show()
		Tips.current = tip
	end
	b.next:SetScript("OnClick", Step)
	Step()
end

function Tips.Hide()
	if Tips.box then Tips.box:Hide(); Tips.box.glow:Hide() end
end
