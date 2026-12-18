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
	ns.settings.placement, ns.settings.rebuffConfirmWorld = "float", false
	T.Place()
	local p = P.New("Raid")
	for _, id in ipairs(ALL) do P.AddItem(p, id) end
	P.Force(p.id); WOW.Advance(2)
	local b = ShConsumsRebuffButton
	local plans, Plan = 0, R.Plan
	R.Plan = function(...) plans = plans + 1 return Plan(...) end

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
end
