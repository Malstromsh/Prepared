-- ShConsums - Core
-- Namespace, saved variables, event dispatcher and small helpers.
--
-- ShConsumsDB (account):
--   presets   : list of presets, in priority order (see Presets.lua)
--   nextId    : next preset id
--   custom    : [itemID] = true, items added by hand that the data file lacks
--   settings  : account-wide options (rebuff threshold, locks...)
--   chars     : [name-realm] = per-character state (forced preset, bank
--               contents, roles shown in the item picker...)
local ADDON, ns = ...
_G.ShConsums = ns -- debug access: /dump ShConsums.Presets.Active()

ns.ADDON = ADDON or "ShConsums"

-- The texts shown, in the client's language: L["English text"] gives its
-- translation, or the English text itself (the key) when there is none.
-- Locales.lua fills it for the languages it has. Only what is shown: what
-- the addon compares to the game's own texts stays as the game has it.
ns.L = setmetatable({}, { __index = function(_, key) return key end })
function ns.AddLocale(locale, texts)
	if not (GetLocale and GetLocale() == locale) then return end
	for key, text in pairs(texts) do rawset(ns.L, key, text) end
end
-- The player's class name, as for a group of characters: the masculine form
-- where the language has two ("Druides", not "Druidesses").
function ns.ClassName()
	local name, file = UnitClass("player")
	return (LOCALIZED_CLASS_NAMES_MALE and file and LOCALIZED_CLASS_NAMES_MALE[file]) or name or ""
end
-- A catalog stat text ("Attack power +6, Spirit +3") in the client's
-- language: each part's stat name translated, the numbers kept.
function ns.StatText(text)
	if not text or text == "" then return text end
	return (text:gsub("[^,]+", function(part)
		local lead, label, rest = part:match("^(%s*)(.-)(%s+[%+%-]%d.*)$")
		-- "+3% for 20 sec": its duration too
		if label then return lead .. ns.L[label] .. rest:gsub("for (%d+) sec", function(n) return ns.L["for %d sec"]:format(n) end) end
		-- a whole sentence (the utility potions): translated as one
		local before, sentence = part:match("^(%s*)(.-)%s*$")
		return before .. ns.L[sentence]
	end))
end
-- Name shown in the game (windows, chat, options, key bindings); the addon
-- list keeps the folder's name.
ns.DISPLAY_NAME = "Prepared"
ns.ICON = "Interface\\Icons\\INV_Potion_62" -- the addon's icon (list of addons, windows, tracker)
ns.VERSION = "0.6.0-beta.15"
ns.AUTHOR = "Malström"
-- where to reach the author (the version panel)
ns.GITHUB = "https://github.com/Malstromsh/Prepared"
ns.DISCORD = "malstrm" -- a user name, not a server
ns.SCHEMA = 1

ns.DEFAULT_SETTINGS = {
	refreshShare = 12,   -- a buff is due again under 1/12 of its duration (orange, rebuff button), 2 min at least
	trackerLocked = false, -- the list's and the compact icons'
	rebuffLocked = true,         -- unlocked: a drag docks or places it, a click uses nothing (its key does)
	-- docked by form of the tracker, "<side>:<at>" (Rebuff.Dock), or "free":
	-- floating at rebuffPosList / rebuffPosCompact
	rebuffDockList = "below:start", rebuffDockCompact = "below:middle",
	rebuffConfirmWorld = true,   -- outside an instance, the first press of the rebuff button asks
}

-- Appearance of the tracker and the rebuff button (Appearance tab).
ns.LOOK_DEFAULTS = {
	bg = { 0, 0, 0, 0.75 }, border = { 0.4, 0.4, 0.4, 0.9 }, -- its opacity 0: no border
	scale = 1, width = 214,
	showRaid = true, onlyDue = true,
	clickThrough = false,   -- the mouse ignores the tracker: no click, tooltip nor drag (TrackerUI.SyncMouse)
	hideInCombat = true,    -- not while preparing (auras unreadable in combat)
	compact = false,        -- bare icons in a grid (not while preparing), by the settings below
	compactSize = 36, compactGap = 0, compactPerLine = 10, -- the gap: between the icons, both ways
	compactDir = "centerdown", -- the grid's direction, first then second (TrackerUI.DIRECTIONS)
	compactTime = "in",     -- the time left on the icon, or "under" it
	compactSweep = true, compactStock = true, -- the time swept over the icon; the count in the bags in its corner
	grow = "up",            -- floating tracker: the edge that stays when its height changes
	prepLines = 15,         -- preparing (the tracker, the Bank / Mail window): lines shown at most, the rest scrolled (0: all)
	rebuffSize = 40, rebuffPreview = true,
}
-- Preparing, no background chosen: darker than the usual default, to read it
-- beside the auction house.
ns.PREP_BG = { 0, 0, 0, 0.9 }
function ns.Look() return ns.settings.look end

-- One scale for the windows (/prep, Craft or buy, Bank / Mail): the /prep
-- window's title bar and their cogs. Within bounds where the /prep window
-- still fits the screen. Clamp: nil for 100% (the default, not saved).
ns.WINDOW_SCALE_MIN, ns.WINDOW_SCALE_MAX = 0.8, 1.3
function ns.ClampWindowScale(v)
	v = tonumber(v)
	if not v then return nil end
	v = math.max(ns.WINDOW_SCALE_MIN, math.min(ns.WINDOW_SCALE_MAX, v))
	if math.abs(v - 1) < 0.001 then return nil end
	return v
end
function ns.WindowScale() return ns.ClampWindowScale(ns.settings and ns.settings.windowScale) or 1 end

-------------------------------------------------------------------------------
-- Secret values (Forever / modern client): never compare or do math on them.
-------------------------------------------------------------------------------
function ns.IsSecret(v)
	return issecretvalue ~= nil and issecretvalue(v) and true or false
end

function ns.Public(v)
	if ns.IsSecret(v) then return nil end
	return v
end

-- The chat: for what failed or was refused, the answer to a /prep command
-- that asks for something, and what shows nowhere else. Never what the
-- interface already shows.
function ns.Print(fmt, ...)
	local msg = select("#", ...) > 0 and string.format(fmt, ...) or fmt
	DEFAULT_CHAT_FRAME:AddMessage("|cff33ccff" .. ns.DISPLAY_NAME .. "|r: " .. msg)
end

-- Runs fn protected: an error is printed once per label instead of breaking
-- the addon.
local reported = {}
-- The slow moments (over SPIKE ms), timed here as everything the addon
-- does goes through SafeCall: what, how long, when, in combat or not.
-- /cons perf lists them. Kept for the session only.
local SPIKE, KEEP = 3, 12
ns.SPIKE = SPIKE
ns.spikes = {}
function ns.NoteSpike(label, ms)
	local list = ns.spikes
	list[#list + 1] = { label = label, ms = ms, at = date and date("%H:%M:%S") or "", combat = ns.InCombat() }
	if #list > KEEP then table.remove(list, 1) end
end
function ns.SafeCall(label, fn, ...)
	local start = debugprofilestop and debugprofilestop()
	local ok, a, b, c = pcall(fn, ...)
	if start then
		local ms = debugprofilestop() - start
		if ms > SPIKE then ns.NoteSpike(label, ms) end
	end
	if not ok then
		if not reported[label] then
			reported[label] = true
			ns.Print("error in %s: %s", label, ns.IsSecret(a) and "<secret>" or tostring(a))
		end
		return nil
	end
	return a, b, c
end

function ns.InCombat()
	return (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player")) or false
end

-------------------------------------------------------------------------------
-- Event dispatcher
-------------------------------------------------------------------------------
local frame = CreateFrame("Frame")
ns.frame = frame
local handlers = {}

function ns.On(event, fn)
	if not handlers[event] then
		-- Events differ between clients: an unknown event is skipped.
		if not pcall(frame.RegisterEvent, frame, event) then return false end
		handlers[event] = {}
	end
	table.insert(handlers[event], fn)
	return true
end

frame:SetScript("OnEvent", function(_, event, ...)
	local list = handlers[event]
	if not list then return end
	for i = 1, #list do
		ns.SafeCall(event, list[i], event, ...)
	end
end)

-- The same for the unit events, of the player only: the game sends them for
-- every unit in sight (forty auras and casts at a time in a raid), it then
-- leaves the others out itself. A frame of its own: an event is registered
-- for every unit or for some, not both, on one frame.
local playerFrame = CreateFrame("Frame")
ns.playerFrame = playerFrame
local playerHandlers = {}

function ns.OnPlayer(event, fn)
	if not playerHandlers[event] then
		if not (playerFrame.RegisterUnitEvent and pcall(playerFrame.RegisterUnitEvent, playerFrame, event, "player"))
			and not pcall(playerFrame.RegisterEvent, playerFrame, event) then
			return false
		end
		playerHandlers[event] = {}
	end
	table.insert(playerHandlers[event], fn)
	return true
end

playerFrame:SetScript("OnEvent", function(_, event, unit, ...)
	local list = unit == "player" and playerHandlers[event]
	if not list then return end
	for i = 1, #list do
		ns.SafeCall(event, list[i], event, unit, ...)
	end
end)

-- Coalesces bursts of calls into one, delay seconds after the first.
function ns.Debounce(delay, fn, label)
	local pending = false
	return function()
		if pending then return end
		pending = true
		C_Timer.After(delay, function()
			pending = false
			ns.SafeCall(label or "delayed work", fn)
		end)
	end
end

-------------------------------------------------------------------------------
-- Saved variables
-------------------------------------------------------------------------------
-- The character's name for its key: the first name where the game also
-- gives a surname ("Brioche Dorée" on Forever, only "Brioche" at first):
-- the key stays the same whenever it is read.
function ns.PlayerName()
	local name = UnitName("player")
	local first = UnitFullName and UnitFullName("player")
	-- whatever separates them (a space, a non-breaking one...)
	if type(name) == "string" and type(first) == "string" and first ~= "" and #name > #first
		and name:sub(1, #first) == first then
		return first
	end
	return name
end

-- A character's key: "Name-Realm" (Forever: the first name, no realm).
-- Two characters may share a first name there (Solly Shaman, Solly
-- Paladin): the one met second gets its own key, the name, "#" and the end
-- of the game's id of it ("Solly#3A9F21-"), else they would share a record.
function ns.CharKey()
	if ns.keyOverride then return ns.keyOverride end
	return (ns.PlayerName() or "?") .. "-" .. (GetRealmName() or "?")
end

-- this character's own key when its plain one belongs to another character
-- (another id kept there), else nil
local function OwnKey(db, guid)
	if type(guid) ~= "string" or guid == "" then return nil end
	local first, realm = ns.PlayerName() or "?", GetRealmName() or "?"
	local plain = db.chars[first .. "-" .. realm]
	if not plain or not plain.guid or plain.guid == guid then return nil end
	return first .. "#" .. guid:gsub("[^%w]", ""):sub(-6) .. "-" .. realm
end

-- what is read at each login into the record (the rest is kept)
local function Fill(char)
	char.bank = char.bank or {}
	char.class = select(1, ns.ClassInfo())
	char.faction = UnitFactionGroup and UnitFactionGroup("player") or char.faction
	char.name, char.realm = ns.PlayerName(), GetRealmName()
	char.classID = select(2, ns.ClassInfo())
end

function ns.ClassInfo()
	local _, file, id = UnitClass("player")
	return file, id
end

-- The defaults are read, never written (0.6.0-beta.15): what is saved is what
-- the player chose, so a default changed in a later version reaches everyone
-- who never touched it. A table default (a color) is read as it is: whoever
-- changes one sets a new table, never one of its values.
local function Defaults(target, defaults)
	setmetatable(target, { __index = defaults })
end
ns.Defaults = Defaults
-- Before that, each default was written at the first login: once per account,
-- the values saved equal to today's default go (taken for untouched), the
-- others stay.
local function SameValue(a, b)
	if type(a) ~= "table" or type(b) ~= "table" then return a == b end
	for i = 1, math.max(#a, #b) do if a[i] ~= b[i] then return false end end
	return true
end
local function DropDefaults(target, defaults)
	for k, v in pairs(defaults) do
		if SameValue(rawget(target, k), v) then target[k] = nil end
	end
end
ns.DropDefaults = DropDefaults

-- The rebuff button's old placement (Placement, Side of the tracker, Alignment,
-- offsets) into its docks by form. Floating: floating at the same place.
-- Docked at Auto, no offset: its side, where Auto put it (the edge the tracker
-- is held by: a list by its left, the compact icons by their grid's
-- direction; beside it, the top). Moved along it or by an offset: floating at
-- the same place on the screen, once the tracker shows (Rebuff.Place).
function ns.MigrateDock(s, look)
	local placement = rawget(s, "rebuffPlacement")
	local side = rawget(look, "rebuffAnchor") or "below"
	local align = rawget(look, "rebuffAlign") or "auto"
	local ox, oy = tonumber(rawget(look, "rebuffOffsetX")) or 0, tonumber(rawget(look, "rebuffOffsetY")) or 0
	if placement == "free" then
		s.rebuffDockList, s.rebuffDockCompact = "free", "free"
		local pos = rawget(s, "rebuffPos")
		if type(pos) == "table" then s.rebuffPosList, s.rebuffPosCompact = { unpack(pos) }, { unpack(pos) } end
	elseif align ~= "auto" or ox ~= 0 or oy ~= 0 then
		s.rebuffDockPending = { side, align, ox, oy }
	else
		local list, compact = "start", "start"
		if side == "below" or side == "above" then
			local dirs = ns.TrackerUI and ns.TrackerUI.DIRECTIONS or {}
			local d = dirs[rawget(look, "compactDir") or ns.LOOK_DEFAULTS.compactDir] or { "right", "down" }
			compact = d[1] == "center" and "middle" or (d[1] == "left" or d[2] == "left") and "end" or "start"
		end
		list, compact = side .. ":" .. list, side .. ":" .. compact
		if list ~= ns.DEFAULT_SETTINGS.rebuffDockList and rawget(s, "rebuffDockList") == nil then s.rebuffDockList = list end
		if compact ~= ns.DEFAULT_SETTINGS.rebuffDockCompact and rawget(s, "rebuffDockCompact") == nil then s.rebuffDockCompact = compact end
	end
	s.rebuffPlacement, s.rebuffPos = nil, nil
	look.rebuffAnchor, look.rebuffAlign, look.rebuffOffsetX, look.rebuffOffsetY = nil, nil, nil, nil
end

-- Before "Show next consumable": the button hidden or not (by character, for
-- all of them in older versions) and the tracker's highlight (for all). All the
-- characters at once, the old settings then gone.
local function MigrateShowNext(db)
	local settings, look = db.settings, db.settings.look
	for _, c in pairs(db.chars) do
		if c.hidden then c.trackerHidden = true end
		if c.showNext == nil then
			if c.hidden or c.buttonHidden or settings.rebuffShown == false then c.showNext = "tracker"
			elseif look.highlightNext then c.showNext = "both" end
		end
		c.hidden, c.buttonHidden = nil, nil
	end
	settings.rebuffShown, look.highlightNext = nil, nil
end

function ns.InitDB()
	ns.newInstall = ShConsumsDB == nil
	ShConsumsDB = ShConsumsDB or {}
	local db = ShConsumsDB
	db.schema = db.schema or ns.SCHEMA
	db.presets = db.presets or {}
	db.nextId = db.nextId or 1
	db.custom = db.custom or {}
	db.settings = db.settings or {}
	local s = db.settings
	db.settings.look = db.settings.look or {}
	-- the compact layout before its own settings (0.6.0-beta.12): the same grid.
	-- Once per account, and only for one that never dropped its defaults: since,
	-- a size at its default is not saved, and is no sign of an old account.
	local look = db.settings.look
	local oldGrid = not db.compactGridMigrated and not db.defaultsDropped and not ns.newInstall
	db.compactGridMigrated = true
	if oldGrid and rawget(look, "compact") and rawget(look, "compactSize") == nil then
		look.compactSize, look.compactGap, look.compactTime = 24, 10, "under"
		look.compactPerLine = math.max(1, math.min(20, math.floor(((tonumber(rawget(look, "width")) or 214) - 20) / 34)))
		look.compactDir = rawget(look, "grow") == "up" and "rightup" or "rightdown"
	end
	-- the tracker beside the character sheet, gone (0.6.0-beta.14): floating,
	-- at the place it had floating, else beside where the sheet opens
	-- (TrackerUI.Place). Once: the key goes with it.
	if s.placement == "sheet" and not (s.trackerPos or s.compactPos or s.listPos) then ns.fromSheet = true end
	db.settings.placement, look.side = nil, nil
	-- the centering, a setting of its own for a time: in the direction now
	if look.compactCenterX then look.compactDir = (rawget(look, "compactDir") or ""):find("up$") and "centerup" or "centerdown" end
	look.compactCenterX, look.compactCenterY = nil, nil
	-- one place for the icons, one for the list (0.6.0-beta.15): the shared
	-- one goes to the form in use; compact, the list's place while preparing
	-- becomes the list's (a list: it was a copy). Once: the old keys go.
	if s.trackerPos or s.prepPos then
		if rawget(look, "compact") then s.compactPos, s.listPos = s.trackerPos, s.prepPos
		else s.listPos = s.trackerPos end
		s.trackerPos, s.prepPos = nil, nil
	end
	-- once per account: hiding in combat, off by default before, is now on.
	-- The old default was saved as a choice is: on for everyone.
	if not db.hideInCombatMigrated then
		db.hideInCombatMigrated = true
		db.settings.look.hideInCombat = true
	end
	look.rebuffHeader = nil -- no header (0.6.0-beta.15): a right-click opens its menu, the overlay moves it
	-- the defaults no longer written: once, the ones written before go
	if not db.defaultsDropped then
		db.defaultsDropped = true
		-- the grid's direction, "rightdown" by default before: kept by whoever
		-- uses the icons, the new default for the others (never seen it)
		if not rawget(look, "compact") and rawget(look, "compactDir") == "rightdown" then look.compactDir = nil end
		-- 6, then 8 icons a row before (10 now), 34 px (36 now): the same
		local perLine = rawget(look, "compactPerLine")
		if not rawget(look, "compact") and (perLine == 6 or perLine == 8) then look.compactPerLine = nil end
		if not rawget(look, "compact") and rawget(look, "compactSize") == 34 then look.compactSize = nil end
		-- the list growing downward before (upward now, from above the chat):
		-- kept by whoever placed it, the new default for a list never moved
		if rawget(look, "grow") == "down" and not (rawget(s, "listPos") or ns.fromSheet) then look.grow = nil end
		-- the rebuff button unlocked by default before (locked now): no choice
		if rawget(s, "rebuffLocked") == false then s.rebuffLocked = nil end
		DropDefaults(s, ns.DEFAULT_SETTINGS)
		DropDefaults(look, ns.LOOK_DEFAULTS)
	end
	-- fewer settings (0.6.0-beta.15): those whose default is now fixed go,
	-- once. A border hidden by its box: the same color, of opacity 0.
	if not db.trimA then
		db.trimA = true
		if rawget(look, "borderShown") == false then
			local b = rawget(look, "border") or ns.LOOK_DEFAULTS.border
			look.border = { b[1], b[2], b[3], 0 }
		end
		look.borderShown, look.showTitle, look.shopCapitalOnly, look.prepBg = nil, nil, nil, nil
		s.hideNoPreset, s.flaskAfterMeal = nil, nil
	end
	-- fewer settings (0.6.0-beta.15), merged: once, the old keys into the new.
	-- The rebuff threshold's minimum: 2 min, fixed. The icons' two gaps: the
	-- wider. The three windows' scales: the /prep window's, else Craft or
	-- buy's, else Bank / Mail's. The lines: the tracker's, else Bank / Mail's.
	-- The icons' lock: the tracker's when they are in use. An old default
	-- written as such (2 px but for the icons in use, 15 lines) is no choice: not carried.
	if not db.trimB then
		db.trimB = true
		s.refreshMin = nil
		local gapX, gapY = rawget(look, "compactGapX"), rawget(look, "compactGapY")
		local gap = (gapX or gapY) and math.max(tonumber(gapX) or 2, tonumber(gapY) or 2)
		-- 2 px, the old default: kept by whoever uses the icons (0 now)
		if gap and (gap ~= 2 or rawget(look, "compact")) then look.compactGap = gap end
		look.compactGapX, look.compactGapY = nil, nil
		local scale = rawget(s, "configScale") or rawget(s, "craftScale") or rawget(s, "transferScale")
		if scale then s.windowScale = ns.ClampWindowScale(scale) end
		s.configScale, s.craftScale, s.transferScale = nil, nil, nil
		local lines = rawget(s, "transferLines")
		if rawget(look, "prepLines") == nil and lines ~= nil and lines ~= 15 then look.prepLines = lines end
		s.transferLines = nil
		if rawget(look, "compact") and rawget(s, "compactLocked") ~= nil then s.trackerLocked = s.compactLocked end
		s.compactLocked = nil
	end
	-- the rebuff button docked by a drag (0.6.0-beta.15): once, its old
	-- placement, side, alignment and offsets into a place for each form
	if not db.dockMigrated then
		db.dockMigrated = true
		ns.MigrateDock(s, look)
	end
	Defaults(s, ns.DEFAULT_SETTINGS)
	Defaults(look, ns.LOOK_DEFAULTS)
	db.chars = db.chars or {}
	ns.keyOverride = OwnKey(db, UnitGUID and UnitGUID("player"))
	local key = ns.CharKey()
	-- a first login under this name (a rename takes over the old record)
	ns.charIsNew = db.chars[key] == nil
	db.chars[key] = db.chars[key] or {}
	local char = db.chars[key]
	-- kept, should the record turn out to be another character's (its id
	-- unknown yet here: ns.CheckRenamed)
	ns.before = { class = char.class, faction = char.faction, name = char.name, realm = char.realm, classID = char.classID }
	Fill(char)
	ns.db, ns.char, ns.settings = db, char, db.settings
	-- /cons demo's made-up characters and presets: never past a reload
	for k, c in pairs(db.chars) do if c.demo then db.chars[k] = nil end end
	for i = #db.presets, 1, -1 do if db.presets[i].demo then table.remove(db.presets, i) end end
	MigrateShowNext(db)
	-- since the Bank / Mail window: a mode it replaced, the tracker's places beside
	-- the bank and the mailbox
	for _, c in pairs(db.chars) do c.puttingAway = nil end
	if db.settings.dockOffsets then db.settings.dockOffsets.bank, db.settings.dockOffsets.mail = nil, nil end
	db.probe = nil -- older versions: whether auras could be read in combat
	-- the docked button kept at the hidden tracker's place, before it hid with it
	db.settings.rebuffTrackerRect = nil
end

-- The tracker hidden on this character (Settings, the minimap button's menu,
-- /prep hide). Hidden means hidden, the Settings tab open or not: its previews
-- show it. What the rebuff key uses next (ShowNext, by character, in Settings
-- only): "button", "tracker" (Key only: its line outlined there, the button
-- hidden; never without a key, Rebuff.CheckKey) or "both".
function ns.TrackerHidden() return ns.char and ns.char.trackerHidden or false end
function ns.ShowNext() return ns.char and ns.char.showNext or "button" end
function ns.ButtonHidden() return ns.ShowNext() == "tracker" end
function ns.Highlighted() return ns.ShowNext() ~= "button" end
local function ShownChanged()
	if ns.TrackerUI then ns.TrackerUI.Refresh(); ns.TrackerUI.UpdateShown() end
	if ns.Rebuff then ns.Rebuff.Place(); ns.Rebuff.Refresh() end
	if ns.Minimap then ns.Minimap.Update() end
	if ns.ConfigUI and ns.ConfigUI.RefreshSettings then ns.ConfigUI.RefreshSettings() end
end
function ns.SetHidden(hidden)
	ns.char.trackerHidden = hidden or nil
	ShownChanged()
end
-- showNextLast: the last one with the button (/prep button).
-- showNextBefore: the one /prep hide took away (/prep show).
local function ChooseNext(mode)
	local char, was = ns.char, ns.ShowNext()
	if was ~= "tracker" then char.showNextLast = was end
	char.showNext = mode ~= "button" and mode or nil
end
function ns.SetShowNext(mode)
	-- the button hidden with no key to press: refused
	if mode == "tracker" and ns.Rebuff and not ns.Rebuff.Key() then
		return ns.Rebuff.NoKey(ns.L["the rebuff button stays shown: no rebuff key yet."])
	end
	ChooseNext(mode)
	ns.char.showNextBefore = nil
	ShownChanged()
end
function ns.ToggleButton() ns.SetShowNext(ns.ButtonHidden() and (ns.char.showNextLast or "both") or "tracker") end
-- Both at once.
function ns.SetAllHidden(hidden)
	local char = ns.char
	char.trackerHidden = hidden or nil
	if hidden then
		char.showNextBefore = char.showNextBefore or ns.ShowNext()
		ChooseNext("tracker")
	else
		ChooseNext(char.showNextBefore or ns.ShowNext())
		char.showNextBefore = nil
	end
	ShownChanged()
	-- back to Key only, the key gone since
	if not hidden and ns.Rebuff then ns.Rebuff.CheckKey() end
end

-------------------------------------------------------------------------------
-- Renamed and deleted characters. The addon knows a character by its name;
-- the game's id of it (UnitGUID) stays through a rename.
-------------------------------------------------------------------------------
-- read at login under the new name: kept; the rest comes from the old
-- record (the new one holds only the defaults of a first login)
local FRESH = { name = true, fullName = true, realm = true, guid = true, bags = true,
	class = true, classID = true, faction = true }

-- The character known as oldKey is the one played, renamed: its presets
-- (kept for itself, made by it), its settings and the bank and mailbox last
-- seen (they stay with the character) move to the new name. Back to a name
-- it had before (Chat, Sha, Chat again): the record of that name already
-- holds its settings, the other one only fills what it lacks.
function ns.TakeOverChar(oldKey)
	local db, key = ns.db, ns.CharKey()
	local old = db.chars[oldKey]
	if not old or oldKey == key then return false end
	local char = ns.char
	local kept = { bank = char.bank, bankSeen = char.bankSeen, mail = char.mail, mailSeen = char.mailSeen, mailExpires = char.mailExpires }
	local fill = not ns.charIsNew
	for k, v in pairs(old) do
		if not FRESH[k] and not (fill and char[k] ~= nil and not (type(char[k]) == "table" and next(char[k]) == nil)) then
			char[k] = v
		end
	end
	-- the bank and the mailbox: the latest reading
	if (kept.bankSeen or 0) > (old.bankSeen or 0) then char.bank, char.bankSeen = kept.bank, kept.bankSeen end
	if (kept.mailSeen or 0) > (old.mailSeen or 0) then
		char.mail, char.mailSeen, char.mailExpires = kept.mail, kept.mailSeen, kept.mailExpires
	end
	char.bank = char.bank or {}
	for _, p in ipairs(db.presets) do
		if p.owner == oldKey then p.owner = key end
		if p.creator == oldKey then p.creator = key end
	end
	for _, c in pairs(db.chars) do
		if c.preparingFor == oldKey then c.preparingFor = key end
	end
	for _, c in pairs(db.chars) do
		if c.bankAlt == oldKey then c.bankAlt = key end
	end
	db.chars[oldKey] = nil
	return true
end

-- The presets a character kept for itself ("Only <name>").
function ns.OwnPresets(key)
	local out = {}
	for _, p in ipairs(ns.db.presets) do
		if p.scope == "char" and p.owner == key then out[#out + 1] = p end
	end
	return out
end

-- A character deleted: what the addon kept of it goes, with the presets it
-- kept for itself; the ones it made and shared, anyone can now change.
function ns.ForgetChar(oldKey)
	local db = ns.db
	if not db.chars[oldKey] or oldKey == ns.CharKey() then return false end
	for i = #db.presets, 1, -1 do
		local p = db.presets[i]
		if p.scope == "char" and p.owner == oldKey then table.remove(db.presets, i)
		elseif p.creator == oldKey then p.creator = nil end
	end
	for _, c in pairs(db.chars) do
		if c.preparingFor == oldKey then c.preparing, c.preparingFor = nil, nil end
	end
	for _, c in pairs(db.chars) do
		if c.bankAlt == oldKey then c.bankAlt = nil end
	end
	db.chars[oldKey] = nil
	return true
end

-- At login: a character known under another name with the same game id
-- was renamed. Returns the old names taken over.
function ns.CheckRenamed()
	local guid = UnitGUID and UnitGUID("player")
	if type(guid) ~= "string" or guid == "" then return {} end
	-- the record of this name holds another character's id: two characters
	-- with the same first name. That one's record back as it was, this one
	-- its own.
	if not ns.keyOverride and ns.char.guid and ns.char.guid ~= guid then
		local other = ns.char
		for k, v in pairs(ns.before or {}) do other[k] = v end
		ns.keyOverride = OwnKey(ns.db, guid)
		local key = ns.CharKey()
		ns.charIsNew = ns.db.chars[key] == nil
		ns.db.chars[key] = ns.db.chars[key] or {}
		ns.char = ns.db.chars[key]
		Fill(ns.char)
	end
	local taken = {}
	for key, c in pairs(ns.db.chars) do
		if key ~= ns.CharKey() and c.guid == guid then
			local name = c.name or key
			if ns.TakeOverChar(key) then taken[#taken + 1] = name end
		end
	end
	ns.char.guid = guid
	return taken
end

-------------------------------------------------------------------------------
-- Modules: each may define OnLogin(); called in load order.
-------------------------------------------------------------------------------
ns.modules = {}
function ns.RegisterModule(m) table.insert(ns.modules, m) end

ns.On("ADDON_LOADED", function(_, name)
	if name ~= ns.ADDON then return end
	ns.InitDB()
end)

ns.On("PLAYER_LOGIN", function()
	if not ns.db then ns.InitDB() end
	for _, old in ipairs(ns.CheckRenamed()) do
		ns.Print(ns.L["%s renamed %s: its presets and what the addon knew of it follow."], old, ns.PlayerName() or "?")
	end
	for _, m in ipairs(ns.modules) do
		if m.OnLogin then ns.SafeCall((m.name or "module") .. ".OnLogin", m.OnLogin) end
	end
end)
