-- ShConsums - Commands
-- /cons            open or close the preset editor
-- /cons prep       prepare the preset in the window (else the active one): the tracker lists what to get; again: stop
-- /cons list       shopping list of the active preset in the chat
-- /cons auto       back to the automatic preset
-- /cons force <n>  force the preset named <n> (start of the name is enough)
-- /cons light      the active preset's light mode on or off (its consumables marked Light)
-- /cons status     active preset and where the character is
-- /cons button     turn the rebuff button on or off; /cons reset puts it back in place
-- /cons hide|show  hide or show the tracker and the rebuff button (this character)
local _, ns = ...
local L = ns.L -- the client's language (Locales.lua)
local W = ns.Widgets

local Commands = { name = "Commands" }
ns.Commands = Commands

local function List()
	local p = ns.Presets.Active()
	if not p then return ns.Print(L["no active preset"]) end
	ns.Print(L["shopping list for %s:"], p.name)
	local any = false
	for _, r in ipairs(ns.Presets.Shopping(p)) do
		if r.need > 0 then
			any = true
			local how = {}
			for _, h in ipairs(ns.Presets.HowToGet(r)) do how[#how + 1] = h[1] end
			ns.Print(L["  %s: %d/%d in bags%s"], ns.Catalog.Name(r.id), r.bags, r.want, #how > 0 and (", " .. table.concat(how, ", ")) or "")
		end
	end
	if not any then ns.Print(L["  nothing missing"]) end
end

-- /prep help: one line per command, as DBM's (the hidden ones left out)
local function Help()
	ns.Print(L["commands:"])
	for _, line in ipairs({
		L["/prep (or /prep options): opens the window"],
		L["/prep shop: starts or stops preparing"],
		L["/prep list: what the active preset is missing"],
		L["/prep bank: opens the Bank or Mail window (alias: mail)"],
		L["/prep show, /prep hide: shows or hides the tracker and the rebuff button"],
		L["/prep button: shows or hides the rebuff button"],
		L["/prep minimap: shows or hides the minimap button (alias: mmb)"],
		L["/prep reset: puts the rebuff button back in its place"],
		L["/prep light: turns light mode on or off"],
		L["/prep force <name>: uses this preset everywhere (Always)"],
		L["/prep auto: the presets activate by their conditions again"],
		L["/prep status: the active preset, and where you are"],
		L["/prep check: compares the counts kept with the game's"],
		L["/prep perf: the time the addon takes"],
		L["/prep rename <old name>: a renamed character gets its data back"],
		L["/prep forget <name>: forgets a deleted character"],
		L["/prep about: version, Discord, GitHub"],
		L["/prep help: this list"],
	}) do
		ns.Print("  " .. line)
	end
end

local function Force(name)
	name = (name or ""):lower()
	if name == "" then return ns.Print(L["Usage: /prep force <preset name>"]) end
	for _, p in ipairs(ns.Presets.Mine()) do
		if p.name:lower():sub(1, #name) == name then return ns.Presets.Force(p.id) end
	end
	ns.Print(L["no preset named '%s'"], name)
end

-- What the button would use next in light mode, whatever the mode is: the mode
-- put back at once, nothing drawn.
local function NextInLight(p)
	local modes = ns.char.lightMode
	ns.char.lightMode = { [p.id] = true }
	local ok, err = pcall(ns.Rebuff.Next)
	ns.char.lightMode = modes
	if not ok then error(err, 0) end
end

-- /cons perf: what the addon costs in the game. The game's own measure
-- (C_AddOnProfiler, when the client has it), then each piece timed here.
local function Perf()
	local P, M = C_AddOnProfiler, Enum and Enum.AddOnProfilerMetric
	if P and P.GetAddOnMetric and M then
		local function ms(metric) return tonumber(P.GetAddOnMetric(ns.ADDON, metric)) or 0 end
		ns.Print(L["the game's measure: %.3f ms per frame lately, %.3f this session, peak %.2f ms"],
			ms(M.RecentAverageTime), ms(M.SessionAverageTime), ms(M.PeakTime))
		if P.GetOverallMetric then
			local all = tonumber(P.GetOverallMetric(M.RecentAverageTime)) or 0
			if all > 0 then ns.Print(L["all addons together: %.3f ms per frame lately (this one: %d%%)"], all,
				math.floor(ms(M.RecentAverageTime) / all * 100 + 0.5)) end
		end
	else
		ns.Print(L["this client has no addon profiler: the pieces timed here only"])
	end
	-- the slow moments noted this session (Core: SafeCall)
	if #ns.spikes == 0 then
		ns.Print(L["no slow moment (over 3 ms) noted since the last reload"])
	else
		ns.Print(L["slow moments since the last reload (over 3 ms):"])
		for _, s in ipairs(ns.spikes) do
			ns.Print(L["  %s %s: %.1f ms%s"], s.at, s.label, s.ms, s.combat and L[" (in combat)"] or "")
		end
	end
	if not debugprofilestop then return end
	-- the tracker in the last fight: few redraws expected
	local fight = ns.TrackerUI.lastFight
	if fight then
		ns.Print(L["last fight (%d s): %d tracker redraws, %.1f ms in all, %.2f ms at most"],
			fight.length or (GetTime() - fight.start), fight.redraws, fight.total, fight.max)
	else
		ns.Print(L["no fight since the last reload"])
	end
	local p = ns.Presets.Active()
	local craft = ns.CraftUI.frame
	-- each piece in a frame of its own, a few times at most: timed all in
	-- one frame they made a spike of their own (some 50 ms)
	local pieces = {
		{ L["tracker, each second (timers)"], ns.TrackerUI.Tick, 20 },
		{ L["tracker, full redraw (on an event)"], ns.TrackerUI.Refresh, 1 },
		{ L["buffs read (an aura change)"], function() ns.Tracker.Snapshot() end, 1, true },
		{ L["rebuff button"], ns.Rebuff.Refresh, 1, true },
		-- as before each press, nothing used nor set on the button
		{ L["rebuff button, a press"], function() ns.Tracker.ReadMeal(); ns.Rebuff.Next() end, 1, true },
		{ L["bags read (after a bag change)"], ns.Stock.ScanBags, 1, true },
		{ L["a chat line"], function() ns.Stock.OnWonText("[Trade] WTS") end, 20 },
	}
	if p then
		if ns.Presets.HasLight(p) then
			table.insert(pieces, { L["rebuff button, a press in light mode"], function() NextInLight(p) end, 1, true })
		end
		table.insert(pieces, { L["rebuff button's tooltip"], function() ns.Rebuff.UpcomingPrices(p) end, 1, true })
		table.insert(pieces, { L["Rebuff order preview (a preset changed)"], function() ns.Rebuff.Order(p) end, 1, true })
	end
	if craft and craft:IsShown() then table.insert(pieces, { L["Craft or buy window"], ns.CraftUI.Refresh, 1, true }) end
	ns.Print(L["each piece, once (ms), one per frame:"])
	local i = 0
	local function Next()
		i = i + 1
		local piece = pieces[i]
		if not piece then return ns.TrackerUI.Refresh() end
		if not (piece[4] and ns.InCombat()) then
			local start = debugprofilestop()
			for _ = 1, piece[3] do piece[2]() end
			ns.Print(L["  %s: %.3f ms"], piece[1], (debugprofilestop() - start) / piece[3])
		end
		C_Timer.After(0.1, Next)
	end
	Next()
end

-- /prep demo: characters of the account with presets, to see the Prepare
-- for menu and the counts as a raider would have them (level 60 names of
-- the guild Heresy, WoWSims' setups, raid quantities, a stock partly in the
-- bags, partly in the bank, one consumable in the mail); /prep demo off
-- removes them (a reload does too). Nothing of the real data changes.
local DEMO = {
	{ "Abaddon Everchosen", "WARRIOR", 1, "Protection" }, { "Linnya Vanilla", "MAGE", 8, "DPS" },
	{ "Syanna Healenmousse", "PRIEST", 5, "Healer" }, { "Shin Tonic", "ROGUE", 4, "DPS" },
	{ "Spawkie Swiftarrow", "HUNTER", 3, "DPS" },
}
local FIRE_PROTECTION = 13457 -- Greater Fire Protection Potion: Molten Core and Onyxia
local RAID, DUNGEON = { instance = { raid = true } }, { instance = { dungeon = true } }
-- how many a raider takes, by kind (a flask lasts two hours, a weapon stone
-- one fight in four...)
local DEMO_WANT = { flask = 2, elixir = 10, food = 20, weapon = 6, imbue = 20, scroll = 5, potion = 10, conjured = 10,
	explosive = 10, other = 10, device = 1, herb = 10, bandage = 20 }
local function DemoWant(id)
	local c = ns.Catalog.Get(id)
	if not c then return 5 end
	local unique = ns.Catalog.UniqueCount(id)
	if unique then return unique end -- a healthstone: one carried
	if c.extra then return 3 end -- Free Action, Limited Invulnerability: a few, for some bosses
	if ns.Catalog.Section(c) == "Blasted Lands buffs (one of each)" then return 3 end
	if c.k == "food" and ns.Catalog.Stacks(id) then return 10 end -- rums, Dragonbreath Chili
	return DEMO_WANT[c.k] or 5
end
-- a dungeon run: food, and the potions that heal or give mana
local function ForDungeons(id)
	local c = ns.Catalog.Get(id)
	if not c then return false end
	if c.k == "food" or c.k == "bandage" then return true end
	local name = c.n or ""
	return c.k == "potion" and not c.extra and (name:find("Healing Potion") or name:find("Mana Potion")) ~= nil
end

function Commands.DemoOff()
	for key, c in pairs(ns.db.chars) do if c.demo then ns.db.chars[key] = nil end end
	for i = #ns.db.presets, 1, -1 do if ns.db.presets[i].demo then table.remove(ns.db.presets, i) end end
	if ns.char.preparingFor and not ns.db.chars[ns.char.preparingFor] then ns.Presets.SetPreparing(nil) end
end

local function Demo()
	Commands.DemoOff()
	local seed = 7
	local function Roll(n) -- the same draw every time: a stable demo
		seed = (seed * 1103515245 + 12345) % 2147483648
		return seed % n
	end
	for n, d in ipairs(DEMO) do
		local first = d[1]:match("^(%S+)")
		local key = first .. "-" .. (GetRealmName() or "")
		local bags, bank, mail = {}, {}, {}
		ns.db.chars[key] = { demo = true, name = first, fullName = d[1], realm = GetRealmName(), faction = ns.char.faction,
			class = d[2], classID = d[3], bags = bags, bank = bank, mail = mail, bankSeen = time and time() or nil }
		-- its consumables: WoWSims' setup for its spec, at a raider's quantities
		local items = {}
		for _, sim in ipairs(ns.WOWSIMS_PRESETS or {}) do
			if sim.cls == d[3] and sim.spec == d[4] then
				for _, pick in ipairs(sim.items) do
					-- a healthstone comes from a warlock, not from the stock
					local c = ns.Catalog.Get(pick[1])
					if not (c and (c.n or ""):find("Healthstone")) then
						items[#items + 1] = { id = pick[1], slot = pick[2], want = DemoWant(pick[1]) }
						ns.Presets.SetDefaultManual(items[#items])
					end
				end
				break
			end
		end
		-- its stock, as after a raid: some full, some short with the rest in
		-- the bank, some only in the bank, a few to buy
		for i, e in ipairs(items) do
			local r = Roll(10)
			if r < 4 then bags[e.id] = e.want
			elseif r < 7 then bags[e.id] = math.floor(e.want / 2); bank[e.id] = e.want - bags[e.id] + Roll(e.want + 1)
			elseif r < 9 then bank[e.id] = e.want + Roll(e.want + 1)
			end
			if n == 2 and i == 1 then mail[e.id] = e.want end -- sent by another character
		end
		local function Copy(keep, extra)
			local out = {}
			for _, e in ipairs(items) do
				if not keep or keep(e.id) then out[#out + 1] = { id = e.id, slot = e.slot, want = e.want, manual = e.manual } end
			end
			if extra then out[#out + 1] = { id = extra, want = 5 } end
			return out
		end
		local presets = {
			{ "Molten Core", true, RAID, Copy(nil, FIRE_PROTECTION) },
			{ "Blackwing Lair", false, RAID, Copy() },
			{ "Onyxia", false, RAID, Copy(nil, FIRE_PROTECTION) },
			{ "Dungeons", true, DUNGEON, Copy(ForDungeons) },
		}
		if n % 2 == 1 then presets[#presets + 1] = { "Farm", false, {}, Copy(function(id) return ns.Catalog.Get(id) and ns.Catalog.Get(id).k == "food" end) } end
		for _, def in ipairs(presets) do
			if #def[4] > 0 then
				table.insert(ns.db.presets, { id = ns.db.nextId, name = def[1], class = d[2], auto = def[2], cond = def[3],
					items = def[4], scope = "char", owner = key, creator = key, demo = true })
				ns.db.nextId = ns.db.nextId + 1
			end
		end
	end
	ns.Presets.Changed()
end

-- /prep sims [class]: the WoWSims setups offered to each class (or one), as
-- the welcome and the menus offer them (merged), with their consumables, to
-- check them without a character of each class.
local CLASS_FILES = { [1] = "WARRIOR", [2] = "PALADIN", [3] = "HUNTER", [4] = "ROGUE", [5] = "PRIEST",
	[7] = "SHAMAN", [8] = "MAGE", [9] = "WARLOCK", [11] = "DRUID" }
local function Sims(filter)
	filter = (filter or ""):upper()
	for _, cls in ipairs({ 1, 2, 3, 4, 5, 7, 8, 9, 11 }) do
		local file = CLASS_FILES[cls]
		if filter == "" or file:find(filter, 1, true) then
			for _, sim in ipairs(ns.Presets.WowSimsForClass(cls)) do
				local names = {}
				for _, pick in ipairs(sim.items) do
					names[#names + 1] = ns.Catalog.Name(pick[1]) .. (pick[2] == "oh" and " (OH)" or "")
				end
				for _, slot in ipairs({ "mh", "oh" }) do
					local stones = sim.stones and sim.stones[slot] or {}
					if #stones > 0 then
						local s = {}
						for _, id in ipairs(stones) do s[#s + 1] = ns.Catalog.Name(id) end
						names[#names + 1] = "|cff66dd66" .. slot:upper() .. ": " .. table.concat(s, " or ") .. "|r"
					end
				end
				ns.Print("|cffffd100%s|r %s: %s", file, ns.ConfigUI.SimLabel(sim), table.concat(names, ", "))
			end
		end
	end
end

-- /cons rename <old name>: this character was renamed before the addon
-- kept the game's id of it (renames after that are seen at login).
local function Rename(name)
	local key = ns.Stock.KeyByName(name)
	if not key or key == ns.CharKey() then return ns.Print(L["no other character named %s"], name) end
	local old = ns.db.chars[key]
	if (old.guid and old.guid ~= ns.char.guid) or (old.class and old.class ~= ns.char.class) then
		return ns.Print(L["%s is another character, not this one renamed (/prep forget %s if it was deleted)."], old.name or name, old.name or name)
	end
	ns.TakeOverChar(key)
	ns.Presets.Changed()
end

-- /cons forget <name>: a deleted character, after a confirmation.
local function Forget(name)
	local key = ns.Stock.KeyByName(name)
	if not key or key == ns.CharKey() then return ns.Print(L["no other character named %s"], name) end
	local old = ns.db.chars[key]
	local own = #ns.OwnPresets(key)
	local text = L["Forget %s? What the addon knew of it goes (bags, bank, mail)."]:format(old.name or name)
	if own > 0 then text = text .. "\n" .. L["Its %d preset(s) kept for itself too."]:format(own) end
	ns.Widgets.Confirm(text, function()
		ns.ForgetChar(key)
		ns.Presets.Changed()
	end)
end

-- A command that asks for something answers in the chat; one whose effect
-- shows in the interface says nothing, unless it fails.
function Commands.Run(msg)
	local cmd, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
	cmd = (cmd or ""):lower()
	if cmd == "" or cmd == "config" or cmd == "options" then ns.ConfigUI.Toggle()
	elseif cmd == "shop" or cmd == "prep" or cmd == "prepare" then
		-- the preset shown in the window, else the active one; again: stop
		if ns.char.preparing then return ns.Presets.SetPreparing(nil) end
		local p = (ns.ConfigUI.selected and ns.Presets.Get(ns.ConfigUI.selected)) or ns.Presets.Active()
		if not p then return ns.Print(L["no preset to prepare: choose one in the window (/prep)."]) end
		ns.Presets.SetPreparing(p.id)
	elseif cmd == "bank" or cmd == "mail" then ns.TransferUI.Open()
	elseif cmd == "list" then List()
	elseif cmd == "button" then
		ns.SetHidden(nil, not ns.ButtonHidden())
	elseif cmd == "hide" or cmd == "show" then
		ns.SetHidden(cmd == "hide", cmd == "hide")
	elseif cmd == "minimap" or cmd == "mmb" then
		ns.Minimap.SetShown(ns.settings.minimap.hide == true)
	elseif cmd == "reset" then ns.Rebuff.ResetPosition()
	elseif cmd == "light" then ns.Presets.ToggleLight()
	elseif cmd == "auto" then ns.Presets.Force(nil)
	elseif cmd == "force" then Force(rest)
	elseif cmd == "perf" then Perf()
	elseif cmd == "measure" then
		ns.Rebuff.measuring = not ns.Rebuff.measuring or nil
		ns.Print(ns.Rebuff.measuring and "measure on: each press of the rebuff button writes what it set off (GCD, cast, cooldowns). /prep measure again to stop."
			or "measure off.")
	elseif cmd == "welcome" then Commands.Welcome()
	elseif cmd == "about" then ns.ConfigUI.ShowAbout()
	elseif cmd == "beta" then
		-- the beta note again, as on a first opening (to test it)
		ns.settings.betaSeen = nil
		ns.Tips.Hide()
		ns.ConfigUI.Show()
		ns.ConfigUI.MaybeBeta() -- the window already open
	elseif cmd == "tips" then
		-- the first preset's tips again, on the preset shown in the editor
		if ns.InCombat() then return ns.Print(L["Not during a fight"]) end
		ns.ConfigUI.Show()
		ns.ConfigUI.Refresh()
		local p = ns.ConfigUI.selected and ns.Presets.Get and ns.Presets.Get(ns.ConfigUI.selected)
		if p then ns.ConfigUI.FirstTips(p) else ns.Print(L["no preset to show the tips on"]) end
	elseif cmd == "sims" then
		local sub, arg = rest:match("^(%S*)%s*(.-)$")
		if sub == "list" then return Sims(arg) end
		-- the welcome showing another class's setups (a character without
		-- a preset): a class picker over them
		ns.ConfigUI.previewing = not ns.ConfigUI.previewing or nil
		ns.ConfigUI.previewClass = ns.ConfigUI.previewClass or select(2, ns.ClassInfo())
		if ns.ConfigUI.previewing then
			ns.ConfigUI.Show()
			if #ns.Presets.Mine() > 0 then ns.Print(L["the WoWSims setups show on the welcome page: on a character without a preset."]) end
		end
		ns.ConfigUI.Refresh()
	elseif cmd == "rename" then Rename(rest)
	elseif cmd == "forget" then Forget(rest)
	elseif cmd == "check" then
		local r = ns.Stock.Check()
		ns.Print(#r.bad == 0 and L["check: all good"] or L["check: %d difference(s)"]:format(#r.bad))
		for _, line in ipairs(r.bad) do ns.Print(L["  |cffff6060%s|r"], line) end
		for _, line in ipairs(r.ok) do ns.Print(L["  |cff80c080%s|r"], line) end
	elseif cmd == "demo" then
		if rest == "off" then Commands.DemoOff(); ns.Presets.Changed()
		else Demo() end
	elseif cmd == "status" then
		local p, how = ns.Presets.Active()
		ns.Print(L["preset: %s (%s); here: %s"], p and p.name or L["none"], how and (how == "forced" and L["always"] or L[how]) or "-", ns.Context.Describe())
	else
		Help() -- /prep help, and any command not known
	end
end

-- The welcome of a new install: what the addon does, and where to start.
-------------------------------------------------------------------------------
-- The welcome window, on a new install (and /prep welcome): what the addon
-- does in four steps, each with an icon, then Open Prepared or Later.
-------------------------------------------------------------------------------
local WELCOME_W, WELCOME_TEXT_W = 440, 350
local WELCOME_STEPS = {
	{ "Interface\\Icons\\INV_Scroll_03", "Make a preset for each activity: raid, dungeon, farm. One click starts it from what WoWSims sets up for your spec." },
	{ "Interface\\Icons\\INV_Misc_PocketWatch_01", "The tracker shows the active preset's buffs: what is missing, and what runs out soon." },
	{ "Interface\\Icons\\INV_Potion_32", "One button, or a key, puts them back up: one press each, in the right order." },
	{ "Interface\\Icons\\INV_Misc_Coin_02", "Before a raid, Prepare lists what to take from the bank, the mail or your other characters, and what to buy." },
}

local function WelcomeFrame()
	if Commands.welcome then return Commands.welcome end
	local f = CreateFrame("Frame", "PreparedWelcome", UIParent, "ButtonFrameTemplate")
	Commands.welcome = f
	if ButtonFrameTemplate_HidePortrait then ButtonFrameTemplate_HidePortrait(f) end
	if ButtonFrameTemplate_HideButtonBar then ButtonFrameTemplate_HideButtonBar(f) end
	if f.Inset then f.Inset:Hide() end
	if f.SetTitle then f:SetTitle(ns.DISPLAY_NAME) end
	f:SetWidth(WELCOME_W)
	f:SetPoint("CENTER", 0, 60)
	f:SetFrameStrata("DIALOG")
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	table.insert(UISpecialFrames, "PreparedWelcome")
	-- closed by itself (the game's way is refused in combat)
	if f.CloseButton then
		if f.CloseButton.UnregisterAllEvents then f.CloseButton:UnregisterAllEvents() end
		f.CloseButton:SetScript("OnClick", function() f:Hide() end)
	end

	-- the addon's flask, its name, what it does
	f.icon = f:CreateTexture(nil, "ARTWORK")
	f.icon:SetSize(44, 44)
	f.icon:SetPoint("TOPLEFT", f, "TOPLEFT", 18, -34)
	f.icon:SetTexture(ns.ICON)
	f.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	f.title = W.Text(f, "GameFontNormalLarge", L["Welcome to Prepared"])
	f.title:SetPoint("TOPLEFT", f.icon, "TOPRIGHT", 12, -4)
	f.sub = W.Text(f, "GameFontDisable", L["Consumables checklist & one-button rebuff"])
	f.sub:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -4)

	-- the steps, one under the other, each as tall as its text
	local y = -34 - 44 - 18
	f.steps = {}
	for i, step in ipairs(WELCOME_STEPS) do
		local icon = f:CreateTexture(nil, "ARTWORK")
		icon:SetSize(30, 30)
		icon:SetPoint("TOPLEFT", f, "TOPLEFT", 24, y)
		icon:SetTexture(step[1])
		icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		local text = W.Text(f, "GameFontHighlight", L[step[2]])
		text:SetPoint("TOPLEFT", icon, "TOPRIGHT", 12, 0)
		text:SetWidth(WELCOME_TEXT_W)
		text:SetJustifyH("LEFT")
		if text.SetWordWrap then text:SetWordWrap(true) end
		f.steps[i] = { icon = icon, text = text }
		local h = math.max(30, tonumber(text.GetStringHeight and text:GetStringHeight()) or 30)
		y = y - h - 14
	end

	-- Open Prepared, Later; where to find it again
	f.open = W.Button(f, L["Open Prepared"], 140, 24)
	f.open:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -18, 16)
	f.open:SetScript("OnClick", function() f:Hide(); ns.ConfigUI.Show() end)
	f.later = W.Button(f, L["Later"], 90, 24)
	f.later:SetPoint("RIGHT", f.open, "LEFT", -8, 0)
	f.later:SetScript("OnClick", function() f:Hide() end)
	f.hint = W.Text(f, "GameFontDisableSmall", L["Any time: /prep, or the minimap button."])
	f.hint:SetPoint("LEFT", f, "BOTTOMLEFT", 20, 28)
	f:SetHeight(-y + 6 + 24 + 16 + 10)
	ns.Skin.Track("shell", f)
	return f
end

function Commands.Welcome()
	local ok, f = pcall(WelcomeFrame)
	if ok and f then f:Show() return end
	-- no window (an error): the chat says it
	ns.Print(L["Welcome to Prepared"] .. ": " .. L[WELCOME_STEPS[1][2]])
end

-- Esc > Options > AddOns entry
local function RegisterOptions()
	if not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then return end
	local panel = CreateFrame("Frame")
	panel.name = ns.DISPLAY_NAME
	local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 16, -16)
	title:SetText(ns.DISPLAY_NAME)
	local text = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	text:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
	text:SetText(L["Consumable presets per activity, buff timers and shopping list. Command: /prep"])
	local open = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
	open:SetSize(200, 26)
	open:SetPoint("TOPLEFT", text, "BOTTOMLEFT", 0, -12)
	open:SetText(L["Open the preset editor"])
	open:SetScript("OnClick", function()
		if SettingsPanel and HideUIPanel then HideUIPanel(SettingsPanel) end
		ns.ConfigUI.Show()
	end)
	local category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
	Settings.RegisterAddOnCategory(category)
end

function Commands.OnLogin()
	SLASH_SHCONSUMS1 = "/prep"
	SLASH_SHCONSUMS2 = "/prepared"
	SLASH_SHCONSUMS3 = "/cons" -- its first name, still typed
	SlashCmdList.SHCONSUMS = Commands.Run
	ns.SafeCall("RegisterOptions", RegisterOptions)
	-- a new install: a welcome window, once per account (the tracker stays
	-- hidden without a preset)
	if ns.newInstall then
		C_Timer.After(5, function() Commands.Welcome() end)
	end
end

-- The addon compartment (the game's addons button by the minimap): the same
-- clicks and tooltip as the minimap button. Its own menu closes on the
-- click: ours opens on the next frame, under the compartment.
function ShConsums_OnAddonCompartmentClick(_, button)
	if button ~= "RightButton" then return ns.Minimap.OnClick(nil, button) end
	C_Timer.After(0, function() ns.Minimap.OnClick(AddonCompartmentFrame or UIParent, button) end)
end
function ShConsums_OnAddonCompartmentEnter(_, frame)
	GameTooltip:SetOwner(frame or UIParent, "ANCHOR_LEFT")
	ns.Minimap.Tooltip(GameTooltip)
	GameTooltip:Show()
end
function ShConsums_OnAddonCompartmentLeave() GameTooltip:Hide() end
ns.RegisterModule(Commands)
