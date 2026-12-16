-- The light mode: the consumables marked Light, the only ones the rebuff
-- button uses in that mode; "Never by the button"; the button's tooltip.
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
	for _, id in ipairs({ ... }) do P.AddItem(p, id) end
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
	local cost = ns.Auction.PresetCost(p)
	return table.concat(out, " ") .. " / " .. cost.buff .. " " .. cost.death .. " " .. cost.hour
end

function RUN()
	login()
	ns = ShConsums
	P, R, T = ns.Presets, ns.Rebuff, ns.TrackerUI
	ns.settings.rebuffConfirmWorld = false
	ns.settings.placement = "float"; T.Place()
	ns.Look().onlyDue = false
	local f = T.frame
	local button = ShConsumsRebuffButton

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

	-- 2. marked from the line's menu
	ns.ConfigUI.Show(); ns.ConfigUI.selected = p.id; ns.ConfigUI.Refresh()
	local function Menu(id)
		for _, row in ipairs(ns.ConfigUI.itemRows) do
			if row:IsShown() and row.id == id then row.hover.scripts.OnMouseUp(row.hover, "RightButton"); return row end
		end
	end
	local line = Menu(MONGOOSE)
	check(not line.info.text:find("Light"), "no mark on the line")
	check(WOW.MenuEntry("Light").isSelected() == false, "unticked by default")
	WOW.MenuClick("Light"); WOW.Advance(1)
	check(Entry(MONGOOSE).light and line.info.text:find("Light"), "marked, said on the line")
	Menu(MONGOOSE); check(WOW.MenuEntry("Light").isSelected(), "ticked")
	ns.ConfigUI.frame:Hide()
	check(f.lightBtn:IsShown() and f.lightBtn.icon:IsShown() and not f.lightBtn.text:IsShown(), "the switch in the header, a feather")
	check(not f.accent:IsShown() and Plan() == full, "normal mode: the same plan")
	local shopping = Shopping()

	-- 3. the light mode
	f.lightBtn:Click(); WOW.Advance(1)
	check(P.LightMode(p), "a click: light mode")
	check(f.lightBtn.text:IsShown() and f.lightBtn.text.text == "Light" and f.accent:IsShown(), "its label, its line along the top")
	eq(Plan(), tostring(MONGOOSE), "only those marked Light")
	eq(Next(), MONGOOSE, "the button's next")
	eq(R.AfterNext((R.Next())), nil, "nothing after it")
	check(Row(TITANS) and Row(TITANS).data.notLight and Row(TITANS).icon.alpha ~= 1 and Row(TITANS).icon.desaturated, "the flask greyed")
	check(Row(TITANS).name.text:find("5a5a5a") and not Row(MONGOOSE).name.text:find("5a5a5a"), "darker than one only missing")
	check(Tooltip(Row(TITANS)):find("Not in light mode"), "its tooltip says why")
	check(not Tooltip(Row(MONGOOSE)):find("Not in light mode"), "not on the others")
	local click = CreateFrame("Button")
	for i, row in ipairs(T.rows) do if row == Row(TITANS) then click.index = i end end
	ns.RowClicks.PreClick(click, "LeftButton", true)
	eq(click:GetAttribute("type1"), "macro", "a click on its line still uses it")
	check(Tooltip(button):find("Light mode"), "the button's tooltip names the mode")
	eq(Shopping(), shopping, "the shopping and the costs count them all")
	P.SetPreparing(p.id); WOW.Advance(1)
	check(not f.lightBtn:IsShown(), "preparing: no switch")
	eq(#T.PrepRows(p), 4, "every consumable listed")
	check(Row(TITANS) and not Row(TITANS).data.notLight, "none greyed for the mode")
	P.SetPreparing(nil); WOW.Advance(1)
	check(P.LightMode(p) and f.lightBtn.text:IsShown(), "back in light mode")

	-- the widths: a wider font, the title stops before the label
	WOW.charWidth = 12; T.Refresh()
	eq(f.lightBtn:GetWidth(), 5 * 12 + 1 + 8, "the label as wide as written")
	eq(f.title.points.RIGHT[4], -40 - f.lightBtn:GetWidth() - 4, "the title stops before it")
	WOW.charWidth = nil
	-- the title hidden in the settings: back in light mode only
	ns.Look().showTitle = false; T.ApplyLook()
	check(f.title:IsShown() and f.lightBtn:IsShown(), "title hidden: shown in light mode, with its label")
	P.ToggleLight(); WOW.Advance(1)
	check(not f.title:IsShown() and not f.lightBtn:IsShown(), "hidden again in normal mode")
	ns.Look().showTitle = true; T.ApplyLook()
	-- compact
	ns.Look().compact = true; P.ToggleLight(); T.ApplyLook(); WOW.Advance(1)
	check(Row(TITANS).right.text:find("5a5a5a"), "compact: greyed too")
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

	-- 6. in combat: the button follows after the fight
	Preset(TITANS, RUM, MONGOOSE); Entry(MONGOOSE).light = true; Changed()
	local icon = button.icon.texture
	eq(icon, ns.Catalog.Icon(RUM), "normal: the rum")
	WOW.state.combat = true; WOW.Fire("PLAYER_REGEN_DISABLED")
	WOW.chat = {}
	P.ToggleLight(); WOW.Advance(1)
	check(P.LightMode(p) and chatContains("after the fight"), "switched, the chat says when it counts")
	eq(button.icon.texture, icon, "the button unchanged in combat")
	WOW.state.combat = false; WOW.Fire("PLAYER_REGEN_ENABLED"); WOW.Advance(1)
	eq(button.icon.texture, ns.Catalog.Icon(MONGOOSE), "after the fight: the light one")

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
	check(Tooltip(Row(TITANS)):find("Never by the button"), "its tooltip says so")
	for i, row in ipairs(T.rows) do if row == Row(TITANS) then click.index = i end end
	ns.RowClicks.PreClick(click, "LeftButton", true)
	eq(click:GetAttribute("type1"), "macro", "a click on its line uses it")
	check(Shopping():find(tostring(TITANS)), "in the shopping")
	ns.ConfigUI.Show(); ns.ConfigUI.selected = p.id; ns.ConfigUI.Refresh()
	check(Menu(TITANS).info.text:find("Never by the button"), "said on the editor's line")
	WOW.MenuClick("Never by the button")
	check(Entry(TITANS).manual == nil, "unticked from the menu")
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
	local text, lines = Tooltip(button)
	local names = {}
	for _, l in ipairs(lines) do names[#names + 1] = l:match("^(.-) = ") end
	eq(table.concat(names, ", "), table.concat({ ns.Catalog.Name(RUM), ns.Catalog.Name(MONGOOSE), ns.Catalog.Name(SUPREME) }, ", "),
		"in order, the second flask left out")
	check(text:find("3 consumables, about " .. ns.Auction.ShortMoney(125000), 1, true), "the total: " .. text)
	ns.db.vendorPrices[MONGOOSE] = nil
	check(Tooltip(button):find(ns.Auction.ShortMoney(105000) .. "+", 1, true), "a price missing: +")
	P.ToggleLight()
	text = Tooltip(button)
	check(text:find("1 consumable, about", 1, true) and not text:find(ns.Catalog.Name(SUPREME), 1, true), "light: its own only")
	ns.db.vendorPrices = {}
	check(not Tooltip(button):find("about"), "no price: no total")

	-- the key
	check(BINDING_NAME_SHCONSUMS_LIGHT == "Light mode on or off", "the key's name in the game's window")
	check(not chatContains("error in"), "no error caught by SafeCall")
end
