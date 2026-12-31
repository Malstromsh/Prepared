-- The tracker hidden in combat (on by default): docked or floating, the rebuff
-- button left where it is (hidden in combat by its container, whatever the
-- option), back once the auras are read again, not while preparing; the
-- migration of the accounts that had it off.
local MONGOOSE, STEW = 13452, 250068

function SETUP()
	-- an account from before: the old default, saved
	ShConsumsDB = { nextId = 1, presets = {}, settings = { betaSeen = true, tipsSeen = true, look = { hideInCombat = false } } }
	GetNumGroupMembers = function() return 2 end
	GetRaidRosterInfo = function(i) local c = ({ "DRUID", "PRIEST" })[i]; if c then return "P" .. i, 0, 1, 60, c, c, "", true, false end end
	UnitIsUnit = function(a, b) return a == "raid1" and b == "player" end
	WOW.state.bags[MONGOOSE], WOW.state.bags[STEW] = 5, 5
end

function RUN()
	login()
	local ns = ShConsums
	local T, P, S = ns.TrackerUI, ns.Presets, WOW.state
	local look, f, frame = ns.Look(), ShConsumsTracker, ShConsumsRebuff

	-- 1. the migration
	check(look.hideInCombat and ns.db.hideInCombatMigrated, "off from before: on")
	look.hideInCombat = false
	ns.InitDB()
	check(not ns.Look().hideInCombat, "once: turned off since, it stays off")
	local saved = ShConsumsDB
	ShConsumsDB = nil; ns.InitDB()
	check(ns.Look().hideInCombat and ns.db.hideInCombatMigrated, "a new install: on")
	ShConsumsDB = saved; ns.InitDB()
	look = ns.Look(); look.hideInCombat = true

	-- a preset with two rebuffs due, the button under the tracker
	local p = P.New("Raid")
	P.AddItem(p, MONGOOSE).want = 5
	P.AddItem(p, STEW).want = 5
	P.Force(p.id)
	f.GetLeft = function() return 500 end
	f.GetTop = function() return 400 end
	ns.settings.rebuffDockList = nil -- docked
	ns.settings.rebuffPosList = { "CENTER", "CENTER", 7, 7 } -- its free place: never there
	local elixir = ns.Catalog.Get(MONGOOSE).b
	local function Buff(id, on) S.auras[id] = on and { expirationTime = GetTime() + 3600, duration = 3600 } or nil end

	-- what is done to the button's frame
	local touched = {}
	for _, k in ipairs({ "SetPoint", "ClearAllPoints", "Show", "Hide", "SetShown", "SetFrameStrata", "SetFrameLevel", "SetParent" }) do
		local fn = frame[k]
		frame[k] = function(...) touched[#touched + 1] = k return fn(...) end
	end
	-- late: combat not locked yet as the event comes, as in the game
	local function Begin(late)
		touched = {}
		if late then S.combat = false else S.combat = true end
		WOW.Fire("PLAYER_REGEN_DISABLED")
		S.combat = true
	end
	local function End() S.combat = false; WOW.Fire("PLAYER_REGEN_ENABLED") end
	local function Line(id) for _, r in ipairs(T.rows) do if r:IsShown() and r.data and r.data.id == id then return r end end end
	local function Same(a, b) return a and b and a[1] == b[1] and a[4] == b[4] and a[5] == b[5] end

	-- right under the tracker, whatever its height now (a line less: higher)
	local function Under() local at = frame.point; return at and at[4] == 500 and at[5] == 400 - f:GetHeight() - 4 end

	-- 2. the tracker (always floating)
	for _, place in ipairs({ "float" }) do
		for _, late in ipairs({ true, false }) do
			local name = place .. (late and ", not locked yet" or "")
			Buff(elixir, false)
			T.Place(); ns.Tracker.Snapshot(); T.Refresh(); WOW.Advance(1)
			check(f:IsVisible() and frame:IsShown(), name .. ": shown before")
			local at = frame.point
			check(at and at[4] == 500, name .. ": the button beside it")
			Begin(late)
			check(not f:IsShown(), name .. ": hidden at once")
			local rows, worked = ns.Tracker.Rows, 0
			ns.Tracker.Rows = function(...) worked = worked + 1 return rows(...) end
			T.Refresh(); T.Place(); T.Tick()
			ns.Tracker.Changed()
			WOW.Fire("BAG_UPDATE_DELAYED"); WOW.Fire("GROUP_ROSTER_UPDATE")
			WOW.Advance(40)
			check(not f:IsShown(), name .. ": hidden all along")
			eq(worked, 0, name .. ": nothing worked out")
			ns.Tracker.Rows = rows
			eq(table.concat(touched, " "), "", name .. ": the button untouched")
			check(frame:IsShown() and Same(frame.point, at), name .. ": where it was")
			-- its end: the elixir drunk in the fight, right from the first draw
			Buff(elixir, true)
			local states = {}
			ns.Tracker.Rows = function(...)
				local out = rows(...)
				for _, d in ipairs(out) do if d.id == MONGOOSE then states[#states + 1] = d.state end end
				return out
			end
			End()
			check(f:IsVisible(), name .. ": back at once")
			eq(states[1], "active", name .. ": read before it is drawn")
			ns.Tracker.Rows = rows
			check(not (look.onlyDue and not Line(STEW)), name .. ": the food still due")
			check(Under() and frame:IsShown(), name .. ": the button under it still")
			WOW.Advance(1)
			check(Under() and frame:IsShown(), name .. ": and after")
		end
	end

	-- the character sheet opened in the fight: nothing changes
	Begin(); CharacterFrame:Show(); WOW.Advance(1)
	check(not f:IsVisible(), "the sheet opened in the fight: no tracker")
	End(); WOW.Advance(1)
	CharacterFrame:Hide(); WOW.Advance(1)
	check(f:IsVisible(), "after it, the sheet closed: there")
	T.Place(); T.Refresh(); WOW.Advance(1)

	-- 3. the auras not readable yet: it waits, the button with it
	local at = frame.point
	local secret = true
	C_Secrets = { ShouldAurasBeSecret = function() return secret end }
	Begin(true); End()
	check(not f:IsShown() and #touched == 0, "restricted: waits")
	secret = false; WOW.Advance(0.5)
	check(f:IsShown() and Same(frame.point, at) and frame:IsShown(), "read: back")
	secret = true
	Begin(); End(); WOW.Advance(0.5)
	check(f:IsShown(), "restricted for long: back all the same")
	Begin(); End(); Begin(); WOW.Advance(2)
	check(not f:IsShown() and T.fighting, "another fight meanwhile: hidden")
	secret = false; End()
	check(f:IsShown(), "back at its end")
	C_Secrets = nil
	-- the character still said in combat as the event comes
	Begin(); WOW.Fire("PLAYER_REGEN_ENABLED"); WOW.Advance(1)
	check(not f:IsShown(), "still in combat: waits")
	S.combat = false; WOW.Advance(0.5)
	check(f:IsShown() and not T.fighting, "out of it: back")

	-- 4. all up at the end: neither the tracker nor the button, seen nowhere else
	look.onlyDue = true
	Begin()
	local rows = ns.Tracker.Rows
	ns.Tracker.Rows = function(...) local out = rows(...); for _, d in ipairs(out) do d.state = "active" end return out end
	local nextOne = ns.Rebuff.Next
	ns.Rebuff.Next = function() return nil, "done" end
	End()
	check(not f:IsShown() and not frame:IsShown(), "all up: both hidden at once")
	ns.Tracker.Rows, ns.Rebuff.Next = rows, nextOne
	T.Refresh(); WOW.Advance(1)
	check(f:IsShown() and frame:IsShown(), "due again: both")

	-- 5. preparing: kept in a fight, started and stopped in one
	P.SetPreparing(p.id); WOW.Advance(1)
	Begin(); WOW.Advance(1)
	check(f:IsShown() and Line(MONGOOSE), "preparing: shown in combat")
	P.SetPreparing(nil); WOW.Advance(1)
	check(not f:IsShown(), "stopped in it: hidden")
	P.SetPreparing(p.id); WOW.Advance(1)
	check(f:IsShown() and Line(MONGOOSE), "started in it: shown")
	P.SetPreparing(nil); End(); WOW.Advance(1)
	check(f:IsShown() and not f.accent:IsShown(), "after it: the usual one")

	-- 6. the option off: shown, without the raid buffs
	local function Raid() for _, r in ipairs(T.rows) do if r:IsShown() and r.data and r.data.raid then return true end end return false end
	S.raid = true; WOW.Fire("GROUP_ROSTER_UPDATE"); WOW.Advance(2)
	check(Raid(), "the raid buffs, out of combat")
	ns.ConfigUI.OpenSettings()
	local box = ns.ConfigUI.options.hideInCombat
	eq(box.label.text, "Hide in combat", "its box")
	ns.ConfigUI.RefreshSettings()
	check(box:IsEnabled() and box:GetChecked(), "ticked")
	box:SetChecked(false); box:Click()
	check(not look.hideInCombat, "unticked")
	ns.ConfigUI.frame:Hide()
	Begin(); WOW.Advance(1)
	check(f:IsShown() and not Raid(), "off: shown, the raid buffs hidden")
	look.hideInCombat = true; T.Refresh()
	check(not f:IsShown(), "ticked in a fight: hidden")
	End(); WOW.Advance(1)
	check(f:IsShown() and Raid(), "its end: all back")

	-- 7. a /reload in a fight
	S.combat = true
	T.OnLogin()
	check(not ShConsumsTracker:IsShown() and T.fighting, "reloaded in a fight: hidden")
	End(); WOW.Advance(1)
	check(ShConsumsTracker:IsShown(), "its end: shown")

	-- 8. the rebuff button in combat: hidden by its container, docked or
	-- floating, the option on or off; a press there sets nothing
	local holder = ShConsumsRebuffHolder
	for _, placement in ipairs({ "below:start", "free" }) do
		for _, hide in ipairs({ true, false }) do
			ns.settings.rebuffDockList, look.hideInCombat = placement, hide
			ns.Rebuff.Place(); T.Refresh(); WOW.Advance(1)
			local what = placement .. (hide and ", Hide in combat" or ", shown in combat")
			check(frame:GetParent() == holder and holder.stateDriver == "[combat] hide; show", what .. ": in the container the game hides in combat")
		end
	end
	ns.settings.rebuffDockList, look.hideInCombat = nil, true
	local button = ShConsumsRebuffButton
	button:SetAttribute("type1", nil)
	S.combat = true
	button.scripts.PreClick(button, "LeftButton", false)
	eq(button:GetAttribute("type1"), nil, "a press in combat: nothing set")
	S.combat = false
	check(not chatContains("error in"), "no error")
end
