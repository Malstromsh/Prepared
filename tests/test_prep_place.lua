-- One place for the icons, one for the list (the list shown while preparing
-- compact too): each form back at its own when switched, a drag writes the
-- shown one's only; the migration of the shared place, the defaults, the reset,
-- the auction house's unchanged.
local MONGOOSE, STEW = 13452, 250068

function SETUP()
	for _, id in ipairs({ MONGOOSE, STEW }) do WOW.state.bags[id] = 5 end
	-- an account with its tracker as a list
	-- as an older version wrote it: its growth too (downward by default then)
	ShConsumsDB = { settings = { trackerPos = { "TOPLEFT", "BOTTOMLEFT", 20, 700 }, look = { grow = "down" } } }
end

function RUN()
	login()
	WOW.Advance(2)
	local ns = ShConsums
	local T, P, s = ns.TrackerUI, ns.Presets, ns.settings
	local look, f = ns.Look(), T.frame
	look.onlyDue = false
	local p = P.New("Raid")
	for _, id in ipairs({ MONGOOSE, STEW }) do P.AddItem(p, id).want = 10 end
	P.Force(p.id); WOW.Advance(1)

	local function Text(pos) return pos and table.concat(pos, " ") or "none" end
	local function At() local a = f.point; return ("%s %s %s %s"):format(a[1], a[3], a[4], a[5]) end
	local function Places(icons, list, what)
		eq(Text(s.compactPos), icons, what .. ": the icons' place")
		eq(Text(s.listPos), list, what .. ": the list's")
	end
	local function Prepare(on) P.SetPreparing(on and p.id or nil); WOW.Advance(0.01) end
	-- the frame's edges as the game would give them, where it is dropped
	local function Edges(left, top, w, h)
		f.GetLeft, f.GetRight = function() return left end, function() return left + w end
		f.GetTop, f.GetBottom = function() return top end, function() return top - h end
	end
	local function Drag(left, top, w, h)
		f.scripts.OnDragStart(f)
		check(f.dragging, "dragged")
		Edges(left, top, w or 200, h or 100)
		f.scripts.OnDragStop(f)
	end
	local function Compact(on) look.compact = on; ns.ConfigUI.LookChanged() end
	local OLD = "TOPLEFT BOTTOMLEFT 20 700"
	local function Migrated(settings)
		local db = ShConsumsDB
		ShConsumsDB = { settings = settings }; ns.InitDB()
		local n = ns.settings
		local got = Text(n.compactPos) .. " / " .. Text(n.listPos)
		check(n.trackerPos == nil and n.prepPos == nil, "the old keys gone")
		ShConsumsDB = db; ns.InitDB()
		return got
	end

	-- older versions: the shared place to the form in use, the list's while
	-- preparing compact to the list
	Places("none", OLD, "a list: the list's")
	check(s.trackerPos == nil and s.prepPos == nil, "the old keys gone")
	local A, B = { "TOP", "BOTTOMLEFT", 5, 6 }, { "TOP", "BOTTOMLEFT", 1, 2 }
	local COMPACT = { compact = true, compactSize = 30 }
	eq(Migrated({ trackerPos = A, look = COMPACT }), "TOP BOTTOMLEFT 5 6 / none", "compact: the icons'")
	eq(Migrated({ trackerPos = A, prepPos = B, look = COMPACT }), "TOP BOTTOMLEFT 5 6 / TOP BOTTOMLEFT 1 2", "compact: the list's kept")
	eq(Migrated({ trackerPos = A, prepPos = B }), "none / TOP BOTTOMLEFT 5 6", "a list: its place (the other one a copy)")
	eq(Migrated({ compactPos = B, listPos = A }), "TOP BOTTOMLEFT 1 2 / TOP BOTTOMLEFT 5 6", "migrated: as they are")
	eq(Migrated({}), "none / none", "a new install")
	s, look = ns.settings, ns.Look()

	-- a list: a single place, preparing too
	Prepare(true)
	eq(At(), OLD, "a list, preparing: where it was")
	Drag(40, 600)
	Places("none", "TOPLEFT BOTTOMLEFT 40 600", "dragged while preparing")
	Prepare(false)
	eq(At(), "TOPLEFT BOTTOMLEFT 40 600", "stopped: the same place")

	-- compact, its icons moved: the list still opens where it was as a list
	Compact(true)
	eq(At(), "TOP TOP 0 -190", "compact, no place yet: centered, in the upper part")
	-- held by its first icon's corner from here (the grid's other direction)
	ns.Look().compactDir = "rightdown"; T.Place()
	eq(At(), "TOPLEFT TOP 0 -190", "another direction: held by its own point")
	Places("none", "TOPLEFT BOTTOMLEFT 40 600", "nothing saved by the switch")
	Drag(800, 450)
	local ICONS, LIST = "TOPLEFT BOTTOMLEFT 800 450", "TOPLEFT BOTTOMLEFT 40 600"
	Places(ICONS, LIST, "the icons dragged")
	-- placed and drawn in the same frame: nothing moves before the redraw
	P.SetPreparing(p.id)
	eq(At(), ICONS, "not before it is drawn")
	T.SavePosition()
	Places(ICONS, LIST, "nothing saved in between")
	WOW.Advance(0.01)
	eq(At(), LIST, "preparing: the list at its place"); check(f.title:IsShown(), "drawn")
	Drag(1200, 800)
	LIST = "TOPLEFT BOTTOMLEFT 1200 800"
	Places(ICONS, LIST, "the list dragged")
	T.Center(false); T.Center(true)
	Places(ICONS, LIST, "the centering: not for the list")
	Prepare(false)
	eq(At(), ICONS, "stopped: the icons at theirs"); check(not f.title:IsShown(), "drawn")
	Edges(800, 450, 200, 100)
	UIParent.width, UIParent.height = 1600, 900
	T.Center(false)
	Places("TOPLEFT BOTTOMLEFT 700 450", LIST, "centered, the icons alone")
	s.compactPos = { "TOPLEFT", "BOTTOMLEFT", 800, 450 }; T.Place()
	-- locked: not dragged
	Prepare(true)
	T.SetLocked(true); f.scripts.OnDragStart(f)
	check(not f.dragging, "locked: the list too"); T.SetLocked(false)

	-- the grid's direction changed while preparing: the icons held by their new
	-- corner once back, at the same place
	look.compactDir = "leftdown"; ns.ConfigUI.LookChanged()
	Places(ICONS, LIST, "another direction, preparing")
	Edges(800, 450, 100, 30)
	Prepare(false)
	Places("TOPRIGHT BOTTOMLEFT 900 450", LIST, "back")
	eq(At(), "TOPRIGHT BOTTOMLEFT 900 450", "held by it")
	look.compactDir = "rightdown"; ns.ConfigUI.LookChanged()
	Places(ICONS, LIST, "the direction back")

	-- stopped in the middle of a drag: the icons at their place all the same
	Prepare(true)
	f.scripts.OnDragStart(f)
	check(f.dragging, "dragged")
	Prepare(false)
	check(not f.dragging, "the drag ends")
	eq(At(), ICONS, "the icons at theirs")
	Places(ICONS, LIST, "nothing saved")

	-- the rebuff button docked to it follows the switch, even at the same height
	local placed, Place = 0, ns.Rebuff.Place
	s.rebuffDockList = nil -- docked
	ns.Rebuff.Place = function() if f.lookPrep then placed = placed + 1 end end
	Prepare(true)
	check(placed > 0, "the rebuff button placed once the list is drawn")
	ns.Rebuff.Place = Place

	-- the auction house: beside its window, its own offset, then the list's place
	AuctionHouseFrame = CreateFrame("Frame", "AuctionHouseFrame")
	AuctionHouseFrame.GetRight, AuctionHouseFrame.GetTop = function() return 500 end, function() return 900 end
	AuctionHouseFrame.GetEffectiveScale, f.GetEffectiveScale = function() return 1 end, function() return 1 end
	AuctionHouseFrame:Show()
	WOW.Fire("AUCTION_HOUSE_SHOW"); WOW.Advance(0.1)
	check(f.point[2] == AuctionHouseFrame and f.point[4] == 4, "beside the auction house")
	Drag(530, 880)
	eq(Text(s.dockOffsets.auction), "30 -20", "dragged there: its place beside it")
	Places(ICONS, LIST, "at the auction house")
	AuctionHouseFrame:Hide(); WOW.Fire("AUCTION_HOUSE_CLOSED"); WOW.Advance(0.1)
	eq(At(), LIST, "closed: the list at its place")
	AuctionHouseFrame:Show(); WOW.Fire("AUCTION_HOUSE_SHOW"); WOW.Advance(0.1)
	eq(f.point[4], 30, "open again: where it was dragged")
	Prepare(false)
	eq(At(), ICONS, "stopped there: the icons at theirs")
	AuctionHouseFrame:Hide(); WOW.Fire("AUCTION_HOUSE_CLOSED"); WOW.Advance(0.1)

	-- a list again, then compact: each at its own place, a drag writes the
	-- shown one's only
	Edges(800, 450, 200, 100)
	Compact(false)
	eq(At(), LIST, "a list: the list's place")
	Places(ICONS, LIST, "nothing saved by the switch")
	Drag(300, 300)
	LIST = "TOPLEFT BOTTOMLEFT 300 300"
	Places(ICONS, LIST, "the list dragged: its place alone")
	Compact(true)
	eq(At(), ICONS, "compact again: the icons'")
	Places(ICONS, LIST, "there and back")
	Prepare(true); eq(At(), LIST, "preparing: where the list was dragged"); Prepare(false)

	-- switched while preparing: the list both ways
	Prepare(true)
	Compact(false); eq(At(), LIST, "a list while preparing")
	Compact(true); eq(At(), LIST, "compact while preparing: the list too")
	Places(ICONS, LIST, "nothing saved")
	Prepare(false)

	-- no place known: the right edge, centered
	s.listPos = nil
	Prepare(true)
	-- this account grows downward (kept from before): its top where a list would end
	eq(At(), "TOPLEFT BOTTOMLEFT 30 630", "by default: on the left, above the chat")
	eq(Text(s.listPos), "none", "not saved until it is dragged")
	Prepare(false)
	eq(At(), ICONS, "back")

	-- reset: both
	s.listPos = { "TOPLEFT", "BOTTOMLEFT", 1, 2 }
	ns.ConfigUI.ResetSection("tracker")
	Places("none", "none", "reset")
end
