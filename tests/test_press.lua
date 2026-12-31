-- A press on the rebuff button, or on a line of the tracker: two clicks (down,
-- up), the game acting on one, by its "on key down" option. The state worked out
-- once before the press, always afresh, and once after it.
local RUM, STEW, MONGOOSE, TITANS, DENSE, CHILI = 21151, 250068, 13452, 13510, 12643, 12217
local ALL = { RUM, STEW, MONGOOSE, TITANS, DENSE, CHILI }

function SETUP() for _, id in ipairs(ALL) do WOW.state.bags[id] = 5 end end

function RUN()
	login()
	local ns = ShConsums
	local P, R, T = ns.Presets, ns.Rebuff, ns.TrackerUI
	ns.Look().onlyDue, ns.Look().rebuffPreview = false, true
	ns.settings.rebuffConfirmWorld = false
	T.Place()
	local p = P.New("Raid")
	for _, id in ipairs(ALL) do P.AddItem(p, id) end
	P.Force(p.id); WOW.Advance(2)
	local b = ShConsumsRebuffButton
	local plans, Plan = 0, R.Plan
	R.Plan = function(...) plans = plans + 1 return Plan(...) end

	-- its key: no mouse button held
	WOW.mouseUp = true
	for _, keyDown in ipairs({ false, true }) do
		local label = keyDown and "on key down: " or "on release: "
		GetCVarBool = function() return keyDown end
		R.mealLock, R.lastId = nil, nil
		WOW.Advance(2)
		plans = 0
		-- what the game would use: the macro set when the acting click comes
		local used
		for _, down in ipairs({ true, false }) do
			b.scripts.PreClick(b, "LeftButton", down)
			if b:GetAttribute("type1") == "macro" then
				check(used == nil and down == keyDown, label .. "only the acting click has a macro")
				used = b:GetAttribute("macrotext1")
			end
			b.scripts.PostClick(b, "LeftButton", down)
		end
		eq(used, "/use [@player] item:" .. RUM, label .. "the rum used")
		eq(R.lastId, RUM, label .. "the press noted")
		eq(plans, 1, label .. "one plan before the press")
		check(R.mealLock and R.mealLock.id == RUM, label .. "a rum locks the next drink")
		WOW.Advance(1)
		eq(plans, 2, label .. "one more for the button, the one after and the rest")
	end
	WOW.mouseUp = nil

	-- by the mouse: used on the release over the button, whatever the game's
	-- option (told so), never after a drag
	for _, keyDown in ipairs({ true, false }) do
		local label = keyDown and "mouse, on key down: " or "mouse, on release: "
		GetCVarBool = function() return keyDown end
		R.mealLock, R.lastId = nil, nil
		WOW.Advance(2)
		for _, mouseDownFirst in ipairs({ true, false }) do
			local what = label .. (mouseDownFirst and "" or "its click before OnMouseDown: ")
			if mouseDownFirst then b.scripts.OnMouseDown(b, "LeftButton") end
			b.scripts.PreClick(b, "LeftButton", true)
			if not mouseDownFirst then b.scripts.OnMouseDown(b, "LeftButton") end
			eq(b:GetAttribute("type1"), nil, what .. "pressed: nothing")
			eq(b:GetAttribute("useOnKeyDown"), false, what .. "the game told to act on the release")
			b.scripts.PostClick(b, "LeftButton", true)
			-- dragged: its release uses nothing
			b.scripts.OnDragStart(b); b.scripts.OnDragStop(b)
			WOW.mouseUp = true
			b.scripts.PreClick(b, "LeftButton", false)
			eq(b:GetAttribute("type1"), nil, what .. "dragged: nothing used")
			b.scripts.PostClick(b, "LeftButton", false)
			b.scripts.OnMouseUp(b, "LeftButton")
			WOW.Advance(0.1)
			check(b.mouse == nil and b:GetAttribute("useOnKeyDown") == nil, what .. "the key's again")
			WOW.mouseUp = nil
		end
		-- released over it: used
		b.scripts.OnMouseDown(b, "LeftButton")
		b.scripts.PreClick(b, "LeftButton", true); b.scripts.PostClick(b, "LeftButton", true)
		WOW.mouseUp = true
		b.scripts.PreClick(b, "LeftButton", false)
		eq(b:GetAttribute("type1") and b:GetAttribute("macrotext1"), "/use [@player] item:" .. RUM, label .. "released: used")
		b.scripts.PostClick(b, "LeftButton", false)
		b.scripts.OnMouseUp(b, "LeftButton"); WOW.Advance(0.1)
		WOW.mouseUp = nil
		check(R.lastId == RUM and R.mealLock and R.mealLock.id == RUM, label .. "the press noted")
		-- released elsewhere: the game sends no up click, nothing used
		R.lastId = nil
		b.scripts.OnMouseDown(b, "LeftButton")
		b.scripts.PreClick(b, "LeftButton", true); b.scripts.PostClick(b, "LeftButton", true)
		b.scripts.OnMouseUp(b, "LeftButton"); WOW.Advance(0.1)
		check(R.lastId == nil and b:GetAttribute("type1") == nil, label .. "released elsewhere: nothing")
	end
	R.mealLock = nil
	WOW.mouseUp = true -- the presses below: its key

	-- pressed fast: each press worked out afresh, what is on is never used again
	R.mealLock = nil
	WOW.state.auras[ns.Catalog.Get(RUM).b] = { expirationTime = WOW.now + 900, duration = 900 }
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	GetCVarBool = function() return false end
	local function Press()
		b.scripts.PreClick(b, "LeftButton", true); b.scripts.PostClick(b, "LeftButton", true)
		b.scripts.PreClick(b, "LeftButton", false)
		local macro = b:GetAttribute("type1") and b:GetAttribute("macrotext1")
		b.scripts.PostClick(b, "LeftButton", false)
		return macro
	end
	eq(Press(), "/use item:" .. DENSE .. "\n/use 16", "standing: the stone")
	-- moving cuts its cast short: the hand is due again
	WOW.state.speed = 7
	WOW.Fire("UNIT_SPELLCAST_INTERRUPTED", "player", "guid", ns.Catalog.Get(DENSE).b)
	eq(Press(), "/use [@player] item:" .. MONGOOSE, "moving, no event yet: the elixir")
	WOW.state.speed = 0
	eq(Press(), "/use item:" .. DENSE .. "\n/use 16", "stopped: the stone again")
	WOW.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", ns.Catalog.Get(DENSE).b)
	WOW.state.weapon.mh = { left = 1800000, id = ns.Catalog.Get(DENSE).e }
	WOW.Fire("UNIT_INVENTORY_CHANGED", "player"); WOW.Advance(1)
	eq(Press(), "/use [@player] item:" .. STEW, "then the food")
	for _ = 1, 4 do eq(Press(), "/use [@player] item:" .. MONGOOSE, "spammed: never a second meal, the chili and the flask wait") end
	WOW.state.auras[433] = { expirationTime = WOW.now + 30, duration = 30, name = "Food" }
	WOW.Advance(9) -- the lock over, the aura not told by an event
	eq(Press(), "/use [@player] item:" .. MONGOOSE, "eating: read at the press")
	WOW.state.auras[433] = nil
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)

	-- the plan handed on gives what working it out again does
	local tried = 0
	for _, speed in ipairs({ 0, 7 }) do
		for _, light in ipairs({ false, true }) do
			for mask = 0, 31 do
				WOW.state.speed = speed
				for i, id in ipairs({ RUM, STEW, MONGOOSE, TITANS, CHILI }) do
					local spell = ns.Catalog.Get(id).b
					if spell then WOW.state.auras[spell] = math.floor(mask / 2 ^ (i - 1)) % 2 == 1 and { expirationTime = WOW.now + 3000, duration = 3600 } or nil end
				end
				p.items[1].light, p.items[3].light = true, true
				ns.char.lightMode = light and { [p.id] = true } or nil
				ns.Tracker.Snapshot()
				local action, _, _, _, plan, ownMeal = R.Next()
				local held, again = R.HeldPhases(p, plan, ownMeal) or {}, R.HeldPhases(p) or {}
				local same = plan ~= nil and R.AfterNext(action, plan, ownMeal) == R.AfterNext(action)
				for phase = 1, 6 do same = same and held[phase] == again[phase] end
				if not same then check(false, ("handed on differs: speed %d, light %s, buffs %d"):format(speed, tostring(light), mask)) end
				tried = tried + 1
			end
		end
	end
	eq(tried, 128, "every state compared")
	WOW.state.speed, WOW.state.auras, ns.char.lightMode = 0, {}, nil
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(10)

	-- a line of the tracker: the same, one refresh of the button
	T.Refresh()
	local index
	for i, row in ipairs(T.rows) do if row:IsShown() and row.data and row.data.id == STEW then index = i end end
	local line = { index = index, SetAttribute = function(self, k, v) self[k] = v end }
	R.mealLock = nil
	plans = 0
	ns.RowClicks.PreClick(line, "LeftButton", true); ns.RowClicks.PostClick(line, "LeftButton", true)
	check(R.mealLock == nil, "a line: the click the game leaves locks nothing")
	ns.RowClicks.PreClick(line, "LeftButton", false)
	eq(line.macrotext1, "/use [@player] item:" .. STEW, "a line: its food")
	ns.RowClicks.PostClick(line, "LeftButton", false)
	check(R.mealLock and R.mealLock.id == STEW, "a line: the food locked")
	WOW.Advance(1)
	eq(plans, 1, "a line: the button refreshed once")

	-- used when released, never when pressed, whatever the game's option
	p = P.New("Elixir"); P.AddItem(p, MONGOOSE); P.Force(p.id); WOW.Advance(1)
	ns.settings.trackerLocked = false
	T.Refresh()
	local f, rect = T.frame, R.ScreenRect
	R.ScreenRect = function(r) return 100, 500, r:GetWidth(), r:GetHeight() end
	ns.RowClicks.Update()
	local real
	for i, row in ipairs(T.rows) do if row:IsShown() and row.data and row.data.id == MONGOOSE then real = ns.RowClicks.buttons[i] end end
	check(real and real:IsShown(), "its use button")
	eq(real:GetAttribute("useOnKeyDown"), false, "the game told so")
	for _, keyDown in ipairs({ true, false }) do
		GetCVarBool = function() return keyDown end
		real:SetAttribute("type1", "macro") -- left by the press before
		real.scripts.PreClick(real, "LeftButton", true)
		eq(real:GetAttribute("type1"), nil, "pressed: nothing")
		real.scripts.PostClick(real, "LeftButton", true)
		real.scripts.PreClick(real, "LeftButton", false)
		eq(real:GetAttribute("type1"), "macro", "released: used")
		real.scripts.PostClick(real, "LeftButton", false)
	end

	-- dragged by a line: the tracker moves, nothing used
	local clicks, saved = ns.RowClicks.frame, 0
	local save = T.SavePosition
	T.SavePosition = function(...) saved = saved + 1; return save(...) end
	real.scripts.PreClick(real, "LeftButton", true)
	real.scripts.OnDragStart(real)
	check(f.dragging, "the list dragged")
	check(clicks:IsShown() and clicks.alpha == 0, "the buttons unseen, not hidden")
	ns.RowClicks.Update()
	check(clicks:IsShown() and clicks.alpha == 0, "a redraw meanwhile: the same")
	real.scripts.OnDragStop(real)
	check(not f.dragging and saved == 1 and clicks.alpha == 1 and clicks:IsShown(), "dropped")
	real.scripts.PreClick(real, "LeftButton", false)
	eq(real:GetAttribute("type1"), nil, "its release uses nothing")
	-- a fight in the middle of it: hidden by the game, the drag ends
	real.scripts.OnDragStart(real)
	WOW.state.combat = true
	clicks.scripts.OnHide(clicks)
	check(not f.dragging and saved == 2 and not ns.RowClicks.dragging and clicks.alpha == 1, "a fight: dropped")
	WOW.state.combat = false
	T.Refresh()
	-- locked: not moved, nothing used
	ns.settings.trackerLocked = true
	real.scripts.PreClick(real, "LeftButton", true)
	real.scripts.OnDragStart(real); real.scripts.OnDragStop(real)
	check(not f.dragging and saved == 2 and clicks.alpha == 1, "locked: stays")
	real.scripts.PreClick(real, "LeftButton", false)
	eq(real:GetAttribute("type1"), nil, "locked, dragged: nothing used")
	T.SavePosition = save
	real.scripts.PreClick(real, "LeftButton", true)
	real.scripts.PreClick(real, "LeftButton", false)
	eq(real:GetAttribute("type1"), "macro", "the next press: used")
	R.ScreenRect = rect
end
