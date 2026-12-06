-- The search beside Add consumable: a few letters, the list, a click or Enter adds.
function RUN()
	login()
	local ns = ShConsums
	local found = ns.Catalog.Search("mong")
	check(#found >= 1 and found[1].id == 13452, "\"mong\": the Mongoose first")
	eq(#ns.Catalog.Search("m"), 0, "one letter: nothing")
	-- the utility potions WoWSims does not have
	local fap = ns.Catalog.Search("free action")
	check(#fap == 1 and fap[1].id == 5634 and fap[1].k == "potion", "Free Action Potion")
	check(ns.Catalog.Get(3387) and ns.Catalog.Get(20008), "Limited Invulnerability, Living Action")
	local listed = false
	for _, c in ipairs(ns.Catalog.List("potion", false, false)) do if c.id == 5634 then listed = true end end
	check(listed, "in the picker's potions at level 60")
	check(#ns.Catalog.Search("elixir") <= 10, "at most ten")
	for _, c in ipairs(ns.Catalog.Search("healthstone")) do
		check(not ns.Catalog.IsHealthstone(c.id), "no healthstone")
	end
	-- the name in the client's language too
	local nameByID = C_Item.GetItemNameByID
	C_Item.GetItemNameByID = function(id) if id == 13452 then return "Élixir de la mangouste" end return nameByID(id) end
	found = ns.Catalog.Search("mangouste")
	check(#found >= 1 and found[1].id == 13452, "the French name found")
	C_Item.GetItemNameByID = nameByID

	local p = ns.Presets.New("Raid")
	ns.ConfigUI.Toggle()
	ns.ConfigUI.selected = p.id
	ns.ConfigUI.Refresh()
	local f = ShConsumsConfig
	f.itemBox:SetFocus()
	f.itemBox:SetText("mong")
	f.itemBox.scripts.OnTextChanged(f.itemBox)
	check(f.search and f.search:IsShown(), "the list under the box")
	check(f.search.rows[1].id == 13452, "the Mongoose on its first line")
	-- Enter: the first one added
	f.itemBox.scripts.OnEnterPressed(f.itemBox)
	eq(p.items[1] and p.items[1].id, 13452, "Enter adds it")
	check(not f.search:IsShown(), "the list closed")
	-- in the preset now: greyed, a click does nothing
	f.itemBox:SetFocus()
	f.itemBox:SetText("mong")
	f.itemBox.scripts.OnTextChanged(f.itemBox)
	check(f.search.rows[1].inPreset, "already in the preset: greyed")
	f.search.rows[1].scripts.OnClick(f.search.rows[1])
	eq(#p.items, 1, "not added twice")
	-- a number: an item ID, no list
	f.itemBox:SetText("13510")
	f.itemBox.scripts.OnTextChanged(f.itemBox)
	check(not f.search:IsShown(), "an ID: no list")
	f.itemBox.scripts.OnEnterPressed(f.itemBox)
	eq(#p.items, 2, "the ID added")
end
