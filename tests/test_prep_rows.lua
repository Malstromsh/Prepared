-- The lines while preparing: what is left to get in full color, even with
-- none in the bags; a complete one faded, a green tick before its count.
local MONGOOSE, TITANS, STEW = 13452, 13510, 21023

function SETUP()
	WOW.state.bags[MONGOOSE] = 12
	WOW.state.bags[TITANS] = 2
end

function RUN()
	login()
	local ns = ShConsums
	local P, T = ns.Presets, ns.TrackerUI
	local p = P.New("Raid")
	P.AddItem(p, MONGOOSE).want = 20
	P.AddItem(p, TITANS).want = 2
	P.AddItem(p, STEW).want = 10
	P.Changed()
	ns.settings.placement = "float"; T.Place()
	ns.Look().onlyDue = false
	local function Line(id)
		T.Refresh(); WOW.Advance(1)
		for _, row in ipairs(T.rows) do if row:IsShown() and row.data and row.data.id == id then return row end end
	end
	local function Full(id, msg)
		local row = Line(id)
		check(row.icon.desaturated == false and row.icon.alpha == 1, msg .. ": its icon")
		check(not row.name.text:find("808080"), msg .. ": its name " .. row.name.text)
		check(not row.right.text:find("ReadyCheck") and not row.tick:IsShown(), msg .. ": no tick")
	end

	-- not preparing: a missing one greyed, as ever
	local row = Line(MONGOOSE)
	check(row.icon.desaturated == true and row.icon.alpha == 0.6 and row.name.text:find("808080"), "not preparing: greyed")

	P.SetPreparing(p.id)
	Full(MONGOOSE, "some in the bags")
	Full(STEW, "none in the bags")
	row = Line(TITANS)
	check(row.icon.desaturated == false and row.icon.alpha == 0.6, "complete: its icon faded, not greyed")
	check(row.name.text:find("808080"), "complete: its name faded")
	check(row.right.text:find("^|TInterface\\RaidFrame\\ReadyCheck%-Ready:[%d:]+|t |cff8080802/2"), "the tick before the count: " .. row.right.text)
	check(not row.tick:IsShown(), "in a list, the tick is in the text")

	-- compact: the tick on the icon, the count alone fits under it
	ns.Look().compact = true; T.ApplyLook()
	row = Line(TITANS)
	check(row.tick:IsShown() and not row.right.text:find("|T"), "compact: the tick on the icon")
	Full(STEW, "compact, none in the bags")
	ns.Look().compact = false; T.ApplyLook()

	-- the last ones reach the bags
	WOW.state.bags[STEW] = 10
	WOW.Fire("BAG_UPDATE_DELAYED"); WOW.Advance(2)
	check(Line(STEW).right.text:find("ReadyCheck"), "complete now: the tick")

	-- stopped: no tick left
	P.SetPreparing(nil)
	for _, id in ipairs({ MONGOOSE, TITANS, STEW }) do
		row = Line(id)
		check(not row.right.text:find("ReadyCheck") and not row.tick:IsShown(), "stopped: no tick")
	end
end
