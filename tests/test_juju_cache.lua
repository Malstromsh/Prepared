-- The Jujus need the Cache of Mau'ari in the bags: a warning while preparing,
-- and the rebuff button skips them without it.
local CACHE, POWER, FLURRY, MONGOOSE = 12384, 12451, 12450, 13452

function SETUP()
	for _, id in ipairs({ POWER, MONGOOSE }) do WOW.state.bags[id] = 5 end
end

function RUN()
	login()
	local ns = ShConsums
	local P, T = ns.Presets, ns.TrackerUI
	ns.settings.rebuffConfirmWorld = false
	ns.settings.placement = "float"; T.Place()
	local p = P.New("Raid")
	P.AddItem(p, POWER).want = 20
	P.AddItem(p, MONGOOSE).want = 20
	P.Changed(); WOW.Advance(1)

	local function notice()
		T.Refresh(); WOW.Advance(1)
		for _, row in ipairs(T.rows) do if row:IsShown() and row.empty == "cache" and not row.data then return row end end
	end
	local function cache(n)
		WOW.state.bags[CACHE] = n
		WOW.Fire("BAG_UPDATE_DELAYED"); WOW.Advance(2)
	end
	local function tooltip(frame)
		local lines, addLine = {}, GameTooltip.AddLine
		GameTooltip.AddLine = function(_, text) lines[#lines + 1] = tostring(text) end
		frame.scripts.OnEnter(frame)
		GameTooltip.AddLine = addLine
		return table.concat(lines, "\n")
	end
	local REASON = "Cache of Mau'ari must be in the bags"

	-- the rebuff button: the Juju (an instant buff, first) skipped
	check(not notice(), "not preparing: no warning line")
	eq((ns.Rebuff.Next() or {}).id, MONGOOSE, "no Cache: the next consumable, not the Juju")
	local q = P.New("Juju only")
	P.AddItem(q, POWER)
	local plan, missing = ns.Rebuff.Plan(q)
	check(#plan == 0 and missing, "a Juju alone: nothing to press")
	-- its line in the tracker: no click, and why
	local index
	for i, row in ipairs(T.rows) do if row.data and row.data.id == POWER then index = i end end
	local b = { index = index, SetAttribute = function(self, k, v) self[k] = v end }
	ns.RowClicks.PreClick(b, "LeftButton", false)
	eq(b.type1, nil, "its line: a click uses nothing")
	T.rows[index].GetLeft = function() return 600 end
	T.rows[index].GetTop = function() return 500 end
	ns.RowClicks.Update()
	local text = tooltip(ns.RowClicks.buttons[index])
	check(text:find(REASON, 1, true) and not text:find("Click: use it", 1, true), "its line says why: " .. text)
	-- the Cache in the bags: the Juju first
	cache(1)
	eq((ns.Rebuff.Next() or {}).id, POWER, "with the Cache: the Juju")
	ns.RowClicks.PreClick(b, "LeftButton", false)
	eq(b.type1, "macro", "its line: a click uses it")

	-- preparing
	P.SetPreparing(p.id)
	check(not notice(), "the Cache in the bags: no warning")
	cache(0)
	local row = notice()
	check(row and row.name.text:find("Cache of Mau'ari", 1, true) and row.right.text:find("missing"), "no Cache: a warning line")
	check(row and tooltip(row):find(REASON, 1, true), "its tooltip says why")
	eq(row and row.data, nil, "not a consumable's line")
	local tall = T.frame:GetHeight()
	cache(1)
	check(not notice(), "the Cache looted: the warning gone")
	eq(tall - T.frame:GetHeight(), 20, "the tracker a line taller with it")
	cache(0)
	-- compact
	ns.Look().compact = true; T.ApplyLook()
	row = notice()
	check(row and row.right.text:find("!", 1, true), "compact: its icon and a !")
	ns.Look().compact = false; T.ApplyLook()
	-- a list that scrolls: still there at its end
	for _, id in ipairs({ 13510, 13454, 12404, 21151, 20452, 9088, 8412, 12217 }) do P.AddItem(p, id).want = 5 end
	ns.Look().prepLines = 5
	P.Changed(); notice()
	T.prepOffset = 99
	check(notice() and T.prepOffset > 0, "scrolled to the end: the warning stays")
	eq(T.frame.scrollBar.info.header, 2, "the bar starts under the header and the warning")
	ns.Look().prepLines = 0; T.prepOffset = 0

	-- a Juju turned off, then none; Juju Flurry (a potion) counts too
	p.items[1].off = true; P.Changed()
	check(not notice(), "the Juju turned off: no warning")
	P.RemoveItem(p, 1)
	check(not notice(), "no Juju: no warning")
	P.AddItem(p, FLURRY); P.Changed()
	check(notice(), "Juju Flurry: the warning")
	-- for another character: what its bags hold of it is not known
	ns.db.chars["Bob-Realm"] = { name = "Bob", realm = GetRealmName(), faction = ns.char.faction, class = ns.char.class, bags = {}, bank = {} }
	P.SetPreparing(p.id, "Bob-Realm")
	if P.Preparing() then check(not notice(), "for another character: no warning") else check(false, "Bob's preparation") end
end
