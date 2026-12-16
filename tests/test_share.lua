-- A preset as a line of text and back (Share.lua).
local MONGOOSE, STONE, TRINKET = 13452, 12404, 19950

function RUN()
	login()
	local ns = ShConsums
	local S, P = ns.Share, ns.Presets
	local p = P.New("Raid; MC | BWL")
	p.icon = "Interface\\Icons\\INV_Potion_62"
	p.cond = { instance = { raid = true }, size = { [20] = true, [40] = true }, places = { ["inst:409"] = true } }
	P.AddItem(p, MONGOOSE).want = 7
	local stone = P.AddItem(p, STONE); stone.want, stone.slot = 3, "mh"
	local off = P.AddItem(p, TRINKET); off.want = 1; off.off = true
	p.items[1].light, stone.light, stone.manual = true, true, true
	local line = S.Encode(p)
	check(line:sub(1, 5) == "SHC1;" and not line:find("|", 1, true), "a line without pipes: " .. line)
	check(not line:find("409"), "the places are not exported")

	local data = assert(S.Decode("  " .. line .. "  "))
	eq(data.name, "Raid; MC | BWL", "name back")
	check(data.icon == p.icon and data.auto == true and data.class == "DRUID", "icon, auto, class back")
	check(data.cond.instance.raid and data.cond.size[20] and data.cond.size[40] and not data.cond.places, "conditions back, no places")
	eq(#data.items, 3, "three consumables")
	check(data.items[1].want == 7 and data.items[2].slot == "mh" and data.items[3].off, "want, hand, disabled back")
	check(line:find("13452.7.l,", 1, true) and line:find("12404.3.mln,", 1, true), "the marks written: " .. line)
	check(data.items[1].light and not data.items[1].manual and data.items[2].light and data.items[2].manual and not data.items[3].light, "the marks back")
	check(S.Decode("SHC1;n;DRUID;;1;;13452.5.zq").items[1].want == 5, "an unknown flag ignored, as older versions do")

	local q = S.Import(data)
	check(q ~= p and q.name == "Raid; MC | BWL (imported)", "a new preset, its name taken: " .. q.name)
	check(q.scope == nil and q.creator == ns.CharKey() and q.class == "DRUID", "this character's, shared with its class")
	local name = q.name
	q.name = p.name
	eq(S.Encode(q), line, "same line")
	q.name = name

	-- broken or foreign lines
	check(not S.Decode("hello"), "not a preset")
	check(not S.Decode("SHC1;a;b"), "cut")
	check(not S.Decode("SHC1;n;DRUID;;1;;12a.3"), "unreadable consumables")
	local unk = assert(S.Decode("SHC1;n;ROGUE;;1;;13452.5,123456.2"))
	check(#unk.items == 1 and unk.unknown[1] == 123456, "an unknown item left out")
	local sum = S.Summary(unk)
	check(sum:find("Made for") and sum:find("1 unknown item"), "the summary warns: " .. sum)

	-- the menus
	ns.ConfigUI.Show()
	ns.ConfigUI.selected = p.id
	ns.ConfigUI.Refresh()
	ShConsumsConfig.presetBtn:Click()
	check(WOW.MenuEntry("Export...") and WOW.MenuEntry("Import..."), "Export and Import in the presets menu")
	local n = #P.Mine()
	ns.ConfigUI.ImportPreset(line)
	local w = ShConsumsImport
	check(w and w:IsShown() and w.name.text == "Raid; MC | BWL", "the import window shows the preset")
	check(w.activation.text:find("Raid instance") and w.activation.text:find("Automatic"), "its activation: " .. w.activation.text)
	eq(w.itemsHead.text, "Consumables (3)", "its consumables counted")
	check(w.rows[2].note.text:find("main hand") and w.rows[3].note.text:find("disabled") and w.rows[1].count.text == "x7", "hand, disabled, count")
	check(w.rows[1].note.text:find("Light") and w.rows[2].note.text:find("Never by the button"), "the marks")
	eq(#P.Mine(), n, "nothing imported before Import")
	w.import:Click()
	check(not w:IsShown(), "the window closes")
	eq(#P.Mine(), n + 1, "imported from the window")
	local sel = P.Get(ns.ConfigUI.selected)
	check(sel and sel ~= p and sel ~= q and sel.name:find("imported"), "and selected: " .. tostring(sel and sel.name))
	RUN_WOWSIMS()
end

-- a WoWSims JSON export (Export > JSON)
function RUN_WOWSIMS()
	local ns = ShConsums
	local json = [[{
  "player": {
    "name": "Player",
    "class": "ClassDruid",
    "consumables": {
      "flaskId": 13511,
      "foodId": 21023,
      "mhImbueId": 12404,
      "potions": [13444, 13446],
      "elixirIds": [13452, 9187],
      "extraIds": [999999],
      "offensivePotId": 13442,
      "swapMhImbueId": 12643
    },
    "equipment": { "items": [ { "id": 1 } ] }
  }
}]]
	local data = assert(ns.Share.Decode(json))
	eq(data.name, "WoWSims Druid", "named after its class")
	eq(data.class, "DRUID", "its class")
	local ids = {}
	for _, e in ipairs(data.items) do ids[#ids + 1] = e.id .. (e.slot or "") end
	eq(table.concat(ids, ","), "13511,21023,12404auto,13452,9187,13442", "the chosen consumables, in order, not the lists of every potion nor the swap")
	check(data.unknown[1] == 999999, "an unknown item left out")
	local p = ns.Share.Import(data)
	check(p.items[1].want and p.items[1].want > 0, "a count to keep set")
	check(not ns.Share.Decode('{"player": {"class": "ClassDruid"}}'), "no consumables: said so")
	-- the paste window: several lines
	ns.ConfigUI.ImportPreset()
	local w = ShConsumsPaste
	check(w and w:IsShown(), "paste window")
	w.box:SetText(json)
	w.ok:Click()
	check(ShConsumsImport:IsShown() and ShConsumsImport.name.text == "WoWSims Druid", "then the import window")
end
