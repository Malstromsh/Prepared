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

	At(window, 500, 800, 700, 300); At(b, 520, 560, 400, 380)
	eq(Tip(), "TOPLEFT 804 400", "on the right, level with the element")
	At(window, 1300, 1580, 700, 300); At(b, 1320, 1360, 400, 380)
	eq(Tip(), "TOPRIGHT 1296 400", "at the screen's edge: on the left")
	At(b, 1320, 1360, 60, 40)
	eq(Tip(), "TOPRIGHT 1296 100", "at its bottom: kept on the screen")
	-- other scales: the window's, the tooltip's
	At(window, 500, 800, 700, 300, 0.5); At(b, 520, 560, 400, 380, 0.5); At(GameTooltip, 0, 0, 0, 0, 2)
	eq(Tip(), "TOPLEFT 204 100", "in the tooltip's own units")
	At(GameTooltip, 0, 0, 0, 0)

	-- another window of the addon beside it
	At(window, 500, 800, 700, 300); At(b, 520, 560, 400, 380)
	local beside = At(W.TipWindow(CreateFrame("Frame", nil, window)), 804, 1000, 700, 300)
	eq(Tip(), "TOPLEFT 1004 400", "past it")
	At(beside, 804, 1500, 700, 300)
	eq(Tip(), "TOPRIGHT 496 400", "no room past it: the other side")
	At(beside, 804, 1000, 700, 450)
	eq(Tip(), "TOPLEFT 804 400", "higher than the tooltip: not in its way")
	At(beside, 804, 1500, 700, 300); At(window, 100, 800, 700, 300)
	eq(Tip(), "TOPLEFT 804 400", "no room either side: over it rather than over its own")
	beside:Hide()

	-- the editor: the nearest side
	window.tipNearest = true
	At(window, 500, 1000, 700, 300); At(b, 520, 560, 400, 380)
	eq(Tip(), "TOPRIGHT 496 400", "on its left")
	At(b, 900, 980, 400, 380)
	eq(Tip(), "TOPLEFT 1004 400", "on its right")
	At(window, 100, 600, 700, 300); At(b, 120, 160, 400, 380)
	eq(Tip(), "TOPLEFT 604 400", "no room there: the other one")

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
end
