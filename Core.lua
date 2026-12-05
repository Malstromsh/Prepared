-- ShConsums - Core
-- Namespace, saved variables, event dispatcher and small helpers.
--
-- ShConsumsDB (account):
--   presets   : list of presets, in priority order (see Presets.lua)
--   nextId    : next preset id
--   custom    : [itemID] = true, items added by hand that the data file lacks
--   settings  : account-wide options (tracker placement, warning time...)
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
		if label then return lead .. ns.L[label] .. rest end
		return part
	end))
end
-- Name shown in the game (windows, chat, options, key bindings); the addon
-- list keeps the folder's name.
ns.DISPLAY_NAME = "Consumables"
ns.ICON = "Interface\\Icons\\INV_Potion_62" -- the addon's icon (list of addons, windows, tracker)
ns.VERSION = "0.5.0"
ns.SCHEMA = 1

ns.DEFAULT_SETTINGS = {
	placement = "float", -- "float" (anywhere on screen) or "sheet" (beside the character sheet)
	refreshShare = 12,   -- a buff is due again under 1/12 of its duration (orange, rebuff button)
	refreshMin = 120,    -- ... and never with less than this many seconds left
	trackerLocked = false,
	rebuffLocked = false,
	rebuffPlacement = "tracker", -- "tracker" (follows the tracker) or "free" (dragged by its header)
	rebuffConfirmWorld = true,   -- outside an instance, the first press of the rebuff button asks
}

-- Appearance of the tracker and the rebuff button (Appearance tab).
ns.LOOK_DEFAULTS = {
	bg = { 0, 0, 0, 0.75 }, border = { 0.4, 0.4, 0.4, 0.9 }, borderShown = true,
	scale = 1, width = 214, side = "right", -- side of the character sheet when docked
	showTitle = true, showRaid = true, onlyDue = false, hideInCombat = false,
	compact = false,        -- icons and times in a grid, no names
	grow = "down",          -- floating tracker: the edge that stays when its height changes
	shopCapitalOnly = true, -- the shopping line only in capital cities
	rebuffSize = 40, rebuffAnchor = "below", rebuffHeader = true, rebuffPreview = true,
}
function ns.Look() return ns.settings.look end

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

function ns.CharKey()
	return (ns.PlayerName() or "?") .. "-" .. (GetRealmName() or "?")
end

function ns.ClassInfo()
	local _, file, id = UnitClass("player")
	return file, id
end

local function Defaults(target, defaults)
	for k, v in pairs(defaults) do
		if target[k] == nil then target[k] = v end
	end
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
	Defaults(db.settings, ns.DEFAULT_SETTINGS)
	db.settings.look = db.settings.look or {}
	Defaults(db.settings.look, ns.LOOK_DEFAULTS)
	if db.settings.rebuffPlacement == "sheet" then db.settings.rebuffPlacement = "tracker" end -- 0.4 name
	db.chars = db.chars or {}
	local key = ns.CharKey()
	db.chars[key] = db.chars[key] or {}
	local char = db.chars[key]
	char.bank = char.bank or {}
	char.class = select(1, ns.ClassInfo())
	char.faction = UnitFactionGroup and UnitFactionGroup("player") or char.faction
	char.name, char.realm = ns.PlayerName(), GetRealmName()
	char.classID = select(2, ns.ClassInfo())
	ns.db, ns.char, ns.settings = db, char, db.settings
	-- /cons demo's made-up characters and presets: never past a reload
	for k, c in pairs(db.chars) do if c.demo then db.chars[k] = nil end end
	for i = #db.presets, 1, -1 do if db.presets[i].demo then table.remove(db.presets, i) end end
	-- shown or not, per character: the tracker, the rebuff button
	if char.hidden then char.trackerHidden, char.buttonHidden, char.hidden = true, true, nil end
	if char.buttonHidden == nil and db.settings.rebuffShown == false then char.buttonHidden = true end
end

-- The tracker and the rebuff button hidden on this character (Settings,
-- the minimap button's right-click, /cons hide). Hidden means hidden, the
-- Settings tab open or not: its previews show them.
function ns.TrackerHidden() return ns.char and ns.char.trackerHidden or false end
function ns.ButtonHidden() return ns.char and ns.char.buttonHidden or false end
function ns.SetHidden(tracker, button)
	if tracker ~= nil then ns.char.trackerHidden = tracker or nil end
	if button ~= nil then
		ns.char.buttonHidden = button or nil
		ns.settings.rebuffShown = nil -- older versions: for every character
	end
	if ns.TrackerUI then ns.TrackerUI.Refresh(); ns.TrackerUI.UpdateShown() end
	if ns.Rebuff then ns.Rebuff.Place(); ns.Rebuff.Refresh() end
	if ns.ConfigUI and ns.ConfigUI.RefreshSettings then ns.ConfigUI.RefreshSettings() end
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
	for _, m in ipairs(ns.modules) do
		if m.OnLogin then ns.SafeCall((m.name or "module") .. ".OnLogin", m.OnLogin) end
	end
end)
