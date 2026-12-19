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
	P.AddItem(p, MONGOOSE).want = 20
	P.AddItem(p, POWER).want = 20
	P.Changed(); WOW.Advance(1)

	local function notice()
		T.Refresh(); WOW.Advance(1)
		for _, row in ipairs(T.rows) do if row:IsShown() and row.data and row.data.cache then return row end end
	end
	-- the line number of a consumable's line, of the Cache's
	local function at(id)
		for i, row in ipairs(T.rows) do if row:IsShown() and row.data and row.data.id == id then return i end end
	end
	local function lit()
		local n = 0
		for _, row in ipairs(T.rows) do if row:IsShown() and row.take:IsShown() and row.takeBar:IsShown() then n = n + 1 end end
		return n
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
	b.index = at(POWER)
	ns.RowClicks.PreClick(b, "LeftButton", false)
	eq(b.type1, "macro", "its line: a click uses it")

	-- preparing
	P.SetPreparing(p.id)
	check(not notice(), "the Cache in the bags: no warning")
	cache(0)
	local row = notice()
	check(row and row.name.text:find("Cache of Mau'ari", 1, true) and row.right.text:find("0/1", 1, true), "no Cache: a warning line")
	check(row and tooltip(row):find(REASON, 1, true), "its tooltip says why")
	check(at(MONGOOSE) < at(CACHE), "not on top of the list")
	eq(at(CACHE), at(POWER) - 1, "just before the first Juju")
	eq(lit(), 0, "the bank closed: not highlighted")
	-- where it is: a bank never read, read without it, read with it
	check(row.sub.text:find("bank?", 1, true) and tooltip(row):find("has not been read", 1, true), "a bank not read: said so")
	ns.char.bankSeen = 1 -- read by an older version, that did not look for it
	eq(ns.Stock.CacheWhere(), "unknown", "a bank read before: still unknown")
	local function bank(open, n)
		if n then WOW.state.bank[CACHE] = n end
		WOW.bankOpen = open
		WOW.Fire(open and "BANKFRAME_OPENED" or "BANKFRAME_CLOSED"); WOW.Advance(1)
		return notice()
	end
	row = bank(true, 0)
	check(row.sub.text:find("to get", 1, true), "the open bank without it: to get")
	eq(at(CACHE), at(POWER) - 1, "nothing to click: before the Juju")
	eq(lit(), 0, "nothing to click: not highlighted")
	row = bank(false)
	check(row.sub.text:find("to get", 1, true) and tooltip(row):find("Witch Doctor", 1, true), "read without it: to get again")
	local function click(d)
		for i, r in ipairs(T.rows) do if r.data == d then ns.RowClicks.PreClick({ index = i, SetAttribute = function() end }, "LeftButton", false) end end
	end
	-- bank slot 3 of the first container; an empty slot in the backpack
	local moves, full = {}, false
	local from = ns.Stock.BankIds()[1]
	C_Container.GetContainerNumSlots = function(bag) return (bag == from or bag == 0) and 4 or 0 end
	C_Container.GetContainerNumFreeSlots = function(bag) return bag == 0 and not full and 4 or 0, 0 end
	C_Container.GetContainerItemInfo = function(bag, slot)
		if bag == from and slot == 3 and (WOW.state.bank[CACHE] or 0) > 0 then return { itemID = CACHE, stackCount = 1 } end
	end
	C_Container.PickupContainerItem = function(bag, slot) moves[#moves + 1] = bag .. ":" .. slot end
	row = bank(true, 1)
	check(row.sub.text:find("1 bank", 1, true) and tooltip(row):find("Click: take it", 1, true), "in the open bank: a click takes it")
	check(at(CACHE) < at(MONGOOSE), "in the open bank: on top")
	check(row.take:IsShown() and lit() == 1, "highlighted, alone")
	check(row.name.text:find("66dd66", 1, true), "its name in green")
	full = true
	click(row.data)
	eq(#moves, 0, "no room in the bags: not moved")
	full = false
	WOW.state.combat = true; click(row.data); WOW.state.combat = false
	eq(#moves, 0, "nothing in combat")
	click(row.data)
	eq(table.concat(moves, " "), from .. ":3 0:1", "from its bank slot to a free bag slot")
	row = bank(false)
	check(row.sub.text:find("1 bank", 1, true) and tooltip(row):find("At the bank", 1, true), "the bank closed: remembered")
	eq(at(CACHE), at(POWER) - 1, "the bank closed: back before the Juju")
	eq(lit(), 0, "the bank closed: no highlight left")
	click(row.data)
	eq(#moves, 2, "the bank closed: a click moves nothing")
	local tall = T.frame:GetHeight()
	cache(1)
	check(not notice(), "the Cache looted: the warning gone")
	eq(tall - T.frame:GetHeight(), 20, "the tracker a line taller with it")
	cache(0)
	-- compact
	ns.Look().compact = true; T.ApplyLook()
	row = notice()
	check(row and row.right.text:find("0/1", 1, true), "compact: its icon and the count")
	check(not row.tick:IsShown() and row.icon.desaturated == false, "compact: to get, in full color")
	ns.Look().compact = false; T.ApplyLook()
	-- a list that scrolls: the line with it, or always there to be clicked
	for _, id in ipairs({ 13510, 13454, 12404, 21151, 20452, 9088, 8412, 12217 }) do P.AddItem(p, id).want = 5 end
	ns.Look().prepLines = 5
	P.Changed(); notice()
	T.prepOffset = 99
	check(not notice() and T.prepOffset > 0, "scrolled to the end: the line scrolled away")
	eq(T.frame.scrollBar.info.header, 1, "the bar starts under the header")
	bank(true); T.prepOffset = 99
	check(notice() and T.prepOffset > 0, "the bank open, scrolled to the end: still there")
	eq(T.frame.scrollBar.info.header, 2, "the bar starts under the header and the line")
	bank(false)
	ns.Look().prepLines = 0; T.prepOffset = 0
	-- no line for the Juju (none to keep): first of the list
	p.items[2].want = 0; P.Changed()
	check(notice() and not at(POWER) and at(CACHE) < at(MONGOOSE), "no line for the Juju: first")
	p.items[2].want = 20

	-- a Juju turned off, then none; Juju Flurry (a potion) counts too
	p.items[2].off = true; P.Changed()
	check(not notice(), "the Juju turned off: no warning")
	P.RemoveItem(p, 2)
	check(not notice(), "no Juju: no warning")
	P.AddItem(p, FLURRY); P.Changed()
	check(notice(), "Juju Flurry: the warning")
	-- for another character: what its bags hold of it is not known
	ns.db.chars["Bob-Realm"] = { name = "Bob", realm = GetRealmName(), faction = ns.char.faction, class = ns.char.class, bags = {}, bank = {} }
	P.SetPreparing(p.id, "Bob-Realm")
	if P.Preparing() then check(not notice(), "for another character: no warning") else check(false, "Bob's preparation") end
end
