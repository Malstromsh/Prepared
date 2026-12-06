-- A unique item (R.O.I.D.S.): one at a time, its count fixed.
local ROIDS, MONGOOSE, GIANTS = 8410, 13452, 9206

function SETUP()
	WOW.items[ROIDS] = { name = "R.O.I.D.S.", stack = 20 }
	WOW.items[MONGOOSE] = { name = "Elixir of the Mongoose", stack = 20 }
	C_TooltipInfo = { GetItemByID = function(id)
		if id == ROIDS then return { lines = { { leftText = "R.O.I.D.S." }, { leftText = "Unique" } } } end
		if id == GIANTS then return { lines = { { leftText = "Elixir of Giants" }, { leftText = "Unique (5)" } } } end
		if id == MONGOOSE then return { lines = { { leftText = "Elixir of the Mongoose" } } } end
		return { lines = {} } -- not loaded yet
	end }
end

function RUN()
	login()
	local ns = ShConsums
	eq(ns.Catalog.UniqueCount(ROIDS), 1, "R.O.I.D.S.: unique")
	eq(ns.Catalog.UniqueCount(GIANTS), 5, "Unique (5)")
	eq(ns.Catalog.UniqueCount(MONGOOSE), false, "the elixir is not unique")
	check(ns.Catalog.UniqueCount(12345) == nil, "not loaded yet: unknown")

	local p = ns.Presets.New("Raid")
	local roids = ns.Presets.AddItem(p, ROIDS)
	eq(roids.want, 1, "added: one, not a stack")
	local mg = ns.Presets.AddItem(p, MONGOOSE)
	eq(mg.want, 20, "the elixir: a stack")
	-- an older preset carrying a stack of it: one
	roids.want = 20
	check(ns.Presets.CapUnique(roids) and roids.want == 1, "capped to one")
	-- the editor: the count fixed
	ns.ConfigUI.Toggle()
	ns.ConfigUI.selected = p.id
	ns.ConfigUI.Refresh()
	local row = ns.ConfigUI.itemRows[1]
	check(row and not row.plus:IsShown() and not row.minus:IsShown(), "no + / - for a unique item")
	check(ns.ConfigUI.itemRows[2].plus:IsShown(), "+ / - for the elixir")
end
