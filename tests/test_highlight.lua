-- The tracker highlight (Show next consumable: Key only or Both, the button alone by default): the tracker's line of what the
-- rebuff button, or its key, uses next; pale while it waits, its tooltip saying why.
local RUM, STEW, MONGOOSE, TITANS, DENSE, CHILI = 21151, 250068, 13452, 13510, 12643, 12217
local ALL = { RUM, DENSE, STEW, MONGOOSE, TITANS, CHILI }
local worn = { [16] = 1, [17] = 1 }

function SETUP()
	for _, id in ipairs(ALL) do WOW.state.bags[id] = 5 end
	SetBinding("F", "CLICK ShConsumsRebuffButton:LeftButton") -- Key only needs a key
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

	-- why it waits, in a word on its line; on its icon, what the player has to act on, when it fits
	local function Word(id, slot, word, onIcon, what)
		for _, compact in ipairs({ true, false }) do
			look.compact = compact; ns.ConfigUI.LookChanged(); WOW.Advance(1)
			for _, row in ipairs(f.rows) do
				if row:IsShown() and row.data and row.data.id == id and (not slot or row.data.entry.slot == slot) then
					local text = ((compact and row.time or row.right).text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
					eq(text, compact and onIcon or not compact and word or "", what .. (compact and ", compact" or ", list"))
				end
			end
		end
	end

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
	Word(STEW, nil, "stop", "stop", "moving")
	look.compactSize = 20
	Word(STEW, nil, "stop", "", "moving, too small an icon")
	look.compactSize = 34; ns.ConfigUI.LookChanged()
	WOW.state.speed = speed; WOW.Fire("PLAYER_STOPPED_MOVING"); WOW.Advance(1)
	eq(Lit(), STEW .. " next", "stopped: lit again")
	Word(STEW, nil, "x5", "", "stopped")
	WOW.state.auras[433] = { expirationTime = WOW.now + 30, duration = 30, name = "Food" }; Read()
	check(Lit():find(" wait", 1, true), "eating: pale")
	Word(R.marked.held.id, nil, "eating", "", "another food") -- (6 a letter here: too wide)
	local id = R.marked.held.id
	text = Tip(id)
	eq(Count(text, "Waits for the end of the current meal.") + Count(text, "In progress: its buff comes in a moment."), 1, "eating: why, once")
	WOW.state.auras[433] = nil
	Buff(CHILI); Read()
	eq(Lit(), STEW .. " wait", "the chili on: the meal is the player's")
	eq(Count(Tip(STEW), "Eating would remove"), 1, "the chili: why, once")
	Word(STEW, nil, "chili", "chili", "the chili on")
	WOW.state.auras[ns.Catalog.Get(CHILI).b] = nil
	WOW.state.weapon.mh = nil
	WOW.Fire("UNIT_INVENTORY_CHANGED", "player"); Read()
	eq(Lit(), DENSE .. "mh next", "the stone due again")
	for _, row in ipairs(f.rows) do if row.data and row.data.id == DENSE and row.data.entry.slot == "mh" then R.LockHand(row.data) end end
	R.Refresh()
	eq(Lit(), DENSE .. "mh wait", "being applied: pale")
	-- its cast swept over it
	local casting, castAt = UnitCastingInfo, WOW.now
	UnitCastingInfo = function() return "Dense Sharpening Stone", nil, nil, castAt * 1000, (castAt + 3) * 1000 end
	R.UpdateCooldown()
	local function Stone() for _, row in ipairs(f.rows) do if row:IsShown() and row.data and row.data.id == DENSE and row.data.entry.slot == "mh" then return row end end end
	check(Stone().cdStart == castAt and Stone().cdDuration == 3, "its cast")
	UnitCastingInfo = casting
	R.UpdateCooldown()
	check(Stone().cdDuration ~= 3, "its cast over")
	-- the game asks to replace the enchant
	local Next = R.Next
	R.Next = function() return { kind = "confirm", id = DENSE, lock = { entry = Stone().data.entry } } end
	R.Refresh()
	Word(DENSE, "mh", "confirm", "", "the game's question")
	R.Next = Next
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

	-- a meal or a drink, as Forever has them: the aura "Food" (1129) or "Drink", the item's use spell
	-- another one ("Nutritious Food", the catalog's buff). Which one it is, is not known: what waits for its
	-- end is pale, with the word and the sweep of the button
	local FOOD, DRINK, FEDBUFF = 1129, 430, 24799
	WOW.items[STEW] = { name = "Stew", spell = "Nutritious Food", spellID = ns.Catalog.Get(STEW).b }
	local auras, b = WOW.state.auras, R.button
	local function Plain(text) return (text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") end
	local function Text(row) return (Plain((look.compact and row.time or row.right).text)) end
	-- a smaller font takes less room (the mock counts letters only)
	local function Measured(row)
		local size = 14
		row.time.GetFont = function() return "font", size, "OUTLINE" end
		row.time.SetFont = function(_, _, s) size = s end
		row.time.GetStringWidth = function() return #Plain(row.time.text) * size * 0.45 end
		return function() return size end
	end
	Buff(MONGOOSE); Buff(TITANS)
	auras[ns.Catalog.Get(STEW).b], auras[ns.Catalog.Get(CHILI).b] = nil, nil
	for _, kind in ipairs({ { FOOD, "Food", "eating" }, { DRINK, "Drink", "drinking" } }) do
		for _, compact in ipairs({ true, false }) do
			local what = kind[3] .. (compact and ", compact: " or ", list: ")
			look.compact = compact; ns.ConfigUI.LookChanged(); Read()
			eq(Lit(), STEW .. " next", what .. "the food first")
			local size = Measured(RowOf(CHILI))
			local at = WOW.now
			auras[kind[1]] = { expirationTime = at + 30, duration = 30, name = kind[2] }; Read()
			check(ns.Tracker.snapshot.mealId == nil and R.Eating(), what .. "which one is not known")
			local held = R.marked.held.id
			eq(Lit(), held .. " wait", what .. "what waits for its end, pale")
			eq(b.icon.texture, ns.Catalog.Icon(held), what .. "the one the button shows")
			eq(Plain(b.label.text), kind[3], what .. "the button's word")
			local row = RowOf(held)
			if held ~= CHILI then size = Measured(row); T.Highlight(true) end
			eq(Text(row), kind[3], what .. "the same word")
			if compact then check(size() < 14 and size() >= 8 and row.time:GetStringWidth() <= 34, what .. "its letters fit: " .. size()) end
			check(b.cooldown.cd[1] == at and b.cooldown.cd[2] == 10, what .. "the button's sweep")
			check(row.cdStart == at and row.cdDuration == 10 and row.cd:IsShown(), what .. "the same")
			T.Refresh()
			check(Text(row) == kind[3] and row.cdDuration == 10, what .. "drawn again: the same")
			WOW.now = at + 10; T.Tick(); R.UpdateCooldown()
			check(row.cdDuration == nil and Text(row) == kind[3], what .. "10 s: no more sweep, waiting still")
			-- its buff, the meal not over
			auras[FEDBUFF] = { expirationTime = WOW.now + 3600, duration = 3600, name = "Well Fed" }; Read()
			eq(Lit(), CHILI .. " wait", what .. "fed: the chili waits for the end")
			check(RowOf(CHILI).cdDuration == nil and not b.cooldown.cd, what .. "nothing to sweep")
			auras[kind[1]] = nil; Read()
			eq(Lit(), CHILI .. " next", what .. "over: the chili")
			check(Text(RowOf(CHILI)) ~= kind[3], what .. "its word gone")
			if compact then eq(size(), 14, what .. "the time's letters back") end
			auras[FEDBUFF] = nil
		end
	end
	-- an elixir to drink meanwhile: it, as on the button
	auras[ns.Catalog.Get(MONGOOSE).b] = nil
	auras[FOOD] = { expirationTime = WOW.now + 30, duration = 30, name = "Food" }; Read()
	eq(Lit(), MONGOOSE .. " next", "eating: the elixir")
	check(RowOf(MONGOOSE).cdDuration ~= 10, "no wait for it")
	-- cut short
	Buff(MONGOOSE); auras[FOOD] = nil; Read()
	eq(Lit(), STEW .. " next", "cut short: the food again")
	check(RowOf(STEW).cdDuration == nil, "its sweep gone")
	-- just pressed, its aura not read yet
	R.LockMeal(RowOf(STEW).data); R.Refresh()
	check(Lit():find(" wait", 1, true) and RowOf(R.marked.held.id).cdDuration == nil, "just pressed: pale, no sweep yet")
	R.mealLock = nil; R.Refresh()
	-- which food: the one just used. Eaten from the bags (its count there), pressed, or a drink: its own line
	-- counts down to its buff and is swept, the elixir to drink meanwhile lit all the same
	for _, way in ipairs({ "bags", "press", "drink" }) do
		for _, compact in ipairs({ true, false }) do
			local what = way .. (compact and ", compact: " or ", list: ")
			WOW.items[STEW].spell = way == "drink" and "Drink" or "Nutritious Food"
			look.compact = compact; ns.ConfigUI.LookChanged()
			auras[ns.Catalog.Get(MONGOOSE).b], auras[FEDBUFF] = nil, nil
			ns.Tracker.used = nil; WOW.Advance(10); Read()
			local at, key = WOW.now, way == "drink" and DRINK or FOOD
			if way == "press" then R.LockMeal(RowOf(STEW).data) end
			auras[key] = { expirationTime = at + 30, duration = 30, name = way == "drink" and "Drink" or "Food" }; Read()
			if way ~= "press" then
				check(ns.Tracker.snapshot.mealId == nil and RowOf(STEW).cdDuration == nil, what .. "not known yet")
				WOW.state.bags[STEW] = WOW.state.bags[STEW] - 1; WOW.Fire("BAG_UPDATE_DELAYED"); WOW.Advance(1)
			end
			local row = RowOf(STEW)
			eq(ns.Tracker.snapshot.mealId, STEW, what .. "which one is known")
			eq(Lit(), MONGOOSE .. " next", what .. "the elixir lit")
			check(row.cdStart == at and row.cdDuration == 10 and row.cd:IsShown(), what .. "the food's icon swept")
			WOW.now = at + 5; T.Tick()
			eq(Text(row), "5s", what .. "half way")
			T.Refresh()
			check(Text(row) == "5s" and row.cdDuration == 10, what .. "drawn again: the same")
			WOW.now = at + 10; T.Tick()
			eq(Text(row), "0s", what .. "when it should come")
			if way == "press" then -- late
				WOW.now = at + 12.5; T.Tick()
				check(Text(row) ~= "0s" and row.cdDuration == nil, what .. "late: as usual")
			end
			auras[FEDBUFF] = { expirationTime = WOW.now + 3600, duration = 3600, name = "Well Fed" }; Read()
			check(R.Eating() and Text(row):find(compact and "59m" or "59:5", 1, true), what .. "its buff's time, the meal not over: " .. Text(row))
			eq(row.cdDuration, compact and 3600 or nil, what .. "its buff's sweep")
			auras[key] = nil; Read()
		end
	end
	WOW.items[STEW].spell = "Nutritious Food"
	-- a bread, that stew used long ago: not it
	auras[FEDBUFF] = nil; WOW.Advance(10)
	auras[FOOD] = { expirationTime = WOW.now + 30, duration = 30, name = "Food" }; Read()
	check(ns.Tracker.snapshot.mealId == nil and RowOf(STEW).cdDuration == nil, "another food: not its line")
	-- a fight in the middle of it
	ns.Tracker.Used(STEW); Read()
	check(RowOf(STEW).cdDuration == 10, "counting")
	WOW.state.combat = true; WOW.Fire("PLAYER_REGEN_DISABLED")
	check(RowOf(STEW).cdDuration == nil, "a fight: no more")
	WOW.state.combat = false; auras[FOOD] = nil; WOW.Fire("PLAYER_REGEN_ENABLED"); WOW.Advance(1)
	WOW.state.bags[STEW] = 5; WOW.Fire("BAG_UPDATE_DELAYED"); WOW.Advance(1)
	Buff(MONGOOSE)
	Buff(CHILI); Buff(STEW); Read()
	ns.SetShowNext("button"); WOW.Advance(1)
	check(Lit() == "", "the button alone: nothing on the tracker")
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
