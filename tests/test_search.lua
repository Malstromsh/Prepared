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

	-- smarter: every word in the name, the kind or the stats
	local function Has(list, id) for _, c in ipairs(list) do if c.id == id then return true end end end
	local function All(list, test) for _, c in ipairs(list) do if not test(c) then return false end end return #list > 0 end
	local S = ns.Catalog.Search
	found = S("elixir str", 30)
	check(All(found, function(c) return c.k == "elixir" and (c.s or ""):find("Strength") end), "elixir str: Strength elixirs only")
	check(Has(found, 9206), "Elixir of Giants among them")
	found = S("food agi", 40)
	check(Has(found, 250069) and Has(found, 250072), "food agi: Flank au Poivre and Swiftstrike Steak")
	check(All(found, function(c) return c.k == "food" end), "food agi: foods only")
	found = S("sp", 40)
	check(Has(found, 13454) or #found > 0, "sp: something")
	check(Has(S("elixir sp", 40), 13454), "elixir sp: Greater Arcane Elixir")
	for _, c in ipairs(S("elixir sp", 40)) do
		check(c.k == "elixir" and (c.s or ""):lower():find("spell power"), "elixir sp: spell power, not spirit: " .. c.n)
	end
	found = S("flask", 20)
	check(Has(found, 13510), "flask: the Flask of the Titans")
	found = S("potion fire", 20)
	check(Has(found, 6049), "potion fire: Fire Protection Potion")
	-- the names first, as before
	found = S("mongoose")
	eq(found[1].id, 13452, "mongoose: the Mongoose first")
	eq(S("mong")[1].id, 13452, "mong: as before")
	found = S("str", 30)
	check(found[1].n:lower():find("str"), "str: names holding it first (" .. found[1].n .. ")")
	eq(#S("zz qq"), 0, "nothing for nonsense")
	-- the client's words: French stat and kind labels
	found = S("élixirs force", 30)
	check(All(found, function(c) return c.k == "elixir" end) or #found == 0, "French words: no wrong kind")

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
	-- the box left (a click in the world): the list stays
	f.itemBox:ClearFocus()
	f.itemBox.scripts.OnEditFocusLost(f.itemBox)
	WOW.Advance(1)
	check(f.search:IsShown(), "the list stays when the box loses the focus")
	-- its cross: closed, the text cleared
	f.search.close:Click()
	check(not f.search:IsShown() and f.itemBox:GetText() == "", "the cross closes it and clears the text")
	-- another tab: gone with the Presets tab
	f.itemBox:SetText("mong"); f.itemBox.scripts.OnTextChanged(f.itemBox)
	check(f.search:IsShown(), "shown again")
	check(f.search:GetParent() == f.itemBox:GetParent(), "on the Presets tab")
	f.itemBox:SetFocus()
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
