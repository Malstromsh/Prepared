-- The tracker highlight (Show next consumable, the button alone by default): the tracker's line of what the
-- rebuff button, or its key, uses next; pale while it waits, its tooltip saying why.
local RUM, STEW, MONGOOSE, TITANS, DENSE, CHILI = 21151, 250068, 13452, 13510, 12643, 12217
local ALL = { RUM, DENSE, STEW, MONGOOSE, TITANS, CHILI }
local worn = { [16] = 1, [17] = 1 }

function SETUP()
	for _, id in ipairs(ALL) do WOW.state.bags[id] = 5 end
	GetInventoryItemID = function(_, slot) return worn[slot] end
	local instant = C_Item.GetItemInfoInstant
	C_Item.GetItemInfoInstant = function(id) if id == 1 then return 1, nil, nil, nil, nil, 2, 4 end return instant(id) end -- a mace
end

function RUN()
	login()
	local ns = ShConsums
	local P, R, T, look = ns.Presets, ns.Rebuff, ns.TrackerUI, ns.Look()
	check(ns.ShowNext() == "button", "the button alone by default")
	look.onlyDue = false
	ns.settings.rebuffConfirmWorld = false
	local p = P.New("Raid")
	p.items = {}
	for _, id in ipairs(ALL) do
		if id == DENSE then
			p.items[#p.items + 1] = { id = id, slot = "mh", want = 5 }
			p.items[#p.items + 1] = { id = id, slot = "oh", want = 5 }
		else p.items[#p.items + 1] = { id = id, want = 5 } end
	end
	P.Force(p.id); WOW.Advance(2)
	local f = T.frame

	-- the lines lit: "id tone", the hand too for a stone
	local function Lit()
		local out = {}
		for _, row in ipairs(f.rows) do
			local line, glow = row.nextLine, row.nextGlow
			if row:IsShown() and line and (line:IsShown() or glow:IsShown()) then
				check(line:IsShown() ~= glow:IsShown() and glow:IsShown() == (f.lookCompact and true or false), "a line lit, or an icon's glow")
				out[#out + 1] = row.data.id .. (row.data.entry.slot or "") .. " " .. row.nextTone
			end
		end
		return table.concat(out, ", ")
	end
	local function Buff(id) WOW.state.auras[ns.Catalog.Get(id).b] = { expirationTime = WOW.now + 3600, duration = 3600 } end
	local function Read() WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1) end
	-- the tooltip of a lit line, its own lines, as the mouse over its use button
	local said
	local add, double = GameTooltip.AddLine, GameTooltip.AddDoubleLine
	GameTooltip.AddLine = function(_, l) said[#said + 1] = l end
	GameTooltip.AddDoubleLine = function(_, l) said[#said + 1] = l end
	local function Tip(id)
		for i, row in ipairs(f.rows) do
			if row:IsShown() and row.data and row.data.id == id then
				said = {}
				local b = ns.RowClicks.buttons[i]
				b.scripts.OnEnter(b)
				return table.concat(said, "\n"), #said
			end
		end
	end
	local function Count(text, part)
		local n, at = 0, 1
		while true do
			local from, to = text:find(part, at, true)
			if not from then return n end
			n, at = n + 1, to + 1
		end
	end
	local rect = R.ScreenRect
	R.ScreenRect = function() return 100, 500, 30, 30 end
	T.Refresh()
	if f.mover:IsShown() then T.SetLocked(true) end

	eq(Lit(), "", "off: nothing lit")
	check(R.marked == nil, "nothing kept")
	local plain = Tip(RUM)
	check(not plain:find("before eating", 1, true), "off: the line's tooltip as before")

	-- on, by its list
	ns.ConfigUI.Show(); ShConsumsConfig.tabs[3]:Click()
	local o = ns.ConfigUI.options
	eq(o.showNext.text, "Button", "the button")
	o.showNext:Click(); WOW.MenuClick("Both")
	check(ns.ShowNext() == "both" and o.showNext.text == "Both", "both chosen")
	local sample = 0
	for _, row in ipairs(o.trackerPreview.rows) do if row.nextLine and row.nextLine:IsShown() then sample = sample + 1 end end
	eq(sample, 1, "shown in the preview")
	ShConsumsConfig:Hide(); WOW.Advance(1)
	eq(Lit(), RUM .. " next", "the rum first")
	look.compact = true; ns.ConfigUI.LookChanged()
	eq(Lit(), RUM .. " next", "compact: its icon")
	look.compact = false; ns.ConfigUI.LookChanged()
	T.Refresh(); T.Refresh()
	eq(Lit(), RUM .. " next", "drawn again: the same")

	-- one plan for each refresh, as without it
	local plans, Plan = 0, R.Plan
	R.Plan = function(...) plans = plans + 1 return Plan(...) end
	R.Refresh(); T.Highlight(); T.Highlight(true)
	eq(plans, 1, "nothing worked out again")
	R.Plan = Plan

	-- its tooltip: the button's, shorter
	WOW.shift = false
	local text, n = Tip(RUM)
	check(text:find("instant buff, before eating", 1, true), "its step")
	check(text:find("(Shift: all)", 1, true) and text:find("consumables", 1, true), "what follows, and the total")
	check(n <= 10, "short: " .. n)
	eq(Count(text, "Click: use it"), 1, "what a click does")
	said = {}; WOW.shift = true; WOW.Fire("MODIFIER_STATE_CHANGED", "LSHIFT", 1)
	text = table.concat(said, "\n")
	check(#said > n and not text:find("Shift: all", 1, true), "Shift: the whole list")
	eq(Count(text, "Click: use it"), 1, "Shift: the click still told")
	WOW.shift = false; WOW.Fire("MODIFIER_STATE_CHANGED", "LSHIFT", 0); GameTooltip:Hide()
	check(not Tip(TITANS):find("consumables", 1, true), "another line: its own only")

	-- the button hidden: its key's all the same
	ns.SetShowNext("tracker"); WOW.Advance(1)
	check(not ShConsumsRebuff:IsShown() and Lit() == RUM .. " next", "button hidden: still lit")
	Buff(RUM); Read()
	eq(Lit(), DENSE .. "mh next", "then the stone, on its hand")

	-- waiting: moving, a cast, a meal, the chili
	local speed = WOW.state.speed
	WOW.state.weapon.mh = { left = 1800000, id = ns.Catalog.Get(DENSE).e }
	WOW.state.weapon.oh = { left = 1800000, id = ns.Catalog.Get(DENSE).e }
	Buff(MONGOOSE); Buff(TITANS)
	WOW.Fire("UNIT_INVENTORY_CHANGED", "player"); Read()
	eq(Lit(), STEW .. " next", "the food")
	WOW.state.speed = 7; WOW.Fire("PLAYER_STARTED_MOVING"); WOW.Advance(1)
	eq(Lit(), STEW .. " wait", "moving: pale")
	check(Tip(STEW):find("Stop to use it", 1, true), "moving: why")
	WOW.state.speed = speed; WOW.Fire("PLAYER_STOPPED_MOVING"); WOW.Advance(1)
	eq(Lit(), STEW .. " next", "stopped: lit again")
	WOW.state.auras[433] = { expirationTime = WOW.now + 30, duration = 30, name = "Food" }; Read()
	check(Lit():find(" wait", 1, true), "eating: pale")
	local id = R.marked.held.id
	text = Tip(id)
	eq(Count(text, "Waits for the end of the current meal.") + Count(text, "In progress: its buff comes in a moment."), 1, "eating: why, once")
	WOW.state.auras[433] = nil
	Buff(CHILI); Read()
	eq(Lit(), STEW .. " wait", "the chili on: the meal is the player's")
	eq(Count(Tip(STEW), "Eating would remove"), 1, "the chili: why, once")
	WOW.state.auras[ns.Catalog.Get(CHILI).b] = nil
	WOW.state.weapon.mh = nil
	WOW.Fire("UNIT_INVENTORY_CHANGED", "player"); Read()
	eq(Lit(), DENSE .. "mh next", "the stone due again")
	for _, row in ipairs(f.rows) do if row.data and row.data.id == DENSE and row.data.entry.slot == "mh" then R.LockHand(row.data) end end
	R.Refresh()
	eq(Lit(), DENSE .. "mh wait", "being applied: pale")
	R.handLocks, R.applying = {}, nil
	R.Refresh()

	-- a fight: gone from its start, nothing until its end
	look.hideInCombat = false
	check(Lit() ~= "", "lit before it")
	local calls, MarkOf = 0, R.MarkOf
	WOW.state.combat = true; WOW.Fire("PLAYER_REGEN_DISABLED")
	eq(Lit(), "", "a fight: gone")
	R.MarkOf = function(...) calls = calls + 1 return MarkOf(...) end
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(20); T.Refresh()
	check(f:IsShown() and Lit() == "" and calls == 0, "nothing looked for in it")
	R.MarkOf = MarkOf
	WOW.state.combat = false; WOW.Fire("PLAYER_REGEN_ENABLED"); WOW.Advance(1)
	eq(Lit(), DENSE .. "mh next", "back after it")

	-- preparing, all up, then off
	P.SetPreparing(p.id); WOW.Advance(1)
	eq(Lit(), "", "preparing: none")
	P.SetPreparing(nil); WOW.Advance(1)
	check(Lit() ~= "", "back")
	WOW.state.weapon.mh = { left = 1800000, id = ns.Catalog.Get(DENSE).e }
	Buff(STEW); Buff(CHILI)
	WOW.Fire("UNIT_INVENTORY_CHANGED", "player"); Read()
	eq(Lit(), "", "all up: none")
	WOW.state.auras[ns.Catalog.Get(MONGOOSE).b] = nil; Read()
	eq(Lit(), MONGOOSE .. " next", "the elixir")
	ns.ConfigUI.ResetSection("tracker", true)
	eq(ns.ShowNext(), "tracker", "the tracker's reset leaves it")
	ns.ConfigUI.ResetSection("rebuff", false)
	eq(ns.ShowNext(), "tracker", "nor the button's look")
	ns.ConfigUI.ResetSection("rebuff", true)
	check(ns.ShowNext() == "button" and Lit() == "" and R.marked == nil, "reset: off")
	GameTooltip.AddLine, GameTooltip.AddDoubleLine, R.ScreenRect = add, double, rect
end
