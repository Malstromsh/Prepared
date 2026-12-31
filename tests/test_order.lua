-- The editor's Order drawer: the order of a full rebuff, from the button's
-- own plan, step by step; its layout, and when it is worked out.
local DENSE, STEW, MONGOOSE, SAGES, CHILI, TITANS, SUPREME = 12643, 250068, 13452, 13447, 12217, 13510, 13512
local STR, STAM, SHARP, SOLID, JUJU, POTION = 10310, 10307, 12404, 7965, 12451, 13444
local ELEMENTAL = 18262
local worn = { [16] = 1 }

function SETUP()
	GetInventoryItemID = function(_, slot) return worn[slot] end
	local instant = C_Item.GetItemInfoInstant
	C_Item.GetItemInfoInstant = function(id) if id == 1 then return 1, nil, nil, nil, nil, 2, 4 end return instant(id) end -- a mace
end

local ns, P, R, O, C, p, d
local function Read() WOW.Fire("UNIT_INVENTORY_CHANGED", "player"); WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1) end
local function Changed() P.Changed(); WOW.Advance(1) end
local function Entry(id) for _, e in ipairs(p.items) do if e.id == id then return e end end end
-- a preset of these, selected in the editor
local function Preset(...)
	p = P.New("Raid")
	for _, id in ipairs({ ... }) do p.items[#p.items + 1] = { id = id, want = 1 } end
	C.selected = p.id
	Changed()
	d = O.drawer
	return p
end
local function Drawn(kind)
	local out = {}
	for _, part in ipairs(d[kind]) do if part:IsShown() then out[#out + 1] = part end end
	return out
end
-- the icons' ids, a pale one in brackets
local function Icons()
	local out = {}
	for _, b in ipairs(Drawn("icons")) do out[#out + 1] = b.alpha == 1 and tostring(b.row.id) or "(" .. b.row.id .. ")" end
	return table.concat(out, " ")
end
-- how many separators: between steps, before the manual ones
local function Seps()
	local steps, manual = 0, 0
	for _, s in ipairs(Drawn("seps")) do if s.manual then manual = manual + 1 else steps = steps + 1 end end
	return steps .. "+" .. manual
end
local function Icon(id) for _, b in ipairs(Drawn("icons")) do if b.row.id == id then return b end end end
local function Tooltip(b)
	local lines, line = {}, GameTooltip.AddLine
	GameTooltip.AddLine = function(_, text) lines[#lines + 1] = tostring(text) end
	b.scripts.OnEnter(b)
	GameTooltip.AddLine = line
	return GameTooltip.text .. "|" .. table.concat(lines, "|")
end
local function InEscape(name) for _, n in ipairs(UISpecialFrames) do if n == name then return true end end return false end
-- Escape, as the game does it
local function Escape()
	for _, name in pairs(UISpecialFrames) do
		local f = _G[name]
		if f and f:IsShown() then f:Hide() end
	end
end

function RUN()
	-- SetAlpha is not in the mock: kept, for the pale icons
	local create = CreateFrame
	CreateFrame = function(...)
		local f = create(...)
		function f:SetAlpha(a) self.alpha = a end
		return f
	end
	login()
	ns = ShConsums
	P, R, O, C = ns.Presets, ns.Rebuff, ns.OrderUI, ns.ConfigUI
	ns.settings.rebuffConfirmWorld, ns.settings.betaSeen, ns.settings.tipsSeen = false, true, true
	C.Show()
	local f = C.frame

	-- closed by default
	Preset(TITANS, CHILI, MONGOOSE, STR, DENSE, SAGES, STEW, STAM, POTION)
	check(d == nil and not ns.settings.orderOpen, "closed by default, nothing made")
	check(f.order:IsShown(), "its tab")
	check(f.order.points.BOTTOM[2] == f.footer and f.order.points.BOTTOM[3] == "TOP", "centred on the footer's edge")
	local listH = f.content:GetHeight()
	f.order:Click()
	d = O.drawer
	check(d:IsVisible() and ns.settings.orderOpen, "a click opens it")
	eq(d.points.BOTTOMLEFT[2], f.footer, "up from the footer")
	check(f.content:GetHeight() > listH, "the last lines can scroll above it")
	check(f.itemsPanel.points.BOTTOMRIGHT[5] == 44, "the list keeps its size")

	-- 1. the order and its steps; nothing in the bags, no potion
	local full = table.concat({ STR, STAM, DENSE, STEW, MONGOOSE, SAGES, CHILI, TITANS }, " ")
	eq(Icons(), full, "step by step, the preset's order in each")
	eq(Seps(), "4+0", "a separator between two of the five steps")
	check(d.labels == nil, "no text in the row")
	for _, s in ipairs(Drawn("seps")) do check(s.points.LEFT[4] > Icon(STR).points.LEFT[4] and s.points.LEFT[4] < Icon(TITANS).points.LEFT[4], "none at either end") end
	local tip = Tooltip(Icon(MONGOOSE))
	check(tip:find(ns.Catalog.Name(MONGOOSE), 1, true) and tip:find("|Seated: used while eating and drinking|", 1, true) and tip:find("5 of 8", 1, true), "its name, its step under it, its place: " .. tip)
	for id, step in pairs({ [STR] = "Instant", [DENSE] = "Standing still", [STEW] = "Seated", [CHILI] = "After the meal", [TITANS] = "Flask" }) do
		check(Tooltip(Icon(id)):find("|" .. step .. ": ", 1, true) == #ns.Catalog.Name(id) + 1, step .. ": right under the name")
	end
	check(Tooltip(Icon(DENSE)):find("Main hand", 1, true), "a stone: its hand")
	ns.settings.flaskAfterMeal = false
	check(Tooltip(Icon(TITANS)):find("fine while eating", 1, true), "the flask, as the setting has it")
	ns.settings.flaskAfterMeal = true

	-- the button presses in that order
	for _, id in ipairs({ TITANS, CHILI, MONGOOSE, STR, DENSE, SAGES, STEW, STAM }) do WOW.state.bags[id] = 5 end
	P.Force(p.id); WOW.Fire("BAG_UPDATE_DELAYED"); Read()
	local pressed = {}
	for _ = 1, 12 do
		local a = R.Next()
		if not a then break end
		pressed[#pressed + 1] = a.id
		local c = ns.Catalog.Get(a.id)
		if c.k == "weapon" then WOW.state.weapon.mh = { left = 3600000, id = c.e }
		else WOW.state.auras[c.b] = { expirationTime = WOW.now + 3600, duration = 3600 } end
		Read()
	end
	eq(table.concat(pressed, " "), full, "the presses follow it")
	C.Refresh()
	d.sig = nil; C.Refresh()
	eq(Icons(), full, "every buff on: the same view")

	-- 2. worked out only when the preset changes
	local count, order = 0, R.Order
	R.Order = function(...) count = count + 1; return order(...) end
	WOW.state.bags[TITANS] = 1
	WOW.Fire("BAG_UPDATE_DELAYED"); WOW.Advance(1); C.Refresh()
	eq(count, 0, "the stock changed: not worked out again")
	Entry(MONGOOSE).off = true; Changed()
	eq(count, 1, "a consumable turned off: once")
	check(not Icon(MONGOOSE), "gone from it")
	WOW.state.combat = true
	Entry(MONGOOSE).off = nil; Changed()
	eq(count, 1, "nothing in combat")
	check(d:IsShown() and not Icon(MONGOOSE), "as it was")
	f.order:Click()
	check(not d:IsShown(), "closed in combat")
	WOW.chat = {}
	f.order:Click()
	check(not d:IsShown() and chatContains("Not during a fight"), "not opened there")
	ns.settings.orderOpen = true
	local other = p
	Preset(MONGOOSE)
	check(not d:IsShown() and ns.settings.orderOpen, "another preset in combat: not the first one's order")
	WOW.state.combat = false
	WOW.Fire("PLAYER_REGEN_ENABLED"); WOW.Advance(1)
	check(d:IsShown() and Icons() == tostring(MONGOOSE), "after the fight: its own")
	R.Order = order

	-- 3. no food: the elixirs are not "seated"
	check(Tooltip(Icon(MONGOOSE)):find("|Elixirs: ", 1, true), "nobody sits without a meal")
	Preset(POTION)
	check(Icons() == "" and d.none:IsShown(), "only a potion: it says so")

	-- 4. one or the other
	Preset(SUPREME, MONGOOSE, TITANS)
	eq(Icons(), MONGOOSE .. " " .. SUPREME .. " (" .. TITANS .. ")", "the second flask pale, behind the first")
	check(Tooltip(Icon(SUPREME)):find("2 of 2", 1, true), "not counted")
	check(Tooltip(Icon(TITANS)):find("|Flask: ", 1, true) and Tooltip(Icon(TITANS)):find("Instead of " .. ns.Catalog.Name(SUPREME), 1, true), "its tooltip says why")
	Preset(DENSE, SOLID)
	eq(Icons(), DENSE .. " (" .. SOLID .. ")", "two stones for a hand")
	Entry(SOLID).slot = "oh"; worn[17] = 1; WOW.Fire("PLAYER_EQUIPMENT_CHANGED", 17); Changed()
	eq(Icons(), DENSE .. " " .. SOLID, "a hand each: both")
	worn[17] = nil; WOW.Fire("PLAYER_EQUIPMENT_CHANGED", 17); WOW.Advance(1)
	-- on Auto: one a hand, with the weapons worn
	Preset(DENSE); Entry(DENSE).slot = "auto"; Changed()
	eq(Icons(), tostring(DENSE), "Auto, one weapon")
	worn[17] = 1; WOW.Fire("PLAYER_EQUIPMENT_CHANGED", 17); WOW.Advance(1); C.Refresh()
	eq(Icons(), DENSE .. " " .. DENSE, "two weapons: twice")
	-- the weapons changed with the drawer open: drawn again by itself
	worn[17] = nil; WOW.Fire("PLAYER_EQUIPMENT_CHANGED", 17); WOW.Advance(1)
	eq(Icons(), tostring(DENSE), "back to one weapon: once")
	WOW.state.combat = true; WOW.Fire("PLAYER_REGEN_DISABLED")
	worn[17] = 1; WOW.Fire("PLAYER_EQUIPMENT_CHANGED", 17); WOW.Advance(1)
	eq(Icons(), tostring(DENSE), "changed in a fight: not then")
	WOW.state.combat = false; WOW.Fire("PLAYER_REGEN_ENABLED"); WOW.Advance(1)
	eq(Icons(), DENSE .. " " .. DENSE, "but at its end")
	-- a stone for no weapon in hand: not there, nor over the one used
	worn[17] = nil; WOW.Fire("PLAYER_EQUIPMENT_CHANGED", 17); WOW.Advance(1)
	Preset(SHARP, ELEMENTAL)
	Entry(SHARP).slot, Entry(ELEMENTAL).slot = "auto", "auto"; Changed()
	eq(Icons(), tostring(ELEMENTAL), "a mace: the Elemental stone, the sharpening one left out")
	Preset(SHARP); Entry(SHARP).manual = true; Changed()
	eq(Icons(), "", "Manual or not")
	Preset(DENSE); Entry(DENSE).slot = "oh"; Changed()
	eq(Icons(), "", "no weapon in its hand")
	worn[17] = 1; WOW.Fire("PLAYER_EQUIPMENT_CHANGED", 17); WOW.Advance(1)
	eq(Icons(), tostring(DENSE), "one: there")
	Preset(JUJU)
	eq(Icons(), tostring(JUJU), "a Juju without the Cache of Mau'ari: there all the same")

	-- 5. Manual: at the end, pale, no place
	Preset(TITANS, MONGOOSE, STEW); Entry(STEW).manual = true; Changed()
	eq(Icons(), MONGOOSE .. " " .. TITANS .. " (" .. STEW .. ")", "apart")
	eq(Seps(), "1+1", "after a separator of its own")
	local seps = Drawn("seps")
	check(seps[2].manual and seps[2]:GetWidth() > seps[1]:GetWidth() and seps[2]:GetHeight() > seps[1]:GetHeight(), "thicker and taller than a step's")
	check(not Tooltip(Icon(STEW)):find("Seated", 1, true), "no step for it")
	check(not d.lightBtn:IsShown() and not d.switchLine:IsShown(), "no Light switch without a consumable marked")
	check(Tooltip(Icon(STEW)):find(P.MANUAL_TEXT, 1, true), "its tooltip")

	-- 6. the light mode, the tracker's: what it skips muted, in its place
	Entry(MONGOOSE).light = true; Changed()
	P.Force(p.id); WOW.Advance(1)
	local normal = MONGOOSE .. " " .. TITANS .. " (" .. STEW .. ")"
	eq(Icons(), normal, "normal mode: as before")
	-- the switch on the right: the tracker's, both ways, at once
	local sw, tr = d.lightBtn, ns.TrackerUI.frame.lightBtn
	ns.TrackerUI.Place(); ns.Look().onlyDue = false; ns.TrackerUI.Refresh()
	check(sw:IsShown() and sw.icon:IsShown() and not sw.text:IsShown(), "the switch: a feather in normal mode")
	check(sw.points.LEFT[2] == d and sw.points.LEFT[4] == 8 and sw.points.LEFT[5] == 0, "on the left, centred")
	check(d.switchLine:IsShown() and d.switchLine.points.LEFT[2] == sw and d.scroll.points.TOPLEFT[4] == 8 + sw:GetWidth() + 13, "then a line, then the icons")
	local swWidth, swRow = sw:GetWidth(), d.scroll.points.TOPLEFT[4]
	sw:Click()
	check(P.LightMode(p) and ns.char.lightMode[p.id], "a click in the drawer: the preset's real mode")
	check(sw:GetWidth() == swWidth and d.scroll.points.TOPLEFT[4] == swRow, "as wide in both modes: nothing moves")
	check(sw.text:IsShown() and Icon(MONGOOSE).border:IsShown() and Icon(TITANS).icon.desaturated, "its label and the icons at once")
	WOW.Advance(1)
	check(tr.text:IsShown() and not tr.icon:IsShown(), "the tracker's too")
	tr:Click()
	check(not P.LightMode(p) and sw.icon:IsShown() and not Icon(MONGOOSE).border:IsShown(), "a click on the tracker: the drawer at once")
	WOW.Advance(1)
	check(tr.icon:IsShown(), "and the tracker")
	check(Tooltip(sw):find("every consumable", 1, true) and Tooltip(sw):find("No key", 1, true), "its tooltip")
	WOW.state.combat, WOW.chat = true, {}
	sw:Click()
	check(not P.LightMode(p) and chatContains("Not during a fight") and Tooltip(sw):find("Not during a fight", 1, true), "in combat: refused, as on the tracker")
	WOW.state.combat = false
	-- a preset edited that is not the active one: its own mode only
	local edited = p
	P.Force(other.id); WOW.Advance(1)
	sw:Click(); WOW.Advance(1)
	check(P.LightMode(edited) and not P.LightMode(other) and sw.text:IsShown() and not tr:IsShown(), "its mode, the active one's left alone")
	WOW.bindings["CTRL-L"] = "SHCONSUMS_LIGHT"
	check(Tooltip(sw):find("Key: CTRL-L", 1, true) and Tooltip(sw):find("the active preset, not this one", 1, true), "the key is for the other")
	P.Force(edited.id); WOW.Advance(1)
	check(tr:IsShown() and tr.text:IsShown(), "active again: the tracker in light mode")
	check(Tooltip(sw):find("Key: CTRL-L", 1, true) and not Tooltip(sw):find("not this one", 1, true), "the key is for it")
	-- no active preset: the key switches the one shown in the window
	local autos = {}
	for _, q in ipairs(P.Mine()) do autos[q] = q.auto; q.auto = false end
	P.Force(nil); WOW.Advance(1)
	check(P.Active() == nil, "nothing active")
	check(not Tooltip(sw):find("not this one", 1, true), "no active preset: the key is for this one")
	local was = P.LightMode(edited)
	WOW.chat = {}; ns.TrackerUI.LightKey(); WOW.Advance(1)
	check(P.LightMode(edited) ~= was and sw.text:IsShown() == P.LightMode(edited), "the key: the edited preset switched")
	check(#WOW.chat == 0, "the drawer shows it: nothing said")
	f.order:Click(); check(not d:IsShown(), "drawer closed")
	WOW.chat = {}; ns.TrackerUI.LightKey(); WOW.Advance(1)
	check(P.LightMode(edited) == was and chatContains("(Raid)"), "drawer closed: said with its name")
	f:Hide()
	WOW.chat = {}; ns.TrackerUI.LightKey(); WOW.Advance(1)
	check(P.LightMode(edited) == was and chatContains("no active preset"), "window closed: nothing to switch")
	C.Show(); f.order:Click(); d = O.drawer; check(d:IsShown(), "back as it was")
	for q, auto in pairs(autos) do q.auto = auto end
	P.Force(edited.id); WOW.Advance(1)
	WOW.bindings["CTRL-L"] = nil
	sw:Click(); WOW.Advance(1)
	check(not Icon(MONGOOSE).border:IsShown(), "no border in normal mode")
	P.ToggleLight(); WOW.Advance(1)
	check(Icon(MONGOOSE).border:IsShown() and not Icon(TITANS).border:IsShown() and not Icon(STEW).border:IsShown(), "light mode: a border on the light one only")
	eq(#Drawn("icons"), 3, "light mode: all still there")
	check(Icon(TITANS).icon.desaturated and Icon(TITANS).alpha < 1, "the flask muted")
	check(not Icon(MONGOOSE).icon.desaturated and Icon(MONGOOSE).alpha == 1, "the light one as it was")
	check(Tooltip(Icon(MONGOOSE)):find("1 of 1", 1, true) and Tooltip(Icon(TITANS)):find("skips it in light mode", 1, true), "only the used ones counted")
	P.ToggleLight(); WOW.Advance(1)
	check(Icons() == normal and not Icon(TITANS).icon.desaturated and not Icon(MONGOOSE).border:IsShown(), "back to normal")
	-- one or the other: the one marked is used, the first behind it
	Preset(SUPREME, TITANS, MONGOOSE); Entry(TITANS).light = true; Changed(); P.Force(p.id); P.ToggleLight(); WOW.Advance(1)
	eq(Icons(), "(" .. MONGOOSE .. ") " .. TITANS .. " (" .. SUPREME .. ")", "light: the flask marked first")

	-- on the move, what the button skips pale
	WOW.state.auras, WOW.state.weapon = {}, {}
	for _, id in ipairs({ STR, DENSE, STEW, MONGOOSE, CHILI, TITANS, SUPREME }) do WOW.state.bags[id] = 5 end
	Preset(STR, DENSE, STEW, MONGOOSE, CHILI, TITANS); P.Force(p.id); WOW.Fire("BAG_UPDATE_DELAYED"); Read()
	local all = table.concat({ STR, DENSE, STEW, MONGOOSE, CHILI, TITANS }, " ")
	eq(Icons(), all, "standing still: all bright, whatever is next")
	local moving = STR .. " (" .. DENSE .. ") (" .. STEW .. ") " .. MONGOOSE .. " (" .. CHILI .. ") " .. TITANS
	WOW.state.speed = 7; WOW.Fire("PLAYER_STARTED_MOVING"); WOW.Advance(1)
	eq(Icons(), moving, "moving: the stone, the food and the chili pale")
	check(Tooltip(Icon(DENSE)):find("Skipped while you move", 1, true), "its tooltip says so")
	P.SetPreparing(p.id); WOW.Advance(1)
	eq(Icons(), moving, "preparing: the same")
	WOW.state.speed = 0; WOW.Fire("PLAYER_STOPPED_MOVING"); WOW.Advance(1)
	eq(Icons(), all, "preparing, still again: bright")
	WOW.state.speed = 7; WOW.Fire("PLAYER_STARTED_MOVING"); WOW.Advance(1)
	eq(Icons(), moving, "preparing, moving again: pale")
	P.SetPreparing(nil); WOW.Advance(1)
	WOW.state.combat = true; WOW.Fire("PLAYER_REGEN_DISABLED")
	eq(Icons(), all, "a fight: not followed")
	WOW.state.combat = false; WOW.Fire("PLAYER_REGEN_ENABLED"); WOW.Advance(1)
	eq(Icons(), moving, "after it: again")
	local function Move(on) WOW.state.speed = on and 7 or 0; WOW.Fire(on and "PLAYER_STARTED_MOVING" or "PLAYER_STOPPED_MOVING"); WOW.Advance(1) end
	Move(false)
	eq(Icons(), all, "still again: bright")
	-- right after a press (the plan made then handed on to the drawer)
	local b = ShConsumsRebuffButton
	for _, down in ipairs({ true, false }) do b.scripts.PreClick(b, "LeftButton", down); b.scripts.PostClick(b, "LeftButton", down) end
	eq(R.lastId, STR, "a press: the scroll")
	WOW.Advance(1); eq(Icons(), all, "after a press, still: bright")
	Move(true); eq(Icons(), moving, "after a press, moving: pale")
	Move(false); eq(Icons(), all, "after a press, still again: bright")
	-- a preset that is not the active one: the same, by its own meal, its plan
	-- not worked out
	Move(true)
	P.Force(other.id); WOW.Advance(1)
	check(P.Active() == other and d.id == p.id, "another preset active")
	eq(Icons(), moving, "not the active preset, moving: pale")
	Move(false); eq(Icons(), all, "not the active preset, still: bright")
	local Plan, planned = R.Plan, false
	R.Plan = function(q, ...) planned = planned or q == p; return Plan(q, ...) end
	Move(true); eq(Icons(), moving, "not the active preset, moving again: pale")
	R.Plan = Plan
	check(not planned, "its plan not worked out")
	WOW.state.bags[STEW] = 0; WOW.Fire("BAG_UPDATE_DELAYED"); Read()
	eq(Icons(), (moving:gsub("%(" .. CHILI .. "%)", tostring(CHILI))), "no food in the bags: the chili does not wait")
	WOW.state.bags[STEW] = 5; WOW.Fire("BAG_UPDATE_DELAYED"); Read()
	eq(Icons(), moving, "the food back: it waits")
	WOW.state.combat = true; WOW.Fire("PLAYER_REGEN_DISABLED")
	eq(Icons(), all, "not the active preset, a fight: not followed")
	WOW.state.combat = false; WOW.Fire("PLAYER_REGEN_ENABLED"); WOW.Advance(1)
	eq(Icons(), moving, "not the active preset, after it: again")
	P.Force(nil); WOW.Advance(1)
	Move(false); eq(Icons(), all, "still: bright")
	P.Force(p.id); WOW.Advance(1)
	C.selected = other.id; C.Refresh()

	-- 7. one row, the same height; a long one scrolls with the wheel
	C.selected = other.id; C.Refresh()
	local height = d:GetHeight()
	eq(height, 28 + 16, "one row")
	local view = 480
	local at = 0
	d.scroll.SetHorizontalScroll = function(_, v) at = v; O.DrawScroll() end
	d.scroll.GetHorizontalScroll = function() return at end
	d.scroll.GetHorizontalScrollRange = function() return math.max(0, d.content:GetWidth() - view) end
	O.Layout()
	check(not d.fadeLeft:IsShown() and not d.fadeRight:IsShown(), "it fits: nothing past its sides")
	check(not d.bar:IsShown(), "no bar")
	f.footer.GetWidth = function() return view + 32 end
	view = 120; O.Layout()
	eq(d:GetHeight(), height, "too long: the same height")
	local y
	for _, b in ipairs(Drawn("icons")) do y = y or b.points.LEFT[5]; check(b.points.LEFT[5] == y, "one row all the same") end
	check(d.fadeRight:IsShown() and not d.fadeLeft:IsShown(), "more on the right")
	local function Wheel(delta)
		d.scripts.OnMouseWheel(d, delta)
		for _ = 1, 60 do local step = d.scroll.scripts.OnUpdate; if step then step(d.scroll, 0.016) end end
	end
	Wheel(-1)
	eq(at, 60, "a notch down: two icons to the right")
	check(d.fadeLeft:IsShown() and d.fadeRight:IsShown(), "more on both sides")
	for _ = 1, 10 do Wheel(-1) end
	eq(at, d.content:GetWidth() - view, "no further than the last one")
	check(d.fadeLeft:IsShown() and not d.fadeRight:IsShown(), "more on the left only")
	-- the bar: its thumb as wide as the part shown, at the end; clicked, dragged
	local bar, total = d.bar, d.content:GetWidth()
	check(bar:IsShown() and math.abs(bar.thumb:GetWidth() - view * view / total) < 0.01, "a bar, its thumb as wide as the part shown")
	check(math.abs(bar.thumb.points.LEFT[4] + bar.thumb:GetWidth() - view) < 0.01, "at its end")
	eq(d:GetHeight(), height, "the drawer no taller")
	bar.GetLeft = function() return 100 end
	bar.GetEffectiveScale = function() return 2 end
	WOW.cursorX = (100 + view / 2) * 2
	bar.scripts.OnMouseDown(bar, "LeftButton")
	check(math.abs(at - (total - view) / 2) < 0.01, "a click in the middle: the middle of the row")
	WOW.cursorX = 100 * 2 - 500
	bar.scripts.OnUpdate(bar)
	eq(at, 0, "dragged past the left: its start")
	bar.scripts.OnMouseUp(bar)
	check(bar.scripts.OnUpdate == nil, "released: no work")
	for _ = 1, 10 do Wheel(-1) end
	Wheel(1)
	check(at == d.content:GetWidth() - view - 60, "a notch up: back")
	local before = at
	d.sig = nil; C.Refresh()
	eq(at, before, "drawn again: where it was")
	C.selected = p.id; C.Refresh()
	eq(at, 0, "another preset: from its start")
	C.selected = other.id; C.Refresh()
	f.footer.GetWidth = function() return 512 end
	view = 480; O.Layout()

	-- 8. the tab: on the drawer's edge, on the footer's while closed
	check(f.order.points.BOTTOM[2] == d and f.order.points.BOTTOM[3] == "TOP", "centred on the drawer's edge")
	check(f.order.text == "" and f.order.arrow.texture:find("Down"), "an arrow, no word")

	-- 9. closed, and remembered
	check(InEscape("PreparedOrder") and not InEscape("ShConsumsConfig"), "Escape is for the drawer")
	f.versionBtn:Click()
	check(InEscape("PreparedAbout") and not InEscape("PreparedOrder"), "the version panel over it: first")
	Escape()
	check(not f.about:IsShown() and d:IsShown() and f:IsShown() and InEscape("PreparedOrder"), "one Escape: the panel")
	f.tabs[3]:Click()
	check(ns.settings.orderOpen and not d:IsVisible() and InEscape("ShConsumsConfig"), "another tab: still open, Escape for the window")
	f.tabs[1]:Click()
	check(d:IsVisible() and InEscape("PreparedOrder"), "back")
	f:Hide()
	check(ns.settings.orderOpen, "the window closed: remembered open")
	C.Show()
	check(d:IsVisible(), "and open again")
	Escape()
	check(not d:IsShown() and f:IsShown() and ns.settings.orderOpen == nil, "Escape: the drawer alone, closed for the next time")
	eq(f.content:GetHeight(), #other.items * 30, "the list as before")
	check(InEscape("ShConsumsConfig"), "then the window's turn")
	f.order:Click(); check(d:IsShown(), "open")
	f.order:Click(); check(not d:IsShown() and not ns.settings.orderOpen, "a second click closes it")
	eq(f.order.points.BOTTOM[2], f.footer, "the tab back on the footer")
	check(not chatContains("error in"), "no error caught by SafeCall")
end
