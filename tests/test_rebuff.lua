-- The one-button rebuff: order, bags, meal, weapon confirmation, combat.
local DENSE, STEW, MONGOOSE, TITANS, RUM, SCROLL = 12643, 250068, 13452, 13510, 21151, 10310

function SETUP()
	for _, id in ipairs({ DENSE, STEW, MONGOOSE, RUM, SCROLL }) do WOW.state.bags[id] = 5 end
	SetBinding("F", "CLICK ShConsumsRebuffButton:LeftButton") -- Key only needs a key
end

local function nextId()
	local a, why = ShConsums.Rebuff.Next()
	return a and a.id, why, a
end

function RUN()
	login()
	ShConsums.Look().onlyDue = false -- every line (the default shows only what needs a refresh)
	local ns = ShConsums
	ns.settings.rebuffDockList = "free" -- this test starts with the button free
	ns.settings.rebuffLocked = true -- and locked: shown only with something to press
	ns.settings.rebuffConfirmWorld = false -- the asking outside instances: tested at the end
	ns.TrackerUI.Place(); ns.Rebuff.Place()
	local p = ns.Presets.New("Raid")
	for _, id in ipairs({ MONGOOSE, RUM, STEW, TITANS, DENSE, SCROLL }) do ns.Presets.AddItem(p, id).manual = nil end -- the flask left to the button
	ns.Presets.Changed()
	local b = ShConsumsRebuffButton
	local frame = ShConsumsRebuff
	check(b ~= nil and frame:GetParent().stateDriver == "[combat] hide; show", "hidden in combat by the game (its parent's visibility)")
	WOW.Advance(1)
	check(frame:IsShown(), "shown: something is due")
	-- preparing (shopping): nothing to drink by mistake
	ns.Presets.SetPreparing(p.id)
	WOW.Advance(1)
	local _, why0 = nextId()
	check(not frame:IsShown() and why0 == "preparing", "preparing: hidden, nothing to use")
	ns.Presets.SetPreparing(nil)
	WOW.Advance(1)
	check(frame:IsShown(), "back once preparing stops")

	-- 1. the instant buffs that would cancel a meal: rum, scroll
	local id, why, a = nextId()
	eq(id, RUM, "rum first")
	eq(a.macro, "/use [@player] item:21151", "used on self")
	WOW.state.auras[25804] = { expirationTime = WOW.now + 900, duration = 900 }
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	eq(nextId(), SCROLL, "then the scroll")
	WOW.state.auras[ns.Catalog.Get(SCROLL).b] = { expirationTime = WOW.now + 1800 }
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)

	-- moving (back to the boss after a wipe): the stone and the food wait
	WOW.state.speed = 7
	eq(nextId(), MONGOOSE, "moving: the elixir before the stone and the food")
	WOW.state.auras[ns.Catalog.Get(MONGOOSE).b] = { expirationTime = WOW.now + 3600, duration = 3600 }
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	local _, whyMoving, held = ns.Rebuff.Next()
	check(whyMoving == "moving" and held and held.id == DENSE, "moving: the stone waits for a stop")
	WOW.Fire("PLAYER_STARTED_MOVING"); WOW.Advance(1)
	check(frame:IsShown() and b.label.text:find("stop"), "shown greyed, waiting for a stop")
	b.scripts.PreClick(b)
	eq(b:GetAttribute("type1"), nil, "a press on the move uses nothing")
	WOW.state.speed = 0
	WOW.state.auras[ns.Catalog.Get(MONGOOSE).b] = nil
	WOW.Fire("UNIT_AURA", "player"); WOW.Fire("PLAYER_STOPPED_MOVING"); WOW.Advance(1)

	-- 2. the weightstone, standing
	id, _, a = nextId()
	eq(id, DENSE, "then the weapon")
	eq(a.macro, "/use item:12643\n/use 16", "applied to the main hand")
	b.scripts.PreClick(b)
	eq(b:GetAttribute("macrotext1"), a.macro, "macro set before the press")
	eq(b:GetAttribute("type1"), "macro", "left button uses it")
	b.scripts.PostClick(b)

	-- the game asks to replace the old enchant: the next press confirms
	StaticPopup2.which = "REPLACE_ENCHANT"; StaticPopup2:Show()
	id, _, a = nextId()
	check(a.kind == "confirm" and a.macro == "/click StaticPopup2Button1", "confirm the replacement")
	StaticPopup2:Hide()

	-- the stone being applied: its cast on the icon
	UnitCastingInfo = function(unit)
		if unit == "player" then return "Sharpen Blade", "", "", WOW.now * 1000, (WOW.now + 3) * 1000 end
	end
	WOW.Fire("UNIT_SPELLCAST_START", "player")
	check(b.cooldown.cd and b.cooldown.cd[2] == 3, "cast swipe on the icon")
	UnitCastingInfo = function() return nil end
	WOW.Fire("UNIT_SPELLCAST_STOP", "player")
	check(not b.cooldown.cd, "cast over: no swipe")
	UnitCastingInfo = nil

	-- 3. the food once the stone is on
	WOW.state.weapon.mh = { left = 1800 * 1000, id = 1703 }
	WOW.Fire("UNIT_INVENTORY_CHANGED", "player"); WOW.Advance(1)
	id, _, a = nextId()
	eq(id, STEW, "then the food")
	b.scripts.PreClick(b); b.scripts.PostClick(b)
	check(ns.Rebuff.Eating(), "pressed: eating on its way")
	WOW.Advance(9)
	check(not ns.Rebuff.Eating(), "no eating aura: not eating (moved, interrupted)")
	eq(nextId(), STEW, "the food again")
	WOW.state.auras[433] = { expirationTime = WOW.now + 30, name = "Food" } -- the eating aura
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	check(ns.Rebuff.Eating(), "eating aura: eating")

	-- 4. while eating: the elixir
	eq(nextId(), MONGOOSE, "elixir while eating")
	WOW.state.auras[17538] = { expirationTime = WOW.now + 3600 }
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	id, why = nextId()
	check(id == nil and why == "eating", "waiting for the meal: " .. tostring(why))
	check(frame:IsShown() and b.label.text:find("eating"), "shown while eating")
	-- the swipe runs from the meal's start until Well Fed comes
	WOW.state.auras[433].duration = 30
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	local mealStart = WOW.state.auras[433].expirationTime - 30
	check(b.cooldown.cd and b.cooldown.cd[1] == mealStart and b.cooldown.cd[2] == 10, "meal swipe until Well Fed")
	-- an earlier Well Fed close to its end (why this meal): still waiting
	WOW.state.auras[24799] = { expirationTime = WOW.now + 120, duration = 3600, name = "Well Fed" }
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	check(b.cooldown.cd and b.cooldown.cd[2] == 10, "an old Well Fed does not stop the wait")
	-- this meal's Well Fed: no more waiting, even a little early
	WOW.state.auras[24799] = { expirationTime = WOW.now + 3600, duration = 3600, name = "Well Fed" }
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	check(not b.cooldown.cd, "this meal's Well Fed: no swipe")
	WOW.state.auras[24799] = nil
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	WOW.Advance(11); ns.Rebuff.UpdateCooldown()
	check(not b.cooldown.cd, "no swipe once Well Fed is due")

	-- a rum due during the meal waits for its end
	WOW.state.auras[25804] = nil
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	id, why = nextId()
	check(id == nil and why == "eating", "rum not offered while eating")
	WOW.state.auras[1248398] = { expirationTime = WOW.now + 3600 }
	WOW.state.auras[433] = nil
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	eq(nextId(), RUM, "rum after the meal")
	WOW.state.auras[25804] = { expirationTime = WOW.now + 900, duration = 900 }
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	id, why = nextId()
	check(id == nil and why == "missing in bags", "the flask is not in the bags: " .. tostring(why))
	check(not frame:IsShown(), "nothing to press: hidden")

	-- a stronger priest buff covers the stamina scroll
	local STAM = 10307 -- Scroll of Stamina IV, +16
	WOW.state.bags[STAM] = 3
	local e = ns.Presets.AddItem(p, STAM)
	WOW.state.auras[10938] = { expirationTime = WOW.now + 1800, duration = 1800 } -- Fortitude 70
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	local stamRow
	for _, r in ipairs(ns.Tracker.Rows(p)) do if r.id == STAM then stamRow = r end end
	check(stamRow.state == "active" and stamRow.coveredBy, "covered by Fortitude")
	check(nextId() ~= STAM, "scroll not offered under Fortitude")
	WOW.state.auras[10938] = nil
	WOW.state.auras[1243] = { expirationTime = WOW.now + 1800, duration = 1800 } -- Fortitude rank 1, +4
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	eq(nextId(), STAM, "a weaker Fortitude does not cover it")
	-- the game refuses it anyway: skipped for a while
	b.scripts.PreClick(b); b.scripts.PostClick(b)
	WOW.Fire("UI_ERROR_MESSAGE", 50, "A more powerful spell is already active")
	WOW.Advance(1)
	check(nextId() ~= STAM, "refused scroll skipped")
	WOW.Advance(601)
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	WOW.state.auras[1243] = nil
	ns.Presets.RemoveItem(p, #p.items)
	WOW.Advance(1)


	-- a buff close to its end is due again
	WOW.state.auras[17538] = { expirationTime = WOW.now + 120 }
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	eq(nextId(), MONGOOSE, "elixir under 5 minutes")
	check(frame:IsShown(), "shown again")
	-- measuring: a press writes what it set off
	ns.Commands.Run("measure")
	check(ns.Rebuff.measuring, "measure on")
	local before = #WOW.chat
	b.scripts.PreClick(b); b.scripts.PostClick(b)
	WOW.cooldowns = { [MONGOOSE] = { WOW.now, 120 } }
	WOW.Advance(0.5)
	local line = WOW.chat[#WOW.chat] or ""
	check(#WOW.chat > before and line:find("measure") and line:find("own cd 120s"), "measure line: " .. line)
	ns.Commands.Run("measure")
	check(not ns.Rebuff.measuring, "measure off")
	WOW.cooldowns = nil
	-- the elixir cooldown shows on the icon
	WOW.cooldowns = { [MONGOOSE] = { WOW.now, 3 } }
	WOW.Fire("BAG_UPDATE_COOLDOWN"); WOW.Advance(0.5)
	check(b.cooldown and b.cooldown.cd and b.cooldown.cd[2] == 3, "cooldown on the button")
	WOW.cooldowns = nil

	-- never in combat
	WOW.state.combat = true
	id, why = nextId()
	check(id == nil and why == "combat", "nothing in combat")
	b:SetAttribute("macrotext1", "unchanged")
	b.scripts.PreClick(b)
	eq(b:GetAttribute("macrotext1"), "unchanged", "attributes untouched in combat")
	WOW.state.combat = false

	-- an item turned off is skipped
	p.items[1].off = true
	ns.Presets.Changed(); WOW.Advance(1)
	id, why = nextId()
	check(id ~= MONGOOSE, "turned off: skipped")

	p.items[1].off = nil -- the elixir is due again
	ns.Presets.Changed(); WOW.Advance(1)
	-- a right-click on it: its settings; turning it off there, /cons button brings it back
	local button = ShConsumsRebuffButton
	local function Menu() button.scripts.PostClick(button, "RightButton", false) end
	button.scripts.PreClick(button, "RightButton", true)
	eq(button:GetAttribute("type1"), nil, "a right-click uses nothing")
	button.scripts.PostClick(button, "RightButton", true)
	WOW.lastMenu = nil
	Menu()
	for _, text in ipairs({ "Dock to tracker", "Lock rebuff button", "Show upcoming", "40 px", "Settings" }) do
		check(WOW.MenuEntry(text), "in its menu: " .. text)
	end
	check(not WOW.MenuEntry("Show next consumable"), "what shows the next one: in Settings only")
	WOW.MenuClick("56 px")
	eq(ns.Look().rebuffSize, 56, "its size from the cog")
	ns.Look().rebuffSize = 40; ns.Rebuff.ApplyLook()
	ns.SetShowNext("tracker")
	check(not frame:IsShown() and ns.ButtonHidden(), "turned off (Key only)")
	ns.Commands.Run("button")
	check(not ns.ButtonHidden() and frame:IsShown(), "/cons button brings it back")
	-- floating, unlocked: the button itself dragged (no overlay), dropped far
	-- from the tracker: where it is; its right-click still the menu
	check(frame.mover == nil, "no overlay")
	ns.Rebuff.SetLocked(false)
	frame.GetLeft, frame.GetTop = function() return 1200 end, function() return 300 end
	WOW.cursorX, WOW.cursorY = 1220, 280
	button.scripts.OnDragStart(button); button.scripts.OnDragStop(button)
	local free = ns.settings.rebuffPosList
	check(free and free[3] == 1200 and free[4] == 300 and ns.settings.rebuffDockList == "free", "dragged, dropped far: floating there")
	frame.GetLeft, frame.GetTop = nil, nil
	button.scripts.OnMouseUp(button, "LeftButton"); WOW.Advance(0.1)
	WOW.lastMenu = nil
	Menu()
	check(WOW.MenuEntry("Lock rebuff button"), "its right-click: the menu")
	-- unlocked, nothing to press: shown all the same, to be moved
	local next = ns.Rebuff.Next
	ns.Rebuff.Next = function() return nil end
	ns.Rebuff.Refresh()
	check(frame:IsShown(), "unlocked: shown to be moved")
	ns.Rebuff.SetLocked(true)
	check(not frame:IsShown(), "locked: hidden with nothing to press")
	ns.Rebuff.Next = next
	ns.Rebuff.Refresh()
	-- locked, floating: a drag on the button moves nothing and uses nothing
	local pos = ns.settings.rebuffPosList
	button.scripts.OnMouseDown(button, "LeftButton")
	button.scripts.PreClick(button, "LeftButton", true)
	button.scripts.OnDragStart(button); button.scripts.OnDragStop(button)
	button.scripts.PreClick(button, "LeftButton", false)
	check(button:GetAttribute("type1") == nil and ns.settings.rebuffPosList == pos and not frame.moving, "locked, dragged: nothing used, nothing moved")
	button.scripts.PostClick(button, "LeftButton", false)
	button.scripts.OnMouseUp(button, "LeftButton"); WOW.Advance(0.1)
	ns.Commands.Run("reset")
	check(ns.settings.rebuffPosList == nil and ns.Rebuff.Docked(), "/cons reset: docked again")

	-- under the tracker: shown with it
	ns.settings.rebuffDockList = nil
	ShConsumsTracker.GetLeft = function() return 500 end
	ShConsumsTracker.GetBottom = function() return 300 end
	ShConsumsTracker:Hide(); ns.Rebuff.Refresh()
	check(not frame:IsShown(), "tracker hidden: no button")
	ShConsumsTracker:Show(); WOW.Advance(0.5); ns.Rebuff.Refresh()
	check(frame:IsShown(), "tracker shown: button too")
	-- the character sheet has no say in it any more
	ns.TrackerUI.Place()
	CharacterFrame:Hide(); ns.Rebuff.Refresh()
	check(frame:IsShown() and ShConsumsTracker:GetParent() == UIParent, "button shown without the sheet")
	-- dragging the tracker: the button follows every frame
	local tr = ShConsumsTracker
	local placed = 0
	local place = ns.Rebuff.Place
	ns.Rebuff.Place = function() placed = placed + 1 end
	tr.scripts.OnDragStart(tr)
	tr.scripts.OnUpdate(tr, 0.016); tr.scripts.OnUpdate(tr, 0.016)
	check(placed >= 2, "placed while dragging")
	tr.scripts.OnDragStop(tr)
	ns.Rebuff.Place = place
	-- docked, unlocked: a drag on the button moves it, never the tracker
	ns.settings.trackerLocked = false
	ns.Rebuff.SetLocked(false)
	button.scripts.OnMouseDown(button, "LeftButton")
	button.scripts.OnDragStart(button)
	check(not tr.dragging and frame.moving, "docked: the button dragged, not the tracker")
	button.scripts.OnDragStop(button)
	check(not frame.moving, "dropped")
	button.scripts.PreClick(button, "LeftButton", false)
	eq(button:GetAttribute("type1"), nil, "its release uses nothing")
	button.scripts.OnMouseUp(button, "LeftButton"); WOW.Advance(0.1)
	ns.Rebuff.SetLocked(true)
	ns.settings.rebuffDockList = "free"

	-- /sc alias
	eq(SLASH_SHCONSUMS3, "/cons", "/cons still works")

	-- clicking a tracker line uses its item
	ns.TrackerUI.Refresh()
	for i, row in ipairs(ns.TrackerUI.rows) do
		row.GetLeft = function() return 600 end
		row.GetTop = function() return 500 - i * 18 end
		row.GetWidth = function() return 200 end
		row.GetHeight = function() return 18 end
	end
	ns.RowClicks.Update()
	local clicks = ShConsumsRowClicks
	check(clicks:IsShown() and clicks:GetParent().stateDriver == "[combat] hide; show", "line buttons over the tracker, hidden in combat")
	local rb = ns.RowClicks.buttons[2] -- the first line, under the Consumables header
	check(rb and rb:IsShown(), "a button on the first line")
	rb.scripts.PreClick(rb)
	eq(rb:GetAttribute("macrotext1"), "/use [@player] item:" .. MONGOOSE, "first line: the elixir")
	local weaponLine
	for i, row in ipairs(ns.TrackerUI.rows) do if row.data and row.data.id == DENSE then weaponLine = i end end
	local wb = ns.RowClicks.buttons[weaponLine]
	wb.scripts.PreClick(wb)
	eq(wb:GetAttribute("macrotext1"), "/use item:12643\n/use 16", "weapon line: on the main hand")
	ShConsumsTracker:Hide()
	ns.RowClicks.Update()
	check(not clicks:IsShown(), "no tracker, no line buttons")
	ShConsumsTracker:Show()

	-- option: hide the button
	ns.SetShowNext("tracker")
	check(not frame:IsShown(), "hidden by the option")
	-- the tracker hidden on this character: docked, the button hides with it
	-- and comes back with it; floating, it stays
	ns.TrackerUI.Place()
	ns.SetShowNext("button")
	ns.settings.rebuffDockList = nil
	ns.Rebuff.Place(); ns.Rebuff.Refresh()
	check(frame:IsShown() and ShConsumsTracker:IsShown(), "docked, shown with the tracker")
	ns.SetHidden(true)
	check(not frame:IsShown() and not ShConsumsTracker:IsShown(), "the tracker hidden: the docked button too")
	ns.ConfigUI.Show(); ns.ConfigUI.SelectPage(ns.ConfigUI.PAGE_SETTINGS); ns.Rebuff.Refresh()
	check(not frame:IsShown(), "the Settings tab open: still hidden")
	check(ns.ConfigUI.options.rebuffPreview.box.alpha == 0.35, "its preview dimmed")
	ns.ConfigUI.frame:Hide()
	ns.SetHidden(false)
	local pt = frame.point
	check(frame:IsShown() and pt and pt[2] == UIParent, "the tracker back: the button back, placed beside it")
	ns.settings.rebuffDockList = "free"
	ns.SetHidden(true)
	check(frame:IsShown() and not ShConsumsTracker:IsShown(), "floating: shown without the tracker")
	ns.SetHidden(false)
	ns.settings.rebuffDockList = nil
	ns.settings.rebuffTrackerRect = { 300, 500, 214, 120 }
	ns.InitDB()
	eq(ns.settings.rebuffTrackerRect, nil, "the hidden tracker's old place forgotten")
	-- older versions: hidden for every character
	ns.char.showNext = nil
	ns.settings.rebuffShown = false
	ns.InitDB()
	check(ns.ButtonHidden() and ns.settings.rebuffShown == nil, "the account-wide setting taken over")
	-- the button hidden and the tracker's highlight, once two settings: all the
	-- characters at once
	local function Migrated(old, lit)
		ns.char.showNext = nil
		for k, v in pairs(old) do ns.char[k] = v end
		ns.db.chars["Other-Realm"] = { buttonHidden = true }
		ns.settings.look.highlightNext = lit
		ns.InitDB()
		check(ns.char.buttonHidden == nil and ns.char.hidden == nil and ns.Look().highlightNext == nil, "the old settings gone")
		eq(ns.db.chars["Other-Realm"].showNext, "tracker", "another character")
		ns.db.chars["Other-Realm"] = nil
		return ns.ShowNext()
	end
	eq(Migrated({ buttonHidden = true }, false), "tracker", "hidden")
	eq(Migrated({ buttonHidden = true }, true), "tracker", "hidden, highlighted")
	eq(Migrated({}, true), "both", "shown, highlighted")
	eq(Migrated({}, false), "button", "shown")
	eq(Migrated({ hidden = true }, true), "tracker", "both hidden, the oldest form")
	check(ns.TrackerHidden(), "its tracker too")
	ns.InitDB()
	eq(ns.ShowNext(), "tracker", "once")

	-- the commands: back to what there was
	local Run = ns.Commands.Run
	for _, mode in ipairs({ "button", "tracker", "both" }) do
		ns.SetHidden(false); ns.SetShowNext(mode)
		Run("hide"); check(ns.TrackerHidden() and ns.ButtonHidden(), "/prep hide from " .. mode)
		Run("hide"); Run("show")
		check(not ns.TrackerHidden() and ns.ShowNext() == mode, "/prep show: " .. mode .. " again")
		Run("button"); Run("button")
		eq(ns.ShowNext(), mode, "/prep button, twice: " .. mode)
	end
	ns.char.showNext, ns.char.showNextLast = "tracker", nil
	Run("button"); eq(ns.ShowNext(), "both", "never had the button: both")

	-- outside an instance: the first press asks, the second uses, then a
	-- minute without asking; in an instance, or with the setting off: never
	ns.SetShowNext("button")
	ns.settings.rebuffConfirmWorld = true
	for _, id in ipairs({ MONGOOSE, RUM, STEW, TITANS, DENSE, SCROLL }) do WOW.state.bags[id] = 5 end
	WOW.state.auras = {}
	ns.Rebuff.handLocks, ns.Rebuff.applying = {}, nil -- the stone clicked above, forgotten
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	local due = ns.Rebuff.Next()
	check(due and due.kind == "use", "something to use")
	-- a press of its key: down then up, the game acting on the up (by default)
	WOW.mouseUp = true
	b.scripts.PreClick(b, "LeftButton", true)
	b.scripts.PreClick(b, "LeftButton", false)
	check(b:GetAttribute("type1") == nil and ns.Rebuff.Asking(), "first press outside: asks, uses nothing")
	b.scripts.PreClick(b, "LeftButton", true)
	check(ns.Rebuff.Asking(), "the next press's down does not answer it")
	local note = ns.Rebuff.callout
	check(note and note:IsShown() and note.text.text:find("again"), "the note beside the button")
	check(b.askGlow and b.askGlow:IsShown(), "the button lit")
	-- one sentence from the question to the answer: the wait is a bar that fills
	local sentence = note.text.text
	local function Label() return b.label.text or "" end
	check(sentence:find("Press again to use", 1, true) and note.bar:IsShown() and note.scripts.OnUpdate, "waiting: the bar, filled by an animation")
	check(Label():find("again?", 1, true) and Label():find("999999", 1, true), "the button: again?, greyed while it waits")
	check(note.bar.colorTexture[1] == 1 and note.bar.colorTexture[2] == 0.6, "waiting: the bar orange")
	check(b.askGlow.vertexColor[1] == 0.5, "waiting: the light grey")
	local start = note.bar.width
	WOW.now = WOW.now + 0.75; note.scripts.OnUpdate(note)
	check(note.bar.width > start and note.bar.width < 220, "half the wait: half filled")
	WOW.now = WOW.now - 0.75; note.scripts.OnUpdate(note) -- back to the press
	-- a key spammed: each press too soon starts the wait again
	for _ = 1, 5 do
		WOW.Advance(1)
		b.scripts.PreClick(b)
		check(b:GetAttribute("type1") == nil, "spammed: nothing used")
		eq(note.text.text, sentence, "spammed: the same sentence")
		check(note.bar:IsShown() and note.bar.width < 20, "spammed: the bar from the start again")
	end
	check(ns.Rebuff.Waiting(), "still waiting while spammed")
	WOW.Advance(2)
	check(ns.Rebuff.Asking() and not ns.Rebuff.Waiting(), "a pause: ready")
	eq(note.text.text, sentence, "ready: still the same sentence")
	check(note.bar:IsShown() and note.bar.width == 220 and not note.scripts.OnUpdate, "ready: the bar full, no animation left")
	check(note.bar.colorTexture[1] == 0.2 and note.bar.colorTexture[2] == 0.85, "ready: the bar green")
	check(b.askGlow.vertexColor[1] == 1, "ready: the light orange")
	check(Label():find("again?", 1, true) and Label():find("ff9933", 1, true), "the button: again?, lit")
	b.scripts.PreClick(b)
	eq(b:GetAttribute("type1"), "macro", "second press after a pause: used")
	check(not note:IsShown() and not b.askGlow:IsShown(), "used: the note and the light gone")
	-- its X: the question dropped
	ns.Rebuff.trustedUntil = nil
	b.scripts.PreClick(b)
	check(note:IsShown(), "asked again")
	note.close.scripts.OnClick(note.close)
	check(not ns.Rebuff.Asking() and not note:IsShown(), "its X: no more asking")
	-- why, in general words, and a link to the setting, lit there
	check(note.hint.text:find("consumable", 1, true) and not note.hint.text:find("flask", 1, true), "the hint: any consumable")
	b.scripts.PreClick(b)
	check(note:IsShown() and note.off:IsShown() and note.off:GetWidth() > 0, "the link to the setting")
	note.off.scripts.OnClick(note.off)
	check(not ns.Rebuff.Asking() and not note:IsShown(), "the link: no more asking")
	local o = ns.ConfigUI.options
	check(ns.ConfigUI.frame and ns.ConfigUI.frame:IsShown(), "the link: the window open")
	check(o.glow and o.glow:IsShown(), "the link: the option lit")
	local pts = o.glow.points or {}
	check(pts.TOPLEFT and pts.TOPLEFT[2] == o.rebuffConfirm and pts.RIGHT and pts.RIGHT[2] == o.rebuffConfirm.label,
		"the link: on the box of the setting and its label")
	ns.ConfigUI.frame:Hide()
	ns.Rebuff.trustedUntil = GetTime() + 60
	b.scripts.PreClick(b)
	eq(b:GetAttribute("type1"), "macro", "then no asking for a while")
	WOW.Advance(61)
	b.scripts.PreClick(b)
	check(b:GetAttribute("type1") == nil, "a minute later: asks again")
	WOW.Advance(11)
	check(not ns.Rebuff.Asking(), "the question goes after 10 s")
	ns.Context.instance = "raid"
	b.scripts.PreClick(b)
	eq(b:GetAttribute("type1"), "macro", "in an instance: no asking")
	ns.Context.instance = "world"
	ns.settings.rebuffConfirmWorld = false
	b.scripts.PreClick(b)
	eq(b:GetAttribute("type1"), "macro", "setting off: no asking")

	-- once the game has acted, no macro is left: the key pressed in a fight
	-- would use the last one again
	b.scripts.PostClick(b, "LeftButton", true)
	eq(b:GetAttribute("type1"), "macro", "the click the game leaves clears nothing")
	b.scripts.PostClick(b, "LeftButton", false)
	check(b:GetAttribute("type1") == nil and b:GetAttribute("macrotext1") == nil, "used: the macro gone")
	ns.Rebuff.mealLock = nil
	WOW.state.combat = true
	b:SetAttribute("macrotext1", "unchanged")
	b.scripts.PreClick(b, "LeftButton", false); b.scripts.PostClick(b, "LeftButton", false)
	eq(b:GetAttribute("macrotext1"), "unchanged", "in combat: nothing touched")
	WOW.state.combat = false

	-- the button hidden, its key pressed: the note all the same
	ns.settings.rebuffConfirmWorld, ns.Rebuff.trustedUntil = true, nil
	ns.SetHidden(false); ns.SetShowNext("tracker"); WOW.Advance(1)
	check(not b:IsVisible() and ShConsumsTracker:IsVisible(), "the button hidden, the tracker shown")
	b.scripts.PreClick(b, "LeftButton", false); b.scripts.PostClick(b, "LeftButton", false)
	check(ns.Rebuff.Asking() and note:IsVisible(), "button hidden: the note shows")
	eq(note.point[2], ShConsumsTracker, "beside the tracker")
	eq(note:GetParent(), ShConsumsRebuffHolder, "hidden in combat by its parent")
	WOW.Advance(2)
	b.scripts.PreClick(b, "LeftButton", false)
	check(b:GetAttribute("type1") == "macro" and not note:IsShown(), "the second press uses it")
	b.scripts.PostClick(b, "LeftButton", false)
	ns.Rebuff.trustedUntil, ns.Rebuff.mealLock = nil, nil
	ns.SetAllHidden(true); WOW.Advance(1)
	b.scripts.PreClick(b, "LeftButton", false)
	check(note:IsVisible() and note.point[2] == b, "both hidden: where the button would be")

	-- a click on a line of the tracker asks too, its own question
	local R, T = ns.Rebuff, ns.TrackerUI
	R.StopAsking()
	ns.SetHidden(false); ns.SetShowNext("button")
	local q = ns.Presets.New("Lines")
	ns.Presets.AddItem(q, MONGOOSE); ns.Presets.AddItem(q, TITANS)
	for _, e in ipairs(q.items) do e.manual = nil end
	ns.Presets.Force(q.id); WOW.Advance(1); T.Refresh()
	local function Line(id)
		for i, r in ipairs(T.rows) do
			if r:IsShown() and r.data and r.data.id == id then
				return { index = i, SetAttribute = function(self, k, v) self[k] = v end }
			end
		end
	end
	local one, two = Line(MONGOOSE), Line(TITANS)
	local function Click(l, button)
		for _, down in ipairs({ true, false }) do
			ns.RowClicks.PreClick(l, button or "LeftButton", down)
			if not down then l.used = nil end
			ns.RowClicks.PostClick(l, button or "LeftButton", down)
		end
		return l.type1
	end
	local LineKey = T.LineKey
	local function AskedBy(id) return R.Asking(LineKey({ id = id })) end
	local menus, RightClick = 0, T.RightClick
	T.RightClick = function(owner) if owner == one then menus = menus + 1 end end
	eq(Click(one, "RightButton"), nil, "right-click: uses nothing")
	check(not AskedBy(MONGOOSE), "right-click: nothing asked")
	eq(menus, 1, "right-click: the tracker's menu, once")
	T.RightClick = RightClick
	eq(Click(one), nil, "a line outside: uses nothing")
	check(AskedBy(MONGOOSE) and not R.Asking(), "its own question")
	check(note:IsShown() and note.text.text:find(ns.Catalog.Name(MONGOOSE), 1, true), "the note names it")
	check(note.point[2] == ShConsumsTracker and not b.askGlow:IsShown(), "beside the tracker, the button not lit")
	check(note.tipWindow and note:GetFrameStrata() == "TOOLTIP" and note:GetFrameLevel() > GameTooltip:GetFrameLevel(),
		"above the line's tooltip, which takes the other side")
	local asked = note.text.text
	eq(Click(one), nil, "a double click: too soon")
	check(note.text.text == asked and note.bar:IsShown(), "too soon: the same sentence, the bar again")
	check(note.bar.colorTexture[2] == 0.6 and note.bar.width < 220, "too soon: orange from the start")
	WOW.Advance(2)
	check(note.bar:IsShown() and note.bar.colorTexture[2] == 0.85 and note.bar.width == 220, "a line's question ready: the bar full, green")
	eq(Click(two), nil, "another line does not answer")
	check(AskedBy(TITANS) and not AskedBy(MONGOOSE) and note.text.text:find(ns.Catalog.Name(TITANS), 1, true), "it asks for itself")
	WOW.Advance(2)
	b.scripts.PreClick(b, "LeftButton", false)
	check(b:GetAttribute("type1") == nil and R.Asking() and b.askGlow:IsShown(), "nor the button: its own")
	b.scripts.PostClick(b, "LeftButton", false)
	eq(Click(one), nil, "back to the first: asked again")
	WOW.Advance(2)
	eq(Click(one), "macro", "after a pause: used")
	check(not note:IsShown(), "the note gone")
	eq(Click(two), "macro", "then a minute without asking, the other lines")
	b.scripts.PreClick(b, "LeftButton", false)
	eq(b:GetAttribute("type1"), "macro", "and the button")
	b.scripts.PostClick(b, "LeftButton", false)
	R.trustedUntil = nil
	Click(one); WOW.Advance(11)
	check(not AskedBy(MONGOOSE) and not note:IsShown(), "no answer: the question goes")
	ns.Context.instance = "raid"
	eq(Click(one), "macro", "in an instance: no question")
	ns.Context.instance = "world"
	ns.settings.rebuffConfirmWorld = false
	eq(Click(one), "macro", "the setting off: no question")
end
