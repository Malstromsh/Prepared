-- A stone or an oil used on a hand: that hand is done from the press on. The
-- game puts the same enchant on again without asking: a press before the new
-- enchant is read must never use a second stone on it.
local SHARP, SOLID, TITANS, MONGOOSE = 12404, 7964, 13510, 13452
local E_SHARP, E_OTHER = 1643, 9999
local SWORD, SWORD2 = 1, 2
local worn = { [16] = SWORD, [17] = SWORD }

function SETUP()
	GetInventoryItemID = function(_, slot) return worn[slot] end
	C_Item.GetItemInfoInstant = function(id) if id <= 2 then return id, nil, nil, nil, nil, 2, 7 end return id end
end

local ns, R, p, b, cast
local MH, OH = "/use item:12404\n/use 16", "/use item:12404\n/use 17"
-- what the game would use at a press (down, then up)
local function Press()
	local used
	for _, down in ipairs({ true, false }) do
		b.scripts.PreClick(b, "LeftButton", down)
		if b:GetAttribute("type1") == "macro" then used = b:GetAttribute("macrotext1") end
		b.scripts.PostClick(b, "LeftButton", down)
	end
	return used
end
local function Event(name, id) WOW.Fire("UNIT_SPELLCAST_" .. name, "player", "guid", ns.Catalog.Get(id or SHARP).b) end
local function Start(id)
	cast = ns.Catalog.Get(id or SHARP).b
	Event("START", id)
end
-- the cast ends; the enchant is not on yet, no event told it
local function Success(id) cast = nil; Event("STOP", id); Event("SUCCEEDED", id) end
local function On(slot, left, enchant) WOW.state.weapon[slot] = { left = (left or 1800) * 1000, id = enchant or E_SHARP } end
local function Read() WOW.Fire("UNIT_INVENTORY_CHANGED", "player"); WOW.Advance(0.3) end
local function Preset(...)
	WOW.state.weapon, WOW.state.auras, WOW.state.bags, cast = {}, {}, {}, nil
	R.handLocks, R.applying = {}, nil
	p = ns.Presets.New("Hands")
	for _, id in ipairs({ ... }) do ns.Presets.AddItem(p, id); WOW.state.bags[id] = 5 end
	ns.Presets.Force(p.id)
	WOW.Fire("BAG_UPDATE_DELAYED"); WOW.Advance(1)
end

function RUN()
	login()
	ns = ShConsums
	R, b = ns.Rebuff, ShConsumsRebuffButton
	ns.settings.rebuffConfirmWorld, ns.settings.placement, ns.Look().onlyDue = false, "float", false
	ns.TrackerUI.Place()
	UnitCastingInfo = function(unit)
		if unit == "player" and cast then return "Cast", "", "", WOW.now * 1000, (WOW.now + 3) * 1000, false, "guid", false, cast end
	end

	-- spammed from the first press to the last stone: one on each hand
	Preset(SHARP)
	eq(Press(), MH, "the main hand")
	eq(Press(), nil, "pressed again before the cast begins: nothing")
	Start(); WOW.Advance(1)
	eq(Press(), nil, "during the cast: nothing")
	Event("FAILED")
	eq(Press(), nil, "another use refused during the cast: still nothing")
	check(b.shown ~= false and R.frame:IsShown() and b.icon.desaturated, "the button stays, greyed")
	Success()
	-- the cast over, no enchant to read: the old window
	eq(Press(), OH, "the cast over, the enchant not there yet: the off hand, not the main one")
	eq(Press(), nil, "and nothing more")
	Start(); Success()
	for _ = 1, 4 do eq(Press(), nil, "both done, none read: nothing on either"); WOW.Advance(0.05) end
	On("mh"); On("oh"); Read()
	eq(Press(), nil, "both read")

	-- the enchant there, its event (0.2 s of reading) still to come: one hand,
	-- no lock (used from the bags, say)
	Preset(SHARP)
	On("mh")
	eq(ns.Tracker.WeaponRec("weapon", "mh"), nil, "not read yet")
	eq(Press(), OH, "read at the press: the main hand has its enchant")
	Preset(SHARP)
	On("mh", 1800); On("oh", 1800)
	WOW.Fire("UNIT_INVENTORY_CHANGED", "player"); WOW.Advance(0.1)
	eq(Press(), nil, "0.1 s after the event: both have theirs")

	-- about to fade: put on again, the old one still read for a while
	Preset(SHARP)
	On("mh", 60); On("oh", 60); Read()
	eq(Press(), MH, "low: the main hand")
	Start(); Success()
	eq(Press(), OH, "still read with a minute left: not used again")
	Start(); Success()
	eq(Press(), nil, "nor the off hand")
	On("mh"); On("oh"); Read()
	check(not R.HandLocked("weapon", "mh") and not R.HandLocked("weapon", "oh"), "read: no lock left")

	-- cut short, or refused: the hand is due again
	Preset(SHARP)
	Press(); Start(); cast = nil; Event("INTERRUPTED")
	eq(Press(), MH, "interrupted: the main hand again")
	Event("FAILED")
	eq(Press(), MH, "refused at once: again")
	Start(); Success()
	WOW.Advance(9)
	eq(Press(), MH, "never seen on the weapon: again after a while")
	-- nothing happened at all, then another weapon in that hand
	Preset(SHARP)
	Press(); WOW.Advance(2)
	eq(Press(), OH, "no cast seen: that hand waits, the other one goes")
	WOW.Advance(2)
	worn[16] = SWORD2
	eq(Press(), MH, "another weapon: due")
	worn[16] = SWORD

	-- the last one: what comes after the hand is offered
	Preset(SHARP, MONGOOSE)
	worn[17] = nil; WOW.Fire("PLAYER_EQUIPMENT_CHANGED", 17); WOW.Advance(1)
	Press(); Start()
	eq(Press(), nil, "an elixir waits for the end of the cast")
	local tip, AddLine = {}, GameTooltip.AddLine
	GameTooltip.AddLine = function(_, t) tip[#tip + 1] = tostring(t) end
	b.scripts.OnEnter(b)
	GameTooltip.AddLine = AddLine
	check(table.concat(tip, "|"):find("end of the cast"), "its tooltip says so")
	Success()
	eq(Press(), "/use [@player] item:" .. MONGOOSE, "then it is used")
	worn[17] = SWORD; WOW.Fire("PLAYER_EQUIPMENT_CHANGED", 17); WOW.Advance(1)

	-- a stone used from the bags: nothing during its cast; another cast: no change
	Preset(SHARP)
	Start()
	eq(Press(), nil, "its cast, not from the button: nothing")
	cast = 3563; WOW.Advance(1)
	eq(Press(), MH, "another spell's cast: not ours")

	-- two stones for the hands: the lock is the hand's, not the stone's
	Preset(SHARP, SOLID)
	WOW.state.bags[SHARP] = 1
	Press(); Start(); Success()
	WOW.state.bags[SHARP] = 0
	eq(Press(), "/use item:" .. SOLID .. "\n/use 17", "the other stone: the off hand")
	Event("START", SOLID); Success(SOLID)
	eq(Press(), nil, "not over the first")

	-- the game asks to replace another enchant: the next press confirms
	Preset(SHARP)
	On("mh", 1800, E_OTHER); Read()
	eq(Press(), MH, "another enchant on the main hand")
	WOW.Advance(3)
	StaticPopup1.which = "REPLACE_ENCHANT"; StaticPopup1:Show()
	local action = R.Next()
	check(not (action and action.kind == "confirm"), "seen too late to be that press's: not confirmed")
	StaticPopup1:Hide()
	R.handLocks, R.applying = {}, nil
	Press(); StaticPopup1:Show(); WOW.Advance(0.6)
	WOW.Advance(5)
	action = R.Next()
	check(action and action.kind == "confirm" and action.id == SHARP, "the press's question: confirmed, however late")
	-- that hand done meanwhile: not confirmed
	On("mh")
	eq(Press(), OH, "its enchant there: the question is left, the off hand next")
	On("mh", 1800, E_OTHER); ns.Tracker.ReadGear()
	R.handLocks, R.applying = {}, nil
	Press(); WOW.Advance(0.6)
	eq(Press(), "/click StaticPopup1Button1", "confirmed")
	StaticPopup1:Hide()
	eq(Press(), nil, "the cast on its way: nothing")
	Start(); Success()
	eq(Press(), OH, "then the off hand")
	-- a question that is not the button's
	R.handLocks, R.applying = {}, nil
	StaticPopup1:Show()
	local a = R.Next()
	check(not (a and a.kind == "confirm"), "the player's own use: never confirmed for them")
	StaticPopup1:Hide()

	-- a line of the tracker: the same locks
	Preset(SHARP)
	ns.TrackerUI.Refresh()
	local function Line(slot)
		for i, row in ipairs(ns.TrackerUI.rows) do
			if row:IsShown() and row.data and row.data.entry and row.data.entry.slot == slot then
				return { index = i, SetAttribute = function(self, k, v) self[k] = v end }
			end
		end
	end
	local mh, oh = Line("mh"), Line("oh")
	ns.RowClicks.PreClick(mh, "LeftButton", false)
	eq(mh.macrotext1, MH, "a click on its line")
	eq(Press(), nil, "the button waits for its cast")
	Start(); Success()
	ns.RowClicks.PreClick(mh, "LeftButton", false)
	eq(mh.type1, nil, "clicked twice: not used again")
	ns.RowClicks.PreClick(oh, "LeftButton", false)
	eq(oh.macrotext1, OH, "the other hand's line works")

	-- a fight: the locks go
	WOW.state.combat = true; WOW.Fire("PLAYER_REGEN_DISABLED")
	WOW.state.combat = false; WOW.Fire("PLAYER_REGEN_ENABLED"); WOW.Advance(1)
	eq(Press(), MH, "after a fight: read afresh")
end
