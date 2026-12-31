-- The light mode: the consumables marked Light, the only ones the rebuff
-- button uses in that mode; "Manual"; the button's tooltip.
local DENSE, STEW, MONGOOSE, TITANS, SUPREME, RUM, SCROLL, CHILI, JUJU = 12643, 250068, 13452, 13510, 13512, 21151, 10310, 12217, 12451
local ALL = { DENSE, STEW, MONGOOSE, TITANS, SUPREME, RUM, SCROLL, CHILI, JUJU }
local worn = { [16] = 1 }

function SETUP()
	for _, id in ipairs(ALL) do WOW.state.bags[id] = 5 end
	GetInventoryItemID = function(_, slot) return worn[slot] end
	local instant = C_Item.GetItemInfoInstant
	C_Item.GetItemInfoInstant = function(id) if id == 1 then return 1, nil, nil, nil, nil, 2, 4 end return instant(id) end -- a mace
end

local ns, P, R, T, p
local function Read() WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1) end
local function Changed() P.Changed(); WOW.Advance(1) end
-- a preset of these, the one always on; nothing up
local function Preset(...)
	WOW.state.auras, WOW.state.weapon = {}, {}
	p = P.New("Raid")
	for _, id in ipairs({ ... }) do P.AddItem(p, id).manual = nil end -- the flasks left to the button
	P.Force(p.id); Read()
	return p
end
local function Entry(id) for _, e in ipairs(p.items) do if e.id == id then return e end end end
local function Plan()
	local out = {}
	for _, step in ipairs((R.Plan(p))) do out[#out + 1] = step.row.id end
	return table.concat(out, " ")
end
local function Row(id) for _, row in ipairs(T.rows) do if row:IsShown() and row.data and row.data.id == id then return row end end end
-- the line of those not marked Light, and its place
local function Others() for i, row in ipairs(T.rows) do if row:IsShown() and row.data and row.data.others then return row, i end end end
local function Next() local a, why, held, late = R.Next(); return a and a.id, why, held, late end
-- the lines of a frame's tooltip, a right part after " = "
local function Tooltip(frame)
	local lines, line, double = {}, GameTooltip.AddLine, GameTooltip.AddDoubleLine
	GameTooltip.AddLine = function(_, text) lines[#lines + 1] = tostring(text) end
	GameTooltip.AddDoubleLine = function(_, l, r) lines[#lines + 1] = l .. " = " .. r end
	frame.scripts.OnEnter(frame)
	GameTooltip.AddLine, GameTooltip.AddDoubleLine = line, double
	return table.concat(lines, "\n"), lines
end
local function Shopping()
	local out = {}
	for _, r in ipairs(P.Shopping(p)) do out[#out + 1] = r.id .. ":" .. r.want end
	return table.concat(out, " ")
end

function RUN()
	login()
	ns = ShConsums
	P, R, T = ns.Presets, ns.Rebuff, ns.TrackerUI
	ns.settings.rebuffConfirmWorld = false
	T.Place()
	ns.Look().onlyDue = false
	local f = T.frame
	local button = ShConsumsRebuffButton
	local text

	-- 1. no consumable marked: nothing shows, nothing changes
	Preset(TITANS, MONGOOSE, RUM, SCROLL)
	local full = Plan()
	eq(full, "21151 10310 13452 13510", "the whole preset, in order")
	check(not f.lightBtn:IsShown() and not f.accent:IsShown(), "no switch in the header")
	eq(f.title.points.RIGHT[4], -40, "the title keeps its room")
	WOW.chat = {}
	ns.Commands.Run("light")
	check(chatContains("marked Light"), "/prep light says how to mark one")
	check(not P.LightMode(p) and ns.char.lightMode == nil and Plan() == full, "and changes nothing")
	check(not Tooltip(button):find("Light"), "nor does the button's tooltip speak of it")

	-- 2. marked with the pill on its line
	ns.ConfigUI.Show(); ns.ConfigUI.selected = p.id; ns.ConfigUI.Refresh()
	local function Menu(id)
		for _, row in ipairs(ns.ConfigUI.itemRows) do
			if row:IsShown() and row.id == id then row.hover.scripts.OnMouseUp(row.hover, "RightButton"); return row end
		end
	end
	local line = Menu(MONGOOSE)
	check(not WOW.MenuEntry("Light") and not WOW.MenuEntry("Manual"), "the marks are on the line, not in its menu")
	local pill = line.lightPill
	local over
	ns.ConfigUI.ItemRowUnderMouse = function() return over end
	ns.ConfigUI.HighlightRows()
	function pill:SetAlpha(a) self.alpha = a end
	check(not pill:IsShown(), "no pill at rest")
	eq(line.name.points.RIGHT[4], -120, "the name keeps its room")
	over = line; ns.ConfigUI.HighlightRows()
	check(pill:IsShown() and pill.alpha == 0.45, "the mouse on the line: a pale one")
	local hand = line.manualPill
	check(hand:IsShown() and hand.text.text == "Manual" and hand.text.color[1] == P.MANUAL_RGB[1] and pill.text.color[1] == P.LIGHT_RGB[1],
		"Manual too, in its own color")
	check(hand.points.RIGHT[2] == pill and hand:GetHeight() == pill:GetHeight(), "beside it, as tall")
	eq(line.name.points.RIGHT[4], -120 - pill:GetWidth() - 4 - hand:GetWidth() - 6, "the name stops before them")
	eq(line.info.points.RIGHT[4], line.name.points.RIGHT[4], "the stats too")
	check(pill.points.RIGHT and pill.points.RIGHT[5] == line.minus.points.RIGHT[5] and pill:GetHeight() == line.minus:GetHeight(),
		"level with the count's buttons, as tall")
	eq(pill:GetWidth(), 5 * 6 + 1 + 12, "as wide as its text")
	check(Tooltip(pill):find("Click: mark it Light"), "its tooltip")
	pill:Click(); WOW.Advance(1)
	check(Entry(MONGOOSE).light, "a click marks it")
	over = nil; ns.ConfigUI.HighlightRows()
	check(pill:IsShown() and pill.alpha == 1, "marked: bright, without the mouse")
	check(not hand:IsShown(), "the other one gone")
	eq(line.name.points.RIGHT[4], -120 - pill:GetWidth() - 6, "the name up to Light alone")
	pill:Click(); WOW.Advance(1)
	check(not Entry(MONGOOSE).light and not pill:IsShown(), "another click unmarks it")
	pill:Click(); WOW.Advance(1)
	pill:Click("RightButton")
	check(Entry(MONGOOSE).light and WOW.MenuEntry("Enabled"), "a right-click opens the line's menu")
	check(not Tooltip(ns.ConfigUI.frame.statsInfo):find("Manual", 1, true), "the (i): the stats, the marks have their own")
	ns.ConfigUI.frame:Hide()
	check(f.lightBtn:IsShown() and f.lightBtn.icon:IsShown() and not f.lightBtn.text:IsShown(), "the switch in the header, a feather")
	check(not f.accent:IsShown() and Plan() == full, "normal mode: the same plan")
	local shopping = Shopping()

	-- 3. the light mode
	local border
	function f.lightBtn:SetBackdropBorderColor(_, _, _, a) border = a end
	T.Refresh()
	eq(border, 0, "the feather without a border")
	local width, room = f.lightBtn:GetWidth(), f.title.points.RIGHT[4]
	f.lightBtn:Click(); WOW.Advance(1)
	check(P.LightMode(p), "a click: light mode")
	check(f.lightBtn:GetWidth() == width and f.title.points.RIGHT[4] == room, "the feather and the label take the same room")
	eq(border, 1, "the label with its border")
	check(f.lightBtn.text:IsShown() and f.lightBtn.text.text == "Light" and f.accent:IsShown(), "its label, its line along the top")
	eq(Plan(), tostring(MONGOOSE), "only those marked Light")
	eq(Next(), MONGOOSE, "the button's next")
	eq(R.AfterNext((R.Next())), nil, "nothing after it")
	check(Row(MONGOOSE) and not Row(TITANS) and not Row(RUM) and not Row(SCROLL), "the others have no line")
	local others, index = Others()
	check(others and others.name.text:find("3 not in light mode"), "they are one line")
	check(not (T.rows[index + 1] and T.rows[index + 1]:IsShown()), "the last one")
	text = Tooltip(others)
	check(text:find(ns.Catalog.Name(TITANS), 1, true) and text:find(ns.Catalog.Name(RUM), 1, true)
		and text:find(ns.Catalog.Name(SCROLL), 1, true) and not text:find(ns.Catalog.Name(MONGOOSE), 1, true), "its tooltip lists them: " .. text)
	local rect = R.ScreenRect
	R.ScreenRect = function() return 0, 0, 10, 10 end
	ns.RowClicks.Update()
	local useButton = ns.RowClicks.buttons[index]
	check(not (useButton and useButton:IsShown()), "no use button over it")
	R.ScreenRect = rect
	-- with "N out of stock": both, each consumable in one only
	WOW.state.bags[MONGOOSE], WOW.state.bags[RUM] = 0, 0
	T.Refresh()
	check(T.rows[1].data and T.rows[1].data.out and #T.rows[1].data.ids == 1 and Others().name.text:find("3 not"), "the two lines together")
	-- compact: one icon for both, the bag, the two lists in its tooltip
	ns.Look().compact = true; T.ApplyLook(); WOW.Advance(1)
	local bag
	for _, row in ipairs(T.rows) do if row:IsShown() and row.data and row.data.out then bag = row end end
	check(bag and not Others() and bag.time.text:find("4", 1, true) and bag.icon.texture:find("Bag"), "compact: one bag for the two, 1 + 3")
	text = Tooltip(bag)
	local out, light = text:find(ns.Catalog.Name(MONGOOSE), 1, true), text:find("3 not in light mode", 1, true)
	check(out and light and out < light and (text:find(ns.Catalog.Name(TITANS), 1, true) or 0) > light, "its tooltip: the two lists: " .. text)
	WOW.state.bags[MONGOOSE] = 5; T.Refresh()
	check(Others() and Others().time.text:find("3", 1, true), "nothing out of stock: the feather")
	ns.Look().compact = false; T.ApplyLook(); WOW.Advance(1)
	WOW.state.bags[MONGOOSE], WOW.state.bags[RUM] = 5, 5
	-- only the missing ones: the line too, with a Light one to put back
	ns.Look().onlyDue = true; T.Refresh()
	check(Others(), "only the missing ones: the line shows")
	WOW.state.auras[ns.Catalog.Get(MONGOOSE).b] = { expirationTime = WOW.now + 3000, duration = 3600 }; Read()
	-- forced to Always: the line keeps the tracker, alone
	check(f:IsShown() and Others() and not Row(MONGOOSE) and not Row(TITANS), "always, what is marked Light up: the line alone")
	-- in Auto: it does not keep it by itself
	p.cond, p.auto = {}, true
	P.Force(nil); WOW.Advance(1)
	eq(select(2, P.Active()), "auto", "in Auto")
	check(not f:IsShown(), "what is marked Light is up, the rest missing: hidden")
	P.ToggleLight(); WOW.Advance(1)
	check(f:IsShown() and Row(TITANS), "normal mode: shown for them")
	P.ToggleLight(); WOW.Advance(1)
	check(not f:IsShown(), "light mode again: hidden")
	WOW.state.auras = {}; Read()
	check(f:IsShown() and Row(MONGOOSE), "the Light one off: shown")
	P.Force(p.id); Read()
	ns.Look().onlyDue = false; T.Refresh()
	local click = CreateFrame("Button")
	check(Tooltip(button):find("Light mode"), "the button's tooltip names the mode")
	eq(Shopping(), shopping, "the shopping counts them all")
	P.SetPreparing(p.id); WOW.Advance(1)
	check(not f.lightBtn:IsShown(), "preparing: no switch")
	eq(#T.PrepRows(p), 4, "every consumable listed")
	check(Row(TITANS) and not Others(), "none grouped for the mode")
	P.SetPreparing(nil); WOW.Advance(1)
	check(P.LightMode(p) and f.lightBtn.text:IsShown(), "back in light mode")

	-- the widths: a wider font, the title stops before the label
	WOW.charWidth = 12; T.Refresh()
	eq(f.lightBtn:GetWidth(), 5 * 12 + 1 + 12, "the label as wide as written")
	eq(f.title.points.RIGHT[4], -40 - f.lightBtn:GetWidth() - 4, "the title stops before it")
	WOW.charWidth = nil
	-- the title hidden in the settings: hidden in light mode too, its accent alone
	ns.Look().showTitle = false; T.ApplyLook()
	check(not f.title:IsShown() and not f.lightBtn:IsShown() and not f.gear:IsShown(), "title hidden: hidden in light mode too")
	check(f.accent:IsShown(), "light mode: its accent along the top")
	P.ToggleLight(); WOW.Advance(1)
	check(not f.title:IsShown() and not f.accent:IsShown(), "normal mode: still hidden, no accent")
	ns.Look().showTitle = true; T.ApplyLook()
	-- compact
	ns.Look().compact = true; P.ToggleLight(); T.ApplyLook(); WOW.Advance(1)
	check(Others() and Others().time.text:find("3") and not f.accent:IsShown(), "compact: their number, no line along the top")
	ns.Look().compact = false; T.ApplyLook()

	-- 4. each preset its own mode, kept
	local raid = p
	Preset(MONGOOSE, RUM); Entry(RUM).light = true; Changed()
	check(not P.LightMode(p) and P.LightMode(raid), "another preset: normal mode")
	local key = ns.CharKey()
	check(ShConsumsDB.chars[key].lightMode[raid.id] == true, "saved with the character")
	P.DropLightModes()
	check(P.LightMode(raid), "kept at the next login")
	check(P.New("Copy", raid).items[2].light, "a copied preset keeps its marks")

	-- 5. the last one marked gone: normal, for good
	p = raid; P.Force(p.id); Read()
	Entry(MONGOOSE).light = nil; Changed()
	check(not P.LightMode(p) and Plan() == full and not f.lightBtn:IsShown(), "unmarked: normal mode, no switch")
	Entry(MONGOOSE).light = true; Changed()
	check(not P.LightMode(p), "marked again: still normal")
	P.ToggleLight(); Entry(MONGOOSE).off = true; Changed()
	check(not P.LightMode(p), "disabled: normal")
	Entry(MONGOOSE).off = nil; Changed(); P.ToggleLight()
	P.RemoveItem(p, 2); WOW.Advance(1)
	check(not P.LightMode(p) and ns.char.lightMode == nil, "removed: normal")
	P.AddItem(p, MONGOOSE).light = true; Changed(); P.ToggleLight()
	P.Delete(p.id)
	check(ns.char.lightMode == nil, "the preset deleted: its mode forgotten")

	-- 6. in combat: refused, and said
	Preset(TITANS, RUM, MONGOOSE); Entry(MONGOOSE).light = true; Changed()
	local icon = button.icon.texture
	eq(icon, ns.Catalog.Icon(RUM), "normal: the rum")
	WOW.state.combat = true; WOW.Fire("PLAYER_REGEN_DISABLED")
	WOW.chat = {}
	for name, press in pairs({ switch = function() f.lightBtn:Click() end, key = P.ToggleLight, command = function() ns.Commands.Run("light") end }) do
		WOW.chat = {}
		press(); WOW.Advance(1)
		check(not P.LightMode(p) and chatContains("Not during a fight"), "in combat, refused: " .. name)
	end
	check(Row(TITANS) and not Others(), "the lines unchanged")
	check(Tooltip(f.lightBtn):find("Not during a fight"), "the switch's tooltip says so")
	WOW.state.combat = false; WOW.Fire("PLAYER_REGEN_ENABLED"); WOW.Advance(1)
	eq(button.icon.texture, icon, "after the fight: still the rum")
	P.ToggleLight(); WOW.Advance(1)
	eq(button.icon.texture, ns.Catalog.Icon(MONGOOSE), "then switched: the light one")

	-- 7. one or the other: only those of the mode count
	Preset(SUPREME, TITANS); Entry(TITANS).light = true; Changed()
	eq(Next(), SUPREME, "normal: the first flask")
	P.ToggleLight()
	eq(Next(), TITANS, "light: the one marked")
	WOW.state.auras[ns.Catalog.Get(SUPREME).b] = { expirationTime = WOW.now + 7200, duration = 7200 }; Read()
	eq(Next(), nil, "the other on: not drunk over it")
	-- the food not Light: the chili does not wait for it
	Preset(STEW, CHILI); Entry(CHILI).light = true; Changed()
	eq(Next(), STEW, "normal: the food first")
	P.ToggleLight()
	eq(Next(), CHILI, "light: no meal to wait for")
	Entry(STEW).light = true; Changed()
	eq(Next(), STEW, "the food Light too: the chili after it")
	-- a Juju without the Cache of Mau'ari
	Preset(MONGOOSE, JUJU); Entry(JUJU).light = true; Changed(); P.ToggleLight()
	local id, why = Next()
	check(id == nil and why == "missing in bags", "a Juju without the Cache: not offered")
	-- a stone on Auto, both hands
	worn[17] = 1; WOW.Fire("PLAYER_EQUIPMENT_CHANGED", 17); WOW.Advance(1)
	Preset(DENSE, RUM); Entry(DENSE).light = true; Changed(); P.ToggleLight()
	eq(Plan(), DENSE .. " " .. DENSE, "an Auto stone: Light on both hands")
	eq(#R.Upcoming(p), 2, "two used")

	-- 8. never by the button
	Preset(TITANS, MONGOOSE); Entry(TITANS).manual = true; Changed()
	eq(Plan(), tostring(MONGOOSE), "the flask never offered")
	check(not f.lightBtn:IsShown(), "no light mode for that")
	check(Row(TITANS) and Row(TITANS).data.state == "missing" and not Row(TITANS).data.notLight, "still tracked")
	check(Tooltip(Row(TITANS)):find("Manual", 1, true), "its tooltip says it")
	WOW.shift = true
	check(Tooltip(Row(TITANS)):find(P.MANUAL_TEXT, 1, true), "Shift: what follows")
	WOW.shift = false
	check(Row(TITANS).name.text:find("CURSOR") and not Row(MONGOOSE).name.text:find("CURSOR"), "a hand on its line only")
	check(not Row(TITANS).hand:IsShown(), "before the name, not on the icon")
	ns.Look().compact = true; T.ApplyLook()
	check(Row(TITANS).hand:IsShown() and not Row(MONGOOSE).hand:IsShown(), "compact: on its icon")
	ns.Look().compact = false; T.ApplyLook()
	for i, row in ipairs(T.rows) do if row == Row(TITANS) then click.index = i end end
	ns.RowClicks.PreClick(click, "LeftButton", false)
	eq(click:GetAttribute("type1"), "macro", "a click on its line uses it")
	check(Shopping():find(tostring(TITANS)), "in the shopping")
	ns.ConfigUI.Show(); ns.ConfigUI.selected = p.id; ns.ConfigUI.Refresh()
	local marked = Menu(TITANS)
	check(marked.manualPill:IsShown() and not marked.lightPill:IsShown(), "its pill on the editor's line, without the mouse")
	check(Tooltip(marked.manualPill):find(P.MANUAL_TEXT, 1, true), "the same tooltip")
	marked.manualPill:Click(); WOW.Advance(1)
	check(Entry(TITANS).manual == nil and not marked.manualPill:IsShown(), "a click on the pill unmarks it")
	marked.manualPill:Click(); WOW.Advance(1)
	check(Entry(TITANS).manual and not Entry(TITANS).light, "another marks it, Light left alone")
	marked.lightPill:Click(); WOW.Advance(1)
	check(marked.manualPill:IsShown() and marked.lightPill:IsShown(), "both marks at once")
	marked.lightPill:Click(); WOW.Advance(1)
	marked.manualPill:Click(); WOW.Advance(1)
	check(not P.AddItem(P.New("New"), MONGOOSE).manual, "an elixir added: not marked by itself")
	P.Force(p.id); WOW.Advance(1)
	ns.ConfigUI.frame:Hide()
	-- a meal eaten by hand: the chili waits for it all the same
	Preset(STEW, CHILI, RUM); Entry(STEW).manual = true; Changed()
	eq(Next(), RUM, "the rum")
	eq(R.AfterNext((R.Next())), nil, "the chili does not come right after")
	WOW.state.auras[ns.Catalog.Get(RUM).b] = { expirationTime = WOW.now + 900, duration = 900 }; Read()
	local late
	id, why, _, late = Next()
	check(id == nil and late and late.id == CHILI, "the chili waits for the meal")
	WOW.state.auras[ns.Catalog.Get(STEW).b] = { expirationTime = WOW.now + 3600, duration = 3600 }; Read()
	eq(Next(), CHILI, "the meal eaten: the chili")

	-- 9. the button's tooltip: what it will use, in order, and the cost
	ns.db.vendorPrices = { [SUPREME] = 100000, [TITANS] = 90000, [MONGOOSE] = 20000, [RUM] = 5000 }
	Preset(SUPREME, TITANS, MONGOOSE, RUM); Entry(RUM).light = true; Changed()
	local lines
	text, lines = Tooltip(button)
	local names = {}
	for _, l in ipairs(lines) do names[#names + 1] = l:match("^(.-) = ") end
	eq(table.concat(names, ", "), table.concat({ ns.Widgets.IconName(RUM), ns.Widgets.IconName(MONGOOSE), ns.Widgets.IconName(SUPREME) }, ", "),
		"in order, the second flask left out")
	check(text:find("3 consumables, about " .. ns.Auction.ShortMoney(125000), 1, true), "the total: " .. text)
	ns.db.vendorPrices[MONGOOSE] = nil
	check(Tooltip(button):find(ns.Auction.ShortMoney(105000) .. "+", 1, true), "a price missing: +")
	P.ToggleLight()
	text = Tooltip(button)
	check(text:find("1 consumable, about", 1, true) and not text:find(ns.Catalog.Name(SUPREME), 1, true), "light: its own only")
	ns.db.vendorPrices = {}
	check(not Tooltip(button):find("about"), "no price: no total")
	-- many: seven lines, the total of them all
	local prices = R.UpcomingPrices
	R.UpcomingPrices = function()
		local rows = {}
		for i = 1, 12 do rows[i] = { "Item " .. i, "" } end
		return rows, 0, false
	end
	text = Tooltip(button)
	R.UpcomingPrices = prices
	check(text:find("Item 6", 1, true) and not text:find("Item 7", 1, true) and text:find("and 6 more", 1, true) and text:find("12 consumables", 1, true), "many: " .. text)

	-- the key: the switch's tooltip, and bound from the Settings
	check(Tooltip(f.lightBtn):find("No key: set one in Settings"), "no key: where to set one")
	local CMD = "SHCONSUMS_LIGHT"
	ns.ConfigUI.Show(); ns.ConfigUI.OpenSettings()
	local o = ns.ConfigUI.options
	check(o.lightKey.text:find("Not bound"), "a line in the Settings")
	WOW.bindings["CTRL-L"] = "TOGGLEAUTORUN"
	WOW.bindingsSaved, WOW.chat = 0, {}
	o.lightKey:Click("LeftButton")
	GetBindingName = function(a) return a == "TOGGLEAUTORUN" and "Toggle Autorun" or a end -- the game's, not in the mock
	local ctrl = IsControlKeyDown
	IsControlKeyDown = function() return true end
	o.lightKey.scripts.OnKeyDown(o.lightKey, "L")
	IsControlKeyDown = ctrl
	check(WOW.bindings["CTRL-L"] == CMD and WOW.bindingsSaved > 0 and o.lightKey.text == "CTRL-L", "Ctrl-L bound, saved, shown")
	check(chatContains("CTRL%-L was bound to Toggle Autorun, now to light mode"), "the action it replaces is said")
	check(Tooltip(f.lightBtn):find("Key: CTRL%-L"), "the switch's tooltip names the key")
	o.lightKey:Click("LeftButton")
	o.lightKey.scripts.OnKeyDown(o.lightKey, "ESCAPE")
	check(WOW.bindings["CTRL-L"] == CMD and not o.lightKey.capturing, "Escape cancels")
	o.lightKey:Click("LeftButton")
	o.lightKey.scripts.OnMouseDown(o.lightKey, "Button5")
	check(WOW.bindings.BUTTON5 == CMD and WOW.bindings["CTRL-L"] == nil, "a side mouse button")
	o.lightKey:Click("RightButton")
	check(GetBindingKey(CMD) == nil and o.lightKey.text:find("Not bound"), "a right-click unbinds")
	check(o.bindKey.text:find("Not bound"), "the rebuff key left alone")
	check(BINDING_NAME_SHCONSUMS_LIGHT == "Toggle light mode", "the key's name in the game's window")
	ns.ConfigUI.frame:Hide()

	-- what leaves no buff (a potion) is never in "N not in light mode": not
	-- on the tracker (the shopping list's), nor in the count nor in the tooltip
	local POTION = 13444
	local function Name(id) return ns.Catalog.Name(id) end
	WOW.state.bags[POTION] = 5
	Preset(MONGOOSE, TITANS, POTION)
	Entry(MONGOOSE).light = true; Changed()
	if not P.LightMode(p) then P.ToggleLight(); WOW.Advance(1) end
	check(P.LightMode(p), "light mode")
	ns.Look().onlyDue = false; T.Refresh()
	check(Others() and Others().name.text:find("1 not in light mode", 1, true), "only the flask counted: " .. tostring(Others() and Others().name.text))
	check(not Row(POTION) and not Row(TITANS), "no potion line")
	text = Tooltip(Others())
	check(text:find(Name(TITANS), 1, true) and not text:find(Name(POTION), 1, true), "nor in the tooltip: " .. text)
	ns.Look().compact = true; T.ApplyLook(); WOW.Advance(1)
	check(Others() and Others().time.text:find("1", 1, true) and not Row(POTION), "compact: the same count, no potion icon")
	ns.Look().compact = false; T.ApplyLook(); WOW.Advance(1)
	-- forced to Always, only the potion not marked Light, the flask of the mode up:
	-- nothing grouped keeps the tracker, hidden
	Preset(MONGOOSE, POTION)
	Entry(MONGOOSE).light = true; Changed()
	if not P.LightMode(p) then P.ToggleLight(); WOW.Advance(1) end
	ns.Look().onlyDue = true
	WOW.state.auras[ns.Catalog.Get(MONGOOSE).b] = { expirationTime = WOW.now + 3000, duration = 3600 }; Read()
	check(P.LightMode(p) and not Others() and not f:IsShown(), "always, only a potion outside the mode: hidden")
	ns.Look().onlyDue = false; T.Refresh()
	check(f:IsShown() and not Row(POTION) and not Others(), "every line: no potion, no grouped line")
	check(not chatContains("error in"), "no error caught by SafeCall")
end
