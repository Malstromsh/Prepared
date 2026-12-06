-- Healthstones stay out of presets: the Raid buffs tab expects one when a
-- warlock is in the group.
local MAJOR_HS, TITANS = 9421, 13510

function SETUP() end

function RUN()
	login()
	local ns = ShConsums
	check(ns.Catalog.IsHealthstone(MAJOR_HS), "a healthstone")
	check(not ns.Catalog.IsHealthstone(TITANS), "the flask is not")
	-- an older preset with a healthstone in it: removed (at login)
	local old = ns.Presets.New("Old")
	old.items = { { id = TITANS, want = 2 }, { id = MAJOR_HS, want = 1 } }
	eq(ns.Presets.DropHealthstones(), 1, "one removed")
	eq(#old.items, 1, "the old preset's healthstone removed")
	eq(old.items[1].id, TITANS, "the rest kept")
	-- added by hand: refused
	local p = ns.Presets.New("Raid")
	check(ns.Presets.AddItem(p, MAJOR_HS) == nil, "not added by hand")
	eq(#p.items, 0, "nothing added")
	-- not offered in the picker
	for _, c in ipairs(ns.Catalog.List("conjured", true, true)) do
		check(not ns.Catalog.IsHealthstone(c.id), "picker without healthstones: " .. tostring(c.n))
	end
	-- a WoWSims setup with one (Protection warrior)
	local sim = { items = { { TITANS }, { MAJOR_HS } }, stones = { mh = {}, oh = {} } }
	ns.Presets.ImportWowSims(p, sim)
	eq(#p.items, 1, "WoWSims import: the flask only")
end
