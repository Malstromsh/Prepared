-- Tracker panel and configuration window, driven through the mock.
local MONGOOSE, SQUID = 13452, 13928

function SETUP()
	WOW.items[MONGOOSE] = { name = "Elixir of the Mongoose" }
	WOW.state.bags[MONGOOSE] = 0
end

function RUN()
	login()
	local ns = ShConsums
	local tracker = ShConsumsTracker
	check(tracker ~= nil, "tracker created")
	eq(tracker:GetParent(), CharacterFrame, "docked to the character sheet")

	-- config window
	ns.Commands.Run("")
	local f = ShConsumsConfig
	check(f:IsShown(), "/shc opens the editor")
	check(f.none:IsShown(), "no preset yet")
	f.new:Click()
	local p = ns.Presets.Mine()[1]
	check(p ~= nil and ns.ConfigUI.selected == p.id, "New selects the preset")
	check(not f.none:IsShown(), "editor shown")

	-- rename
	f.nameBox:SetText("Raid feral")
	f.nameBox.scripts.OnEnterPressed(f.nameBox)
	eq(p.name, "Raid feral", "renamed")

	-- condition menus
	f.condInstance:Click()
	WOW.MenuClick("Raid instance")
	check(p.cond.instance and p.cond.instance.raid, "instance condition set")
	f.condSize:Click()
	WOW.MenuClick("20 players")
	check(p.cond.size and p.cond.size[20], "size condition set")
	WOW.Advance(1)
	eq(f.condSize.text, "20 players", "size button text")
	f.condPlaces:Click()
	check(WOW.MenuEntry("Here: Searing Gorge") ~= nil, "places menu offers here")

	-- picker
	f.add:Click()
	check(WOW.MenuEntry("For: Physical damage, Tank") ~= nil, "picker shows the roles")
	check(WOW.MenuEntry("Brilliant Wizard Oil") == nil, "caster oil not offered")
	local header = WOW.MenuEntry("Critical Strike")
	check(header and header.kind == "title" and header.parent:find("^Elixirs"), "elixirs split by stat headers")
	eq(WOW.MenuEntry("Elixir of the Mongoose").parent, header.parent, "elixir right under the kind")
	check(WOW.MenuEntry("Elixir of Minor Agility") == nil, "lower ranks hidden")
	local menus = WOW.menuCount or 0
	WOW.MenuClick("Show lower ranks")
	WOW.Advance(0.1)
	check(WOW.MenuEntry("Elixir of Minor Agility") ~= nil, "menu rebuilt with the lower ranks")
	WOW.MenuClick("Show lower ranks")
	WOW.Advance(0.1)
	check(WOW.MenuEntry("Elixir of Minor Agility") == nil, "menu rebuilt without them")
	WOW.MenuClick("Elixir of the Mongoose")
	eq(#p.items, 1, "item added from the picker")
	f.add:Click()
	WOW.MenuClick("Grilled Squid")
	WOW.Advance(1)
	local row = ns.ConfigUI.itemRows[1]
	check(row:IsShown() and row.name.text == "Elixir of the Mongoose", "item row")
	row.want:SetText("4")
	row.want.scripts.OnEnterPressed(row.want)
	eq(p.items[1].want, 4, "carry count saved")
	WOW.Advance(1)
	check(f.shop.text:find("0/2 ready") and f.shop.text:find("2 to get"), "shopping summary: " .. tostring(f.shop.text))

	-- an item turned off stays in the list but is ignored
	row.on:SetChecked(false); row.on:Click()
	check(p.items[1].off, "item turned off")
	WOW.Advance(1)
	check(row.info.text:find("not in use"), "row shows it")
	check(f.shop.text:find("0/1 ready"), "not counted in shopping: " .. tostring(f.shop.text))
	eq(#ns.Tracker.Rows(p), 1, "not tracked")
	row.on:SetChecked(true); row.on:Click()
	check(not p.items[1].off, "turned back on")

	-- an item dragged from the bags onto the list
	WOW.cursorItem = 13928 + 0
	WOW.cursorItem = 12451 -- Juju Power
	f.drop.scripts.OnReceiveDrag(f.drop)
	eq(p.items[3].id, 12451, "item dropped on the list")
	check(WOW.cursorItem == nil, "cursor cleared")
	WOW.cursorItem = 12460 -- Juju Might, dropped on the item box
	f.itemBox.scripts.OnReceiveDrag(f.itemBox)
	eq(p.items[4].id, 12460, "item dropped on the box")
	ns.Presets.RemoveItem(p, 4); ns.Presets.RemoveItem(p, 3)

	-- picker entries carry the icon, not the stats
	f.add:Click()
	local entry = WOW.MenuEntry("Elixir of the Grizzly")
	check(entry.text:find("|T") and not entry.text:find("Strength"), "picker text: icon and name")

	-- typed item id
	f.itemBox:SetText("|cffffffff|Hitem:777777::::|h[Thing]|h|r")
	f.itemAdd:Click()
	eq(p.items[3].id, 777777, "item added from a link")

	-- active preset menu and tracker
	f.mode:Click()
	WOW.MenuClick("Force: Raid feral")
	eq(ns.Presets.Active(), p, "forced from the menu")
	CharacterFrame:Show()
	ns.TrackerUI.Refresh()
	eq(tracker.title.text, "Raid feral", "tracker title")
	local r1 = ns.TrackerUI.rows[1]
	check(r1:IsShown() and r1.desaturated ~= true, "row shown")
	check(r1.right.text:find("x0"), "missing elixir shows the bag count")
	check(tracker.footer:IsShown(), "shopping footer")

	WOW.state.auras[17538] = { expirationTime = WOW.now + 600 }
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1.5)
	check(r1.right.text:find("9:5%d"), "time left shown: " .. tostring(r1.right.text))

	-- options: floating tracker
	f.options:Click()
	WOW.MenuClick("Floating")
	eq(tracker:GetParent(), UIParent, "floating tracker")
	f.options:Click()
	WOW.MenuClick("Caster damage")
	check(ns.char.roles and ns.char.roles.C and ns.char.roles.P, "role added by hand")

	-- delete needs shift
	f.delete:Click()
	eq(#ns.Presets.Mine(), 1, "delete without shift refused")
	WOW.shift = true
	f.delete:Click()
	eq(#ns.Presets.Mine(), 0, "shift-delete")
	WOW.Advance(1)
	check(f.none:IsShown(), "empty again")
end
