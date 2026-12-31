-- The cogs' entries with a submenu (lines, scale, size, the rebuff button's
-- side and alignment): the label on the left, the value in
-- grey on the right, in one column for the menu, never touching; the choices in the
-- submenu without the entry's context, which stays open and writes the new
-- value; the cogs' submenus open toward the middle of the screen.
function RUN()
	login()
	local ns = ShConsums
	local p = ns.Presets.New("Raid")
	ns.Presets.AddItem(p, 13452)
	WOW.state.bags[13452] = 1
	ns.TrackerUI.Refresh()
	MenuResponse = { Refresh = "refresh", CloseAll = "close" }
	local t = ShConsumsTracker
	local GAP = 16

	local function Entry(text)
		for _, e in ipairs(WOW.lastMenu.entries) do if e.text == text then return e end end
	end
	local function Radios(parent)
		local out = {}
		for _, e in ipairs(WOW.lastMenu.entries) do
			if e.kind == "radio" and e.parent == parent then out[#out + 1] = e.text end
		end
		return table.concat(out, " ")
	end
	local function Pick(parent, text)
		for _, e in ipairs(WOW.lastMenu.entries) do
			if e.kind == "radio" and e.parent == parent and e.text == text then return e.setSelected(e.data) end
		end
		error("no choice " .. text .. " under " .. parent)
	end
	local function Width(text)
		local fs = CreateFrame("Frame"):CreateFontString()
		fs:SetText(text)
		return fs:GetStringWidth()
	end

	-- each entry: its label, its value, its choices; a pick
	local function Check(open, label, value, choices, pick, applied)
		open()
		local e = Entry(label)
		check(e and e.kind == "button", label .. ": one entry")
		eq(Radios(label), table.concat(choices, " "), label .. ": its choices in its submenu")
		local frame, d = WOW.DrawEntry(label)
		for _, fn in ipairs(d.initializers) do eq(fn(frame, d, CreateFrame("Frame")), nil, label .. ": its size left to the game") end
		frame = WOW.DrawEntry(label)
		eq(frame.fontString.text, label, label .. ": the label alone on the left")
		local v = frame.value
		eq(v and v.text, value, label .. ": its value")
		check(v.color and v.color[1] < 1 and v.color[1] == v.color[2], label .. ": in grey")
		-- from the label's left, not the entry's right edge (the game measures the entry)
		check(v.point[1] == "RIGHT" and v.point[2] == frame.fontString and v.point[3] == "LEFT", label .. ": from the label")
		local widest = 0
		for _, c in ipairs(choices) do widest = math.max(widest, Width(c)) end
		check(v.point[4] >= Width(label) + GAP + widest, label .. ": room for the widest value, never touching")
		eq(frame.spacer.width, v.point[4], label .. ": the entry as wide as its column")
		eq(v.width, widest + 2, label .. ": its value as wide as its widest, whatever the pool left")
		eq(v.justifyH, "RIGHT", label .. ": right-justified")
		-- as in the game: the label not fitted yet (no text, 0 wide), a pooled
		-- font string 3 px wide: the same column, the label left as it is
		local game = CreateFrame("Button")
		game.fontString = game:CreateFontString()
		game.fontString.GetStringWidth = function() return 0 end
		game.AttachTexture = function(self) self.spacer = self:CreateTexture(); return self.spacer end
		game.AttachFontString = function(self) self.value = self:CreateFontString(); self.value:SetWidth(3); return self.value end
		for _, fn in ipairs(d.initializers) do fn(game, d, CreateFrame("Frame")) end
		eq(game.value.point[4], v.point[4], label .. ": the label unmeasured, the same column")
		eq(game.value.width, widest + 2, label .. ": the pool's width replaced")
		eq(game.fontString.text, nil, label .. ": the label's text left to the game")
		eq(Pick(label, pick), "refresh", label .. ": stays open")
		eq(game.value.text, pick, label .. ": the entry follows (its latest drawing)")
		check(applied(), label .. ": applied")
		open()
		eq(WOW.MenuValue(label), pick, label .. ": reopened with it")
	end
	local look = ns.Look()
	local function Tracker() t.gear:Click() end
	Check(Tracker, "Lines while preparing", "15", { "10", "15", "20", "All" }, "All", function() return look.prepLines == 0 end)
	Check(Tracker, "Scale", "100%", { "80%", "90%", "100%", "110%", "120%" }, "110%", function() return look.scale == 1.1 end)
	check(not Entry("Content") and Entry("Appearance").kind == "title", "the tracker: Appearance over compact and scale, no title over one entry")
	-- the list's growth, under the lock; compact, its grid direction instead
	Check(Tracker, "Growth direction", "Up", { "Up", "Down" }, "Down", function() return look.grow == "down" end)
	local function Index(text)
		-- the lock's label after its padlock
		for i, e in ipairs(WOW.lastMenu.entries) do if type(e.text) == "string" and e.text:sub(-#text) == text and not e.parent then return i end end
	end
	check(Index("Growth direction") == Index("Lock tracker") + 1, "the growth just under the lock")
	check(not Entry("Grid direction"), "a list: no grid direction")
	Pick("Growth direction", "Up")
	check(look.grow == "up", "back upwards")
	look.compact = true; ns.ConfigUI.LookChanged()
	local dirs = {}
	for _, c in ipairs(ns.ConfigUI.LOOK_CHOICES.compactDir) do dirs[#dirs + 1] = c[2] end
	-- its words too long for a value beside it: the radio alone shows it
	Tracker()
	eq(Entry("Grid direction").kind, "button", "grid direction: one entry")
	eq(Radios("Grid direction"), table.concat(dirs, " "), "grid direction: its choices in its submenu")
	eq(WOW.DrawEntry("Grid direction").value, nil, "grid direction: no value beside it")
	eq(Pick("Grid direction", "Right, then Up"), "refresh", "grid direction: stays open")
	eq(look.compactDir, "rightup", "grid direction: applied")
	check(not Entry("Growth direction"), "compact: no growth direction")
	check(Index("Grid direction") == Index("Compact layout") + 1, "the grid direction under Compact layout")
	look.compact, look.compactDir = false, nil; ns.ConfigUI.LookChanged()
	Tracker()
	local column = math.max(Width("Lines while preparing") + GAP + Width("All"), Width("Scale") + GAP + Width("120%"),
		Width("Growth direction") + GAP + Width("Down"))
	eq(WOW.DrawEntry("Lines while preparing").value.point[4], column, "one column: the longest label, a gap, the widest value")
	eq(WOW.DrawEntry("Scale").value.point[4], column, "the same for each entry of the menu")
	-- a scale set by the slider: its value, among the choices
	look.scale = 1.05; ns.ConfigUI.LookChanged()
	Tracker()
	eq(WOW.MenuValue("Scale"), "105%", "the slider's value in the entry")
	eq(Radios("Scale"), "80% 90% 100% 105% 110% 120%", "and among the choices")
	look.scale = 1; ns.ConfigUI.LookChanged()

	local function Button() ShConsumsRebuffButton.scripts.PostClick(ShConsumsRebuffButton, "RightButton", false) end
	Check(Button, "Size", "40 px", { "32 px", "40 px", "48 px", "56 px", "64 px" }, "56 px", function() return look.rebuffSize == 56 end)
	Button()
	check(Entry("Appearance").kind == "title" and not Entry("Placement") and not Entry("Side of the tracker")
		and not Entry("Alignment") and not Entry("Show next consumable"),
		"the rebuff button: Appearance over several entries, no placement (a drag), what shows the next one in Settings only")

	local id
	for k in pairs(ns.RECIPES) do id = k; break end
	ns.CraftUI.Open(id)
	local function Craft() PreparedCraftOrBuy.gear:Click() end
	Check(Craft, "Window scale", "100%", { "80%", "90%", "100%", "110%", "120%" }, "90%", function() return ns.settings.windowScale == 0.9 end)

	-- the Bank window: the tracker's lines (All, set above) and the windows' scale (90%, set by Craft or buy)
	WOW.bankOpen = true; WOW.Fire("BANKFRAME_OPENED"); WOW.Advance(1); ns.TransferUI.Open(); WOW.Advance(1)
	local function Bank() PreparedTransfer.gear:Click() end
	Check(Bank, "Lines while preparing", "All", { "10", "15", "20", "All" }, "20", function() return look.prepLines == 20 end)
	Check(Bank, "Window scale", "90%", { "80%", "90%", "100%", "110%", "120%" }, "120%", function() return ns.settings.windowScale == 1.2 end)
	check(not Entry("Mail"), "the Bank window: no title over the bank alt alone")

	-- the game without room of its own for the value: after the label, grey
	Tracker()
	local frame, d = CreateFrame("Button"), nil
	for _, e in ipairs(WOW.lastMenu.children) do if e.entry.text == "Scale" then d = e end end
	frame.fontString, frame.AttachFontString = frame:CreateFontString(), false
	for _, fn in ipairs(d.initializers) do fn(frame, d) end
	eq(frame.fontString.text, "Scale   |cff999999100%|r", "no room of its own: after the label")

	-- toward the middle of the screen: a cog on the right, its submenus to the left
	UIParent.GetCenter = function() return 960, 540 end
	UIParent.GetEffectiveScale = function() return 1 end
	local create, anchor = MenuUtil.CreateContextMenu, nil
	MenuVariants = { GetDefaultContextMenuMixin = function() return {} end }
	MenuUtil.CreateRootMenuDescription = function() return {} end
	CreateAnchor = function(...) return { ... } end
	Menu = {
		PopulateDescription = function(generator, owner) create(owner, generator) end,
		GetManager = function()
			return { CloseMenus = function() end, IsAnyMenuOpen = function() return false end,
				OpenMenu = function(_, _, _, a)
					anchor = a
					local m = CreateFrame("Frame")
					m.width, m.GetEffectiveScale = 200, function() return 1 end
					return m
				end }
		end,
	}
	-- the tracker's and the rebuff button's beside them (what they change), on
	-- the left without room on the right; the windows' beside them too
	UIParent.GetRight = function() return 1920 end
	local rb = { Click = function() ShConsumsRebuffButton.scripts.PostClick(ShConsumsRebuffButton, "RightButton", false) end }
	for _, m in ipairs({ { t.gear, "Scale", t }, { rb, "Size", ShConsumsRebuff },
		{ PreparedCraftOrBuy.gear, "Window scale", PreparedCraftOrBuy }, { PreparedTransfer.gear, "Window scale", PreparedTransfer } }) do
		local cog, at = m[1], m[3]
		at.GetCenter, at.GetEffectiveScale = function() return 1800, 1000 end, function() return 1 end
		at.GetRight = function() return 1900 end
		ns.Widgets.OpenMenu(CreateFrame("Button"), function() end, true) -- whatever was open, closed
		cog:Click()
		check(anchor[1] == "TOPRIGHT" and anchor[2] == at, m[2] .. ": the menu to the left")
		eq(anchor[3], "TOPLEFT", m[2] .. ": beside its window")
		local f, desc = WOW.DrawEntry(m[2])
		check(f.value.point[2] == f.fontString, m[2] .. ": its value moved with the label")
		local first = desc.children[1]
		local menu = CreateFrame("Frame")
		for _, fn in ipairs(first.initializers or {}) do fn(CreateFrame("Button"), first, menu) end
		check(menu.point and menu.point[1] == "TOPRIGHT" and menu.point[3] == "TOPLEFT", m[2] .. ": its submenu to the left")
		at.GetCenter, at.GetRight = function() return 100, 1000 end, function() return 200 end
		ns.Widgets.OpenMenu(CreateFrame("Button"), function() end, true)
		cog:Click()
		check(anchor[1] == "TOPLEFT", m[2] .. ": on the left, to the right")
		at.GetCenter, at.GetEffectiveScale, at.GetRight = nil, nil, nil
	end
	UIParent.GetRight = nil
end
