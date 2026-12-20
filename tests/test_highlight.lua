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
				check(row.nextBorder:IsShown() == line:IsShown(), "a list: the line outlined")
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
	eq(plain, "Click: use it\nShift: full tooltip", "off: nothing about what follows")

	-- on, by its list
	ns.ConfigUI.Show(); ShConsumsConfig.tabs[3]:Click()
	local o = ns.ConfigUI.options
	eq(o.showNext.text, "Button", "the button")
	o.showNext:Click(); WOW.MenuClick("Both")
	check(ns.ShowNext() == "both" and o.showNext.text == "Both", "both chosen")
	local sample = 0
	for _, row in ipairs(o.trackerPreview.rows) do if row.nextLine and row.nextLine:IsShown() then sample = sample + 1 end end
	eq(sample, 1, "shown in the preview")
	-- the mouse over its sample lines, something being next: nothing of the real one
	check(R.marked ~= nil, "something is next")
	for _, shift in ipairs({ false, true }) do
		WOW.shift = shift
		for _, row in ipairs(o.trackerPreview.rows) do
			if row:IsShown() and row.data then
				said = {}
				row.scripts.OnEnter(row)
				check(not table.concat(said, "\n"):find("Next: ", 1, true), "a sample line: not what follows")
			end
		end
	end
	WOW.shift = false
	GameTooltip:Hide()
	ShConsumsConfig:Hide(); WOW.Advance(1)
	eq(Lit(), RUM .. " next", "the rum first")
	look.compact = true; ns.ConfigUI.LookChanged()
	eq(Lit(), RUM .. " next", "compact: its icon")
	look.compact = false; ns.ConfigUI.LookChanged()
	T.Refresh(); T.Refresh()
	eq(Lit(), RUM .. " next", "drawn again: the same")

	-- light mode: its teal, in a list and compact; green again once off
	local glow
	for _, row in ipairs(f.rows) do if row.nextLine and row.nextLine:IsShown() then glow = row.nextGlow end end
	local red = {}
	glow.SetVertexColor = function(_, r, g, b) red.glow = r .. " " .. g .. " " .. b end
	local teal = table.concat(P.LIGHT_RGB, " ")
	p.items[1].light = true
	for _, compact in ipairs({ true, false }) do
		look.compact = compact; ns.ConfigUI.LookChanged()
		P.ToggleLight(p); WOW.Advance(1)
		check(f.light == "on" and Lit() == RUM .. " next", "light mode on: the rum still")
		eq(red.glow, teal, "light mode: teal")
		P.ToggleLight(p); WOW.Advance(1)
		eq(red.glow, "0.3 1 0.3", "off: green")
	end
	p.items[1].light = nil; T.Refresh()
	glow.SetVertexColor = nil

	-- one plan for each refresh, as without it
	local plans, Plan = 0, R.Plan
	R.Plan = function(...) plans = plans + 1 return Plan(...) end
	R.Refresh(); T.Highlight(); T.Highlight(true)
	eq(plans, 1, "nothing worked out again")
	R.Plan = Plan

	-- its tooltip: a few lines of its own, not the game's of the item
	WOW.shift = false
	local items, SetItem = 0, GameTooltip.SetItemByID
	GameTooltip.SetItemByID = function() items = items + 1 end
	local Name = ns.Catalog.Name
	local text = Tip(RUM)
	eq(text, "Next: " .. Name(DENSE) .. " MH, " .. Name(DENSE) .. " OH, " .. Name(STEW) .. " and 3 more\nClick: use it\nShift: full tooltip", "short")
	check(GameTooltip:GetText() == Name(RUM) and items == 0, "under its name")
	-- Shift: the full one, as long as it is held
	said = {}; WOW.shift = true; WOW.Fire("MODIFIER_STATE_CHANGED", "LSHIFT", 1)
	text = table.concat(said, "\n")
	check(items == 1 and text:find("In bags: 5 (keep 5), in bank", 1, true), "Shift: the item's, the counts")
	check(text:find("instant buff, before eating", 1, true) and text:find("consumables", 1, true), "its step, what follows and the total")
	check(not text:find("Shift:", 1, true), "nothing more to show")
	eq(Count(text, "Click: use it"), 1, "Shift: the click still told")
	said = {}; WOW.shift = false; WOW.Fire("MODIFIER_STATE_CHANGED", "LSHIFT", 0)
	check(items == 1 and table.concat(said, "\n"):find("Shift: full tooltip", 1, true), "released: short again")
	GameTooltip:Hide()
	-- another line; the stock only when it lacks some
	eq(Tip(TITANS), "Click: use it\nShift: full tooltip", "another line: what a click does")
	WOW.state.bags[TITANS] = 2; ns.char.bank[TITANS] = 3
	WOW.Fire("BAG_UPDATE_DELAYED"); WOW.Advance(1)
	eq(Tip(TITANS), "In bags: 2 (keep 5), 3 bank\nClick: use it\nShift: full tooltip", "under the count to keep: the stock, in one line")
	WOW.state.bags[TITANS] = 5; ns.char.bank[TITANS] = nil
	WOW.Fire("BAG_UPDATE_DELAYED"); WOW.Advance(1)
	-- an enchant: its hand
	Tip(DENSE)
	check(GameTooltip:GetText():find("MH", 1, true), "its hand: " .. GameTooltip:GetText())
	GameTooltip.SetItemByID = SetItem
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

	-- the next one's cooldown over its icon, then its time left again
	local container, cools = C_Container, {}
	local real = container.GetItemCooldown
	container.GetItemCooldown = function(id) local c = cools[id]; if c then return c[1], c[2] end return 0, 0 end
	local function RowOf(id, slot)
		for _, row in ipairs(f.rows) do
			if row:IsShown() and row.data and row.data.id == id and (not slot or row.data.entry.slot == slot) then return row end
		end
	end
	local function Cool(id, start, length) cools[id] = start and { start, length }; WOW.Fire("BAG_UPDATE_COOLDOWN"); WOW.Advance(0.3) end
	WOW.state.weapon.mh = { left = 1800000, id = ns.Catalog.Get(DENSE).e }
	WOW.Fire("UNIT_INVENTORY_CHANGED", "player")
	Buff(STEW); Buff(CHILI)
	WOW.state.auras[ns.Catalog.Get(MONGOOSE).b] = { expirationTime = WOW.now + 100, duration = 3600 }; Read() -- about to fade
	for _, compact in ipairs({ true, false }) do
		look.compact = compact; ns.ConfigUI.LookChanged(); WOW.Advance(1)
		eq(Lit(), MONGOOSE .. " next", "the elixir about to fade")
		local row = RowOf(MONGOOSE)
		local before = row.cdDuration
		eq(before, compact and 3600 or nil, "before: the time left, or nothing in a list")
		local at = WOW.now
		Cool(MONGOOSE, at, 20)
		check(row.cdStart == at and row.cdDuration == 20 and row.cd:IsShown(), "its cooldown")
		T.Refresh()
		check(row.cdDuration == 20, "drawn again: the same")
		check(RowOf(TITANS).cdDuration ~= 20, "not on the others")
		WOW.now = at + 19; T.Tick(); eq(row.cdDuration, 20, "still running")
		WOW.now = at + 20; T.Tick()
		eq(row.cdDuration, before, "over, no event: the time left back")
		Cool(MONGOOSE)
	end
	Cool(MONGOOSE, WOW.now, 20)

	-- a fight in the middle of it: its time left
	look.hideInCombat, look.compact = false, true; ns.ConfigUI.LookChanged()
	eq(RowOf(MONGOOSE).cdDuration, 20, "recharging")
	WOW.state.combat = true; WOW.Fire("PLAYER_REGEN_DISABLED")
	eq(RowOf(MONGOOSE).cdDuration, 3600, "a fight: the buff's")
	WOW.Fire("BAG_UPDATE_COOLDOWN"); T.Refresh()
	eq(RowOf(MONGOOSE).cdDuration, 3600, "nothing more in it")
	WOW.state.combat = false; WOW.Fire("PLAYER_REGEN_ENABLED"); WOW.Advance(1)
	Cool(MONGOOSE)
	container.GetItemCooldown = real

	-- the meal in progress: pale, its own time left; the elixir meanwhile lit
	WOW.items[STEW] = { name = "Stew", spell = "Food", spellID = 5004 }
	local function Eat(left) WOW.state.auras[5004] = left and { expirationTime = WOW.now + left, duration = 30, name = "Food" } or nil; Read() end
	for _, compact in ipairs({ true, false }) do
		look.compact = compact; ns.ConfigUI.LookChanged()
		Eat(30)
		eq(Lit(), STEW .. " wait, " .. MONGOOSE .. " next", "eating: the elixir lit, the food pale")
		local row = RowOf(STEW)
		local function Text() return (compact and row.time or row.right).text end
		check(Text():find("29s", 1, true) and Text():find("b0b0b0", 1, true), "the meal's time left, pale: " .. Text())
		WOW.now = WOW.now + 5; T.Tick()
		check(Text():find("24s", 1, true), "it runs: " .. Text())
		T.Refresh()
		check(Text():find("24s", 1, true), "drawn again: the same")
		Eat(nil)
		check(not Text():find("24s", 1, true) and not Text():find("b0b0b0", 1, true) and Text():find("5", 1, true), "over: its buff's again: " .. Text())
		eq(Lit(), MONGOOSE .. " next", "the elixir alone")
	end
	Buff(MONGOOSE); WOW.state.auras[ns.Catalog.Get(TITANS).b] = nil; Eat(30)
	eq(Lit(), STEW .. " wait", "nothing to use before its end: the food alone")
	Buff(TITANS); Eat(nil)
	for _, row in ipairs(f.rows) do if row.data and row.data.id == STEW then R.LockMeal(row.data) end end
	R.Refresh()
	check(R.mealMark and R.mealMark.ends == nil and Lit() == STEW .. " wait", "just pressed: pale, no time yet")
	R.mealLock = nil
	ns.SetShowNext("button"); WOW.Advance(1)
	check(Lit() == "" and R.mealMark == nil, "the button alone: nothing on the tracker")
	ns.SetShowNext("tracker")
	WOW.items[STEW] = nil
	WOW.state.auras[ns.Catalog.Get(CHILI).b], WOW.state.auras[ns.Catalog.Get(STEW).b] = nil, nil
	WOW.state.weapon.mh = nil
	WOW.Fire("UNIT_INVENTORY_CHANGED", "player"); Read()
	eq(Lit(), DENSE .. "mh next", "the stone due again")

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
