-- The tooltips' place (outside the window of their element, W.TipOpen and
-- W.TipShow) and their lists (W.TipList, W.SumItems).
function RUN()
	login()
	local W = ShConsums.Widgets
	local function At(f, left, right, top, bottom, scale)
		f.GetLeft, f.GetRight = function() return left end, function() return right end
		f.GetTop, f.GetBottom = function() return top end, function() return bottom end
		f.GetEffectiveScale = function() return scale or 1 end
		return f
	end
	At(UIParent, 0, 1600, 900, 0)
	At(GameTooltip, 0, 0, 0, 0)
	local window = W.TipWindow(CreateFrame("Frame", nil, UIParent))
	local inner = CreateFrame("Frame", nil, window)
	local b = CreateFrame("Button", nil, inner)
	local function Tip(width, height)
		W.TipOpen(b)
		GameTooltip:SetSize(width or 200, height or 100)
		W.TipShow()
		local point, n = nil, 0
		for _, p in pairs(GameTooltip.points) do point, n = p, n + 1 end
		eq(n, 1, "one anchor")
		return point[1] .. " " .. point[4] .. " " .. point[5]
	end

	At(window, 500, 800, 700, 300); At(b, 520, 560, 600, 580)
	eq(Tip(), "TOPLEFT 804 600", "on the right, level with the element")
	At(window, 1300, 1580, 700, 300); At(b, 1320, 1360, 600, 580)
	eq(Tip(), "TOPRIGHT 1296 600", "at the screen's edge: on the left")
	-- near the bottom of its window: upwards, not under it
	At(window, 500, 800, 700, 300); At(b, 520, 560, 320, 305)
	eq(Tip(200, 100), "BOTTOMLEFT 804 300", "its bottom on the window's")
	eq(Tip(200, 20), "TOPLEFT 804 320", "a short one: level with the element")
	eq(Tip(200, 700), "BOTTOMLEFT 804 200", "a tall one: its top kept on the screen")
	At(window, 500, 800, 200, -50); At(b, 520, 560, 20, 5)
	eq(Tip(), "BOTTOMLEFT 804 0", "a window past the screen's bottom: on the screen")
	-- other scales: the window's, the tooltip's
	At(window, 500, 800, 1400, 600, 0.5); At(b, 520, 560, 1200, 1180, 0.5); At(GameTooltip, 0, 0, 0, 0, 2)
	eq(Tip(), "TOPLEFT 204 300", "in the tooltip's own units")
	At(GameTooltip, 0, 0, 0, 0)

	-- another window of the addon: the other side, never past it
	At(window, 500, 800, 700, 300); At(b, 520, 560, 600, 580)
	local beside = At(W.TipWindow(CreateFrame("Frame", nil, window)), 804, 1000, 700, 300)
	eq(Tip(), "TOPRIGHT 496 600", "on the right: on the left")
	At(beside, 804, 1000, 400, 350)
	eq(Tip(), "TOPRIGHT 496 600", "beside another line only: the same side for all")
	At(beside, 804, 1000, 290, 100)
	eq(Tip(), "TOPLEFT 804 600", "lower than the window: not in its way")
	At(beside, 1000, 1500, 700, 300); At(window, 0, 800, 700, 300)
	eq(Tip(), "TOPLEFT 804 600", "no free side: against its window, over the other one")
	beside:Hide()

	-- a window shown while a tooltip is open (the rebuff button's note): placed again
	At(window, 500, 800, 700, 300)
	eq(Tip(), "TOPLEFT 804 600", "alone: on the right")
	local isShown, isOwned = GameTooltip.IsShown, GameTooltip.IsOwned
	GameTooltip.IsShown, GameTooltip.IsOwned = function() return true end, function(_, o) return o == b end
	At(beside, 804, 1000, 700, 300); beside:Show()
	W.TipPlace()
	local point = select(2, next(GameTooltip.points))
	eq(point[1] .. " " .. point[4], "TOPRIGHT 496", "a window appears there: the other side")
	GameTooltip.IsShown = function() return false end
	GameTooltip.points = nil
	W.TipPlace()
	check(GameTooltip.points == nil, "no tooltip shown: nothing placed")
	GameTooltip.IsShown, GameTooltip.IsOwned = isShown, isOwned
	beside:Hide()

	-- the editor: the side nearest to the element
	window.tipSide = "near"
	At(window, 500, 1000, 700, 300)
	At(b, 520, 560, 600, 580); eq(Tip(), "TOPRIGHT 496 600", "on its left")
	At(b, 900, 980, 600, 580); eq(Tip(), "TOPLEFT 1004 600", "on its right")
	-- a part of it with its own side (the Order drawer): the same for all its icons
	inner.tipSide = "left"
	for _, x in ipairs({ 520, 940 }) do
		At(b, x, x + 40, 600, 580)
		eq(Tip(100), "TOPRIGHT 496 600", "the drawer: on the left")
		eq(Tip(300), "TOPRIGHT 496 600", "a wide one too")
	end
	At(window, 200, 700, 700, 300)
	eq(Tip(100) .. ", " .. Tip(300), "TOPLEFT 704 600, TOPLEFT 704 600", "no room for a wide one: on the right, the narrow ones too")

	-- lists
	local items = {}
	for i = 1, 4 do items[i] = { id = 13455, n = 5 } end
	items[5] = { id = 13452, n = 2 }
	local sum = W.SumItems(items)
	check(#sum == 2 and sum[1].n == 20 and sum[2].n == 2 and items[1].n == 5, "four attachments: one line")
	local function Lines(n, most)
		local rows, drawn, last, add = {}, 0, nil, GameTooltip.AddLine
		for i = 1, n do rows[i] = i end
		GameTooltip.AddLine = function(_, l) last = l end
		local shown = W.TipList(GameTooltip, rows, function() drawn = drawn + 1 end, most)
		GameTooltip.AddLine = add
		eq(shown, drawn, "as many as said")
		return drawn .. (last and " " .. last or "")
	end
	eq(Lines(10), "10", "ten: all")
	eq(Lines(21), "9 and 12 more", "ten lines, the last one for the rest")
	eq(Lines(5, 4), "3 and 2 more", "a shorter one")
	-- Shift: the whole list, as long as it is held
	local long, drawn, fills = 21, 0, 0
	b:SetScript("OnEnter", function(self)
		W.TipOpen(self)
		drawn, fills = 0, fills + 1
		local rows = {}
		for i = 1, long do rows[i] = i end
		W.TipList(GameTooltip, rows, function() drawn = drawn + 1 end)
		W.TipShow()
	end)
	local function Shift(down) WOW.shift = down; WOW.Fire("MODIFIER_STATE_CHANGED", "LSHIFT", down and 1 or 0) end
	local said, add = nil, GameTooltip.AddLine
	GameTooltip.AddLine = function(_, l) said = l end
	b.scripts.OnEnter(b)
	GameTooltip.AddLine = add
	check(drawn == 9 and said == "and 12 more (Shift: all)", "cut short, Shift told: " .. tostring(said))
	Shift(true); eq(drawn, 21, "held: all")
	Shift(false); eq(drawn, 9, "released: cut short again")
	WOW.Fire("MODIFIER_STATE_CHANGED", "LCTRL", 1); eq(fills, 3, "another key: nothing")
	GameTooltip:Hide(); Shift(true); Shift(false)
	eq(fills, 3, "the mouse gone: not opened again")
	long = 5
	b.scripts.OnEnter(b); Shift(true); Shift(false)
	eq(fills, 4, "a short list: nothing to do")
end
