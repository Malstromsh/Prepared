-- The chat: what the interface shows is never written there too. Failures,
-- refusals and the answers to the commands that ask for something are.
local MONGOOSE, TITANS, STEW, HEALTHSTONE = 13452, 13510, 250068, 9421

function SETUP()
	for _, id in ipairs({ MONGOOSE, TITANS, STEW }) do WOW.state.bags[id] = 5 end
end

-- what fn writes in the chat
local function Said(fn)
	WOW.chat = {}
	fn()
	WOW.Advance(15) -- the delayed ones too (the answer to a link: 10 s)
	return table.concat(WOW.chat, "\n")
end
local function Quiet(what, fn) eq(Said(fn), "", "nothing in the chat: " .. what) end
local function Says(what, pattern, fn)
	local text = Said(fn)
	check(text:find(pattern), "said: " .. what .. " (got: " .. text .. ")")
end

function RUN()
	Quiet("a new install", login)
	local ns = ShConsums
	local P, T = ns.Presets, ns.TrackerUI
	local function Run(cmd) return function() ns.Commands.Run(cmd) end end
	check(ns.Commands.welcome and ns.Commands.welcome:IsShown(), "the welcome window instead")
	ns.Commands.welcome:Hide()

	-- presets: changing, forced, from WoWSims, imported
	local raid, farm = P.New("Raid"), P.New("Farm")
	raid.auto, farm.auto = true, false
	raid.cond = { instance = { raid = true } }
	P.AddItem(raid, TITANS); P.AddItem(raid, MONGOOSE); P.AddItem(farm, STEW)
	for _, e in ipairs(raid.items) do e.want = 20 end
	P.Changed()
	Quiet("entering a raid", function()
		WOW.GoTo(nil, { id = 409, name = "Molten Core", type = "raid", max = 40 })
	end)
	eq(P.Active(), raid, "its preset on")
	Quiet("back in the world", function() WOW.GoTo(1453) end)
	eq(P.Active(), nil, "no preset there")
	Quiet("/prep force", Run("force farm"))
	eq(P.Active(), farm, "forced")
	Quiet("/prep auto", Run("auto"))
	Says("/prep force, no such preset", "no preset named", Run("force nothing"))
	Quiet("a preset from WoWSims", function() ns.ConfigUI.StartFromWowSims(P.WowSimsForClass()[1]) end)
	Quiet("an import", function()
		ns.ConfigUI.ImportPreset(ns.Share.Encode(raid))
		ShConsumsImport.import:Click()
	end)
	Says("an import refused", "cannot import this preset", function() ns.ConfigUI.ImportPreset("nonsense") end)
	Says("a healthstone refused", "healthstones are not in presets", function() P.AddItem(raid, HEALTHSTONE) end)

	-- preparing, ended by an instance
	P.Force(raid.id)
	ns.ConfigUI.selected = raid.id
	Quiet("/prep shop", Run("shop"))
	eq(P.Preparing(), raid, "preparing")
	Quiet("/prep shop again", Run("shop"))
	eq(P.Preparing(), nil, "stopped")
	P.SetPreparing(raid.id)
	Quiet("a preparation ended by an instance", function()
		WOW.GoTo(nil, { id = 409, name = "Molten Core", type = "raid", max = 40 })
	end)
	eq(P.Preparing(), nil, "over")
	WOW.GoTo(1453)

	-- the bank: in the tracker, away from the capitals too while it is open
	T.Place()
	T.InCapital = function() return false end
	T.Refresh()
	eq(T.footerTip, nil, "no shopping line outside a capital")
	ns.char.bank = {}
	local count = C_Item.GetItemCount or GetItemCount
	local function WithBank(id, bank, ...) return count(id, bank, ...) + (bank and id == MONGOOSE and 10 or 0) end
	if C_Item.GetItemCount then C_Item.GetItemCount = WithBank else GetItemCount = WithBank end
	Quiet("the bank opened", function() WOW.bankOpen = true; WOW.Fire("BANKFRAME_OPENED") end)
	check((T.footerTip or ""):find("1 in bank"), "the tracker's shopping line: " .. tostring(T.footerTip))
	check(T.frame.prepBtn:IsShown(), "with Prepare")
	Quiet("the bank closed", function() WOW.bankOpen = false; WOW.Fire("BANKFRAME_CLOSED") end)
	eq(T.footerTip, nil, "gone with the bank")

	-- hidden and shown, by the minimap button or the commands
	-- Key only without a key: refused, said with a link to the key
	Says("/prep button without a key", "no rebuff key yet.*|Haddon:ShConsums:open:rebuff:bindKey|h", Run("button"))
	check(not ns.ButtonHidden(), "the button kept")
	SetBinding("F", ns.Rebuff.COMMAND)
	Quiet("the minimap button's menu, Key only from Settings", function()
		ns.Minimap.OnClick(nil, "RightButton"); WOW.MenuClick("Show tracker"); ns.SetShowNext("tracker")
	end)
	check(ns.TrackerHidden() and ns.ButtonHidden(), "both hidden")
	Quiet("/prep show", Run("show"))
	check(not ns.TrackerHidden() and ns.ShowNext() == "tracker", "shown, as chosen")
	ns.SetShowNext("button")
	Quiet("/prep hide, then show", function() ns.Commands.Run("hide"); ns.Commands.Run("show") end)
	Quiet("/prep button, twice", function() ns.Commands.Run("button"); ns.Commands.Run("button") end)
	Quiet("/prep reset", Run("reset"))
	Quiet("/prep demo, then off", function() ns.Commands.Run("demo"); ns.Commands.Run("demo off") end)

	-- the light mode: the key, the command
	Says("no consumable marked Light", "marked Light", P.ToggleLight)
	raid.items[1].light = true; P.Changed()
	Quiet("the light mode's key, the header shown", T.LightKey)
	check(P.LightMode(raid), "light")
	-- the key when the header does not show the mode: said, both ways
	local function KeySays(what)
		Says(what .. ", off", "Normal mode", T.LightKey)
		check(not P.LightMode(raid), what .. ": normal")
		Says(what .. ", on", "Light mode", T.LightKey)
		check(P.LightMode(raid), what .. ": light")
	end
	local look = ns.Look()
	look.showTitle = false; T.ApplyLook(); KeySays("title hidden")
	Quiet("title hidden, the command", function() ns.Commands.Run("light"); ns.Commands.Run("light") end)
	look.showTitle = true; look.compact = true; T.ApplyLook(); KeySays("compact")
	look.compact = false; T.ApplyLook()
	P.SetPreparing(raid.id); KeySays("preparing"); P.SetPreparing(nil)
	Quiet("/prep hide", Run("hide")); KeySays("tracker hidden"); Quiet("/prep show", Run("show"))
	Quiet("the key, the header back", function() T.LightKey(); T.LightKey() end)
	Quiet("/prep light", Run("light"))
	check(not P.LightMode(raid), "normal")

	-- the Auctionator list: silent, unless a name never loads
	local made
	Auctionator = { API = { v1 = {
		ConvertToSearchString = function(_, term) return term.searchString end,
		CreateShoppingList = function(_, _, terms) made = terms end,
	} } }
	P.AddItem(raid, STEW).want = 20
	local name = ns.Catalog.GameName
	ns.Catalog.GameName = function(id) return "Item " .. id end
	Quiet("the Auctionator list", function() ns.Auction.ShoppingList(raid) end)
	local all = made and #made or 0
	check(all >= 2, "the list made")
	ns.Catalog.GameName = function(id) return id ~= STEW and "Item " .. id or nil end
	made = nil
	Says("a name that never loads", "Names not loaded %(item:" .. STEW .. "%): no Auctionator list made", function() ns.Auction.ShoppingList(raid) end)
	eq(made, nil, "no list without it")
	ns.Catalog.GameName = name
	Auctionator = nil

	-- a preset's link: silent while asking, its failure said
	local text = Said(function() ns.Link.Request("Friend-Bite", "Raid") end)
	check(text:find("no answer from Friend") and not text:find("asking"), "a link: only the missing answer (got: " .. text .. ")")

	-- characters
	ns.db.chars["Old-Bite"] = { name = "Old", realm = "Bite", class = ns.char.class }
	Quiet("/prep rename", Run("rename Old"))
	ns.db.chars["Gone-Bite"] = { name = "Gone", realm = "Bite", class = "MAGE" }
	Quiet("/prep forget", Run("forget Gone"))
	Says("/prep forget, no such character", "no other character named", Run("forget Gone"))

	-- the commands that ask for something answer
	for cmd, answer in pairs({ list = "shopping list for Raid", status = "preset: Raid", help = "/prep shop",
		check = "check: ", perf = "no slow moment", ["sims list"] = "WARRIOR" }) do
		Says("/prep " .. cmd, answer, Run(cmd))
	end
	-- the help: a line per command, the new ones in it; options opens the window
	local help = Said(Run("help"))
	check(help:find("/prep minimap: shows or hides the minimap button (alias: mmb)", 1, true)
		and help:find("/prep (or /prep options): opens the window", 1, true) and help:find("/prep help: this list", 1, true), "the help, a line per command")
	local _, lines = help:gsub("/prep", "")
	check(lines >= 17, "17 commands or more: " .. lines)
	ns.ConfigUI.Create():Hide()
	Quiet("/prep options", Run("options"))
	check(ShConsumsConfig:IsShown(), "/prep options opens the window")
end
