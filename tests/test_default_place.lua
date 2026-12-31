-- Where the tracker starts (0.6.0-beta.15), for an account that never moved it:
-- the list at the top right, off the edge; the icons centered in the upper part
-- of the screen, "Centered Horizontal, then Down". An older account's direction: the old
-- default goes for a list (the icons never seen), stays for the icons.

function SETUP()
	-- as an older version wrote it: a list, the old default direction, never moved
	ShConsumsDB = { settings = { look = { compact = false, compactDir = "rightdown", grow = "down" } } }
end

function RUN()
	login()
	local ns = ShConsums
	local T, look, s = ns.TrackerUI, ns.Look(), ns.settings
	local f = T.frame
	local function At() local a = f.point; return a and ("%s %s %s %s"):format(a[1], a[3], a[4], a[5]) or "none" end

	eq(rawget(look, "compactDir"), nil, "a list: the old default direction dropped")
	eq(look.compactDir, "centerdown", "the new default read")
	T.Place()
	eq(At(), "TOPRIGHT TOPRIGHT -110 -240", "never moved: the list at the top right")
	check(s.listPos == nil, "nothing saved")
	-- growing upward: held by its bottom, as once dragged
	look.grow = "up"; T.Place()
	eq(At(), "BOTTOMRIGHT TOPRIGHT -110 -540", "growing upward: by its bottom")
	look.grow = nil
	-- the icons, never moved: centered above the action bars
	look.compact = true; T.Place()
	eq(At(), "TOP TOP 0 -190", "the icons: centered, in the upper part")
	check(s.compactPos == nil, "nothing saved")
	-- moved once: its own place from then on
	s.listPos = { "TOPLEFT", "BOTTOMLEFT", 12, 600 }
	look.compact = false; T.Place()
	eq(At(), "TOPLEFT BOTTOMLEFT 12 600", "moved: its own place kept")

	-- an account that used the icons: its direction kept
	ShConsumsDB = { settings = { look = { compact = true, compactDir = "rightdown" } } }
	ns.InitDB()
	eq(rawget(ns.Look(), "compactDir"), "rightdown", "the icons in use: their direction kept")
	-- a direction chosen, list or not: kept
	ShConsumsDB = { settings = { look = { compact = false, compactDir = "downleft" } } }
	ns.InitDB()
	eq(rawget(ns.Look(), "compactDir"), "downleft", "a direction chosen: kept")
end
