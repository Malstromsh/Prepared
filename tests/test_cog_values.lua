-- The cogs' numbered choices (lines, scale, size): one entry with its value, the
-- choices in its submenu, which stays open and writes the new value in the
-- entry; the cogs' submenus open toward the middle of the screen.
function RUN()
	login()
	local ns = ShConsums
	local p = ns.Presets.New("Raid")
	ns.Presets.AddItem(p, 13452)
	WOW.state.bags[13452] = 1
	ns.TrackerUI.Refresh()
	MenuResponse = { Refresh = "refresh", CloseAll = "close" }
	local t = ShConsumsTracker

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
	-- the entry's description (its initializers), found by its text
	local function Description(text, list)
		for _, d in ipairs(list or WOW.lastMenu.children or {}) do
			if d.entry and d.entry.text == text then return d end
			local found = d.children and Description(text, d.children)
			if found then return found end
		end
	end
	-- drawn as the game does: its text, then the initializers
	local function Draw(text)
		local d = Description(text)
		local frame = CreateFrame("Button")
		frame.fontString = frame:CreateFontString()
		frame.fontString:SetPoint("LEFT", frame, "LEFT", 0, 0)
		frame.fontString:SetText(text)
		frame.AttachTexture = function(self) self.spacer = self:CreateTexture(); return self.spacer end
		for _, fn in ipairs(d.initializers or {}) do eq(fn(frame, d, CreateFrame("Frame")), nil, text .. ": its size left to the game") end
		return frame
	end

	-- each cog: the entry, its value, its choices; a pick
	local function Check(open, label, value, choices, pick, after, applied)
		open()
		local text = label .. "   " .. value
		local e = Entry(text)
		check(e and e.kind == "button", label .. ": one entry with its value")
		check(not Entry(label), label .. ": no title")
		eq(Radios(text), table.concat(choices, " "), label .. ": its choices in its submenu")
		local frame = Draw(text)
		local widest, fs = 0, frame:CreateFontString()
		for _, c in ipairs(choices) do fs:SetText(label .. "   " .. c); widest = math.max(widest, fs:GetStringWidth()) end
		eq(frame.fontString.text, text, label .. ": its own value drawn")
		eq(frame.spacer and frame.spacer.width, widest, label .. ": measured for the widest value")
		eq(Pick(text, pick), "refresh", label .. ": stays open")
		eq(frame.fontString.text, label .. "   " .. after, label .. ": the entry follows")
		check(applied(), label .. ": applied")
		open()
		check(Entry(label .. "   " .. after), label .. ": reopened with it")
	end
	local look = ns.Look()
	local function Tracker() t.gear:Click() end
	Check(Tracker, "Lines while preparing", "15", { "10", "15", "20", "All" }, "All", "All", function() return look.prepLines == 0 end)
	Check(Tracker, "Scale", "100%", { "80%", "90%", "100%", "110%", "120%" }, "110%", "110%", function() return look.scale == 1.1 end)
	check(not Entry("Content") and not Entry("Appearance"), "the tracker: no title over one entry")
	-- a scale set by the slider: its value, among the choices
	look.scale = 1.05; ns.ConfigUI.LookChanged()
	Tracker()
	check(Entry("Scale   105%"), "the slider's value in the entry")
	eq(Radios("Scale   105%"), "80% 90% 100% 105% 110% 120%", "and among the choices")
	look.scale = 1; ns.ConfigUI.LookChanged()

	ns.settings.rebuffPlacement = "free"
	local function Button() ShConsumsRebuff.header.gear:Click() end
	Button()
	Check(Button, "Size", "40 px", { "32 px", "40 px", "48 px", "56 px", "64 px" }, "56 px", "56 px", function() return look.rebuffSize == 56 end)
	check(Entry("Appearance") and Entry("Placement") and not Entry("Show next consumable") and not Entry("Side of the tracker"), "the rebuff button: its titles over several entries kept, no other")

	local id
	for k in pairs(ns.RECIPES) do id = k; break end
	ns.CraftUI.Open(id)
	local function Craft() PreparedCraftOrBuy.gear:Click() end
	Check(Craft, "Scale", "100%", { "80%", "90%", "100%", "110%", "120%" }, "90%", "90%", function() return ns.settings.craftScale == 0.9 end)

	WOW.bankOpen = true; WOW.Fire("BANKFRAME_OPENED"); WOW.Advance(1); ns.TransferUI.Open(); WOW.Advance(1)
	local function Bank() PreparedTransfer.gear:Click() end
	Check(Bank, "Lines", "15", { "10", "15", "20", "All" }, "20", "20", function() return ns.settings.transferLines == 20 end)
	Check(Bank, "Scale", "100%", { "80%", "90%", "100%", "110%", "120%" }, "120%", "120%", function() return ns.settings.transferScale == 1.2 end)
	check(not Entry("Mail"), "the Bank window: no title over the bank alt alone")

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
				OpenMenu = function(_, _, _, a) anchor = a; return CreateFrame("Frame") end }
		end,
	}
	for _, m in ipairs({ { t.gear, "Scale   100%" }, { ShConsumsRebuff.header.gear, "Size   56 px" },
		{ PreparedCraftOrBuy.gear, "Scale   90%" }, { PreparedTransfer.gear, "Scale   120%" } }) do
		local cog = m[1]
		cog.GetCenter, cog.GetEffectiveScale = function() return 1800, 1000 end, function() return 1 end
		ns.Widgets.OpenMenu(CreateFrame("Button"), function() end, true) -- whatever was open, closed
		cog:Click()
		check(anchor[1] == "TOPRIGHT" and anchor[2] == cog, m[2] .. ": the menu to the left of its cog")
		local d = Description(m[2])
		local frame = Draw(m[2])
		frame.arrow = nil
		local first = d.children[1]
		local menu = CreateFrame("Frame")
		for _, fn in ipairs(first.initializers or {}) do fn(CreateFrame("Button"), first, menu) end
		check(menu.point and menu.point[1] == "TOPRIGHT" and menu.point[3] == "TOPLEFT", m[2] .. ": its submenu to the left")
		cog.GetCenter = function() return 100, 1000 end
		ns.Widgets.OpenMenu(CreateFrame("Button"), function() end, true)
		cog:Click()
		check(anchor[1] == "TOPLEFT", m[2] .. ": on the left, to the right")
		cog.GetCenter, cog.GetEffectiveScale = nil, nil
	end
end
