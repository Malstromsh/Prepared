-- Thin borders: a whole number of pixels whatever the scale, the same on the
-- four sides, measured again when the scale changes.
function RUN()
	login()
	local ns = ShConsums
	local W = ns.Widgets
	local scale = 1
	local function Pixels(b) -- of the four sides
		local e, out = b.pixelEdge, {}
		local pixel = 768 / WOW.screenHeight / scale
		for i, size in ipairs({ e.top:GetHeight(), e.bottom:GetHeight(), e.left:GetWidth(), e.right:GetWidth() }) do out[i] = size / pixel end
		return out
	end
	WOW.screenHeight = 1080
	local b = CreateFrame("Button", nil, UIParent)
	b.GetEffectiveScale = function() return scale end
	W.PixelBorder(b, 1, 0, 0, 1)
	for _, height in ipairs({ 768, 1080, 1440, 2160 }) do
		WOW.screenHeight = height
		for s = 50, 150, 5 do
			scale = s / 100
			W.FitBorders()
			local px = Pixels(b)
			for i = 1, 4 do
				check(math.abs(px[i] - math.floor(px[i] + 0.5)) < 1e-6 and px[i] > 0.99 and math.abs(px[i] - px[1]) < 1e-6,
					("whole and equal at %d, %d%%: %s"):format(height, s, px[i]))
			end
		end
	end
	-- at each way the scale changes
	WOW.screenHeight, scale = 1080, 1
	b:Hide(); b:Show()
	local one = b.pixelEdge.size
	scale = 0.6; b:Hide(); b:Show()
	check(b.pixelEdge.size ~= one, "shown again: measured again")
	local small = b.pixelEdge.size
	scale = 1; WOW.Fire("UI_SCALE_CHANGED"); WOW.Advance(1)
	eq(b.pixelEdge.size, one, "the game's scale")
	scale = 0.6; ns.TrackerUI.ApplyLook()
	eq(b.pixelEdge.size, small, "the tracker's")
	scale = 1
	ns.ConfigUI.Show()
	local s = ShConsumsConfig.sizeSlider
	s.plus:Click(); WOW.Advance(1)
	eq(b.pixelEdge.size, one, "the window's size")
	-- no edge drawn twice in a corner
	local e = b.pixelEdge
	check(e.left.points.TOPLEFT[5] == -e.size and e.left.points.BOTTOMLEFT[5] == e.size, "the sides between the top and the bottom")
	-- their color follows
	local r
	e.top.SetColorTexture = function(_, c) r = c end
	b:SetBackdropBorderColor(0.5, 0, 0, 1)
	eq(r, 0.5, "the color changes")
	-- used where the borders are thin
	check(ns.TrackerUI.frame.lightBtn.pixelEdge and ShConsumsConfig.presetIcon.pixelEdge and ShConsumsConfig.activation.pixelEdge, "the switch, the icon, the dropdowns")
	check(not chatContains("error in"), "no error caught by SafeCall")
end
