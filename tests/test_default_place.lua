-- Where the tracker starts (0.6.0-beta.15), for an account that never moved it:
-- the list on the left, a little above the chat, growing upward; the icons
-- centered in the upper part of the screen, "Centered Horizontal, then Down",
-- 8 a row. An older account (its defaults written then): a list never moved
-- takes the new ones; what the player placed or uses keeps its own.

function SETUP()
	-- as an older version wrote it: a list, the old defaults, never moved
	ShConsumsDB = { settings = { look = { compact = false, compactDir = "rightdown", compactPerLine = 6, grow = "down" } } }
end

function RUN()
	login()
	local ns = ShConsums
	local T, look, s = ns.TrackerUI, ns.Look(), ns.settings
	local f = T.frame
	local function At() local a = f.point; return a and ("%s %s %s %s"):format(a[1], a[3], a[4], a[5]) or "none" end

	-- the old defaults dropped: the new ones read
	for k, v in pairs({ compactDir = "centerdown", compactPerLine = 10, grow = "up" }) do
		eq(rawget(look, k), nil, "a list never moved: the old default dropped, " .. k)
		eq(look[k], v, "the new default read, " .. k)
	end
	T.Place()
	eq(At(), "BOTTOMLEFT BOTTOMLEFT 30 330", "never moved: the list above the chat, by its bottom")
	check(s.listPos == nil, "nothing saved")
	-- growing downward (chosen): its top where a list of LIST_H would end
	look.grow = "down"; T.Place()
	eq(At(), "TOPLEFT BOTTOMLEFT 30 630", "growing downward: by its top")
	look.grow = nil
	-- the icons, never moved: centered, in the upper part of the screen
	look.compact = true; T.Place()
	eq(At(), "TOP TOP 0 -190", "the icons: centered, in the upper part")
	check(s.compactPos == nil, "nothing saved")
	-- moved once: its own place from then on
	s.listPos = { "BOTTOMLEFT", "BOTTOMLEFT", 12, 600 }
	look.compact = false; T.Place()
	eq(At(), "BOTTOMLEFT BOTTOMLEFT 12 600", "moved: its own place kept")

	-- an older account that placed its list: its growth kept
	ShConsumsDB = { settings = { listPos = { "TOPLEFT", "BOTTOMLEFT", 40, 700 }, look = { grow = "down" } } }
	ns.InitDB()
	eq(rawget(ns.Look(), "grow"), "down", "a list placed: downward kept")
	-- before 0.6.0-beta.15 (one place for both forms): the same
	ShConsumsDB = { settings = { trackerPos = { "TOPLEFT", "BOTTOMLEFT", 40, 700 }, look = { grow = "down" } } }
	ns.InitDB()
	eq(rawget(ns.Look(), "grow"), "down", "an older place: downward kept")
	-- an account that used the icons: its grid kept
	ShConsumsDB = { settings = { look = { compact = true, compactSize = 34, compactDir = "rightdown", compactPerLine = 6 } } }
	ns.InitDB()
	eq(rawget(ns.Look(), "compactDir"), "rightdown", "the icons in use: their direction kept")
	eq(rawget(ns.Look(), "compactPerLine"), 6, "the icons in use: 6 a row kept")
	eq(rawget(ns.Look(), "compactSize"), 34, "the icons in use: 34 px kept")
	-- beta.14's defaults written, the icons never used: 40 px, 10 a row, no gap now
	ShConsumsDB = { settings = { look = { compactSize = 34, compactPerLine = 8, compactGapX = 2, compactGapY = 2 } } }
	ns.InitDB()
	local l = ns.Look()
	check(rawget(l, "compactSize") == nil and rawget(l, "compactPerLine") == nil and rawget(l, "compactGap") == nil,
		"the icons never used: the old defaults dropped")
	check(l.compactSize == 40 and l.compactPerLine == 10 and l.compactGap == 0, "the new ones read")
	-- the icons in use with the old 2 px gap: kept
	ShConsumsDB = { settings = { look = { compact = true, compactGapX = 2, compactGapY = 2 } } }
	ns.InitDB()
	eq(rawget(ns.Look(), "compactGap"), 2, "the icons in use: their 2 px gap kept")
	-- chosen, list or not: kept
	ShConsumsDB = { settings = { look = { compact = false, compactDir = "downleft", compactPerLine = 4 } } }
	ns.InitDB()
	eq(rawget(ns.Look(), "compactDir"), "downleft", "a direction chosen: kept")
	eq(rawget(ns.Look(), "compactPerLine"), 4, "a count chosen: kept")
end
