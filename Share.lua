-- ShConsums - Share
-- A preset as a line of text to copy (Discord, another account) and back:
--   SHC1;<name>;<class>;<icon>;<auto>;<conditions>;<items>
-- conditions "g:solo+party/i:raid/s:20+40" (group, instance type, raid
-- size; never the places, whose names depend on the client's language, nor
-- the spec: each character has its own two),
-- items "id.want[.flags]" by commas, flags m / o / a (main / off hand, auto)
-- x (disabled), l (Light) and n (use manually); a version that does
-- not know a flag ignores it. Text fields are %-escaped for ; , / ~ % and the pipe (the
-- game reads a pipe as an escape code), so the line pastes as it is.
-- An import is always a new preset of this character's class, made by it.
local _, ns = ...
local L = ns.L -- the client's language (Locales.lua)

local Share = {}
ns.Share = Share

local PREFIX = "SHC1"
local CONDS = { { "g", "group" }, { "i", "instance" }, { "s", "size" } }

local function Escape(s)
	return (tostring(s or ""):gsub("[%%;,/~|]", function(c) return string.format("%%%02X", c:byte()) end))
end

local function Unescape(s)
	return (s:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end))
end

local function Split(s, sep)
	local out = {}
	for part in (s .. sep):gmatch("(.-)" .. sep) do out[#out + 1] = part end
	return out
end

local function SortedKeys(set)
	local keys = {}
	for k, v in pairs(set or {}) do if v then keys[#keys + 1] = tostring(k) end end
	table.sort(keys)
	return keys
end

local SLOT_FLAG = { mh = "m", oh = "o", auto = "a" }
function Share.Encode(p)
	local cond = {}
	for _, c in ipairs(CONDS) do
		local keys = SortedKeys(p.cond and p.cond[c[2]])
		if #keys > 0 then cond[#cond + 1] = c[1] .. ":" .. table.concat(keys, "+") end
	end
	local items = {}
	for _, e in ipairs(p.items or {}) do
		local flags = (SLOT_FLAG[e.slot] or "") .. (e.off and "x" or "") .. (e.light and "l" or "") .. (e.manual and "n" or "")
		items[#items + 1] = e.id .. "." .. (e.want or 0) .. (flags ~= "" and ("." .. flags) or "")
	end
	return table.concat({ PREFIX, Escape(p.name), p.class or "", Escape(p.icon or ""), p.auto and "1" or "0",
		table.concat(cond, "/"), table.concat(items, ",") }, ";")
end

-- Whether the game knows an item (a trinket dropped in a preset is not in
-- the catalog but is a real item).
local function Known(id)
	if ns.Catalog.Get(id) then return true end
	local info = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
	return info ~= nil and info(id) ~= nil
end

-------------------------------------------------------------------------------
-- A WoWSims export (Export > JSON, with the consumables): its player's
-- "consumables" (ConsumesSpec in proto/common.proto) as a preset. The
-- chosen ones only: not the "potions" and "conjuredItems" lists (every one
-- available) nor the item swap's.
-------------------------------------------------------------------------------
local SIM_FIELDS = {
	flaskId = true, foodId = true, conjuredId = true, explosiveId = true,
	offensivePotId = true, defensivePotId = true, resourcePotId = true,
	elixirIds = true, extraIds = true,
	mhImbueId = "mh", mhWeaponImbueId = "mh", ohImbueId = "oh", ohWeaponImbueId = "oh",
}
local SIM_CLASSES = { DeathKnight = "DEATHKNIGHT" }

-- The text of the object after "key": {...}, braces counted.
local function JsonObject(text, key)
	local start = text:find('"' .. key .. '"%s*:%s*{')
	if not start then return nil end
	local open = text:find("{", start, true)
	local depth = 0
	for i = open, #text do
		local c = text:sub(i, i)
		if c == "{" then depth = depth + 1 elseif c == "}" then
			depth = depth - 1
			if depth == 0 then return text:sub(open + 1, i - 1) end
		end
	end
end

function Share.DecodeWowSims(text)
	local body = JsonObject(text, "consumables")
	if not body then return nil, L["no consumables in this WoWSims export (tick Consumables when exporting)"] end
	local class = text:match('"class"%s*:%s*"Class(%a+)"')
	class = class and (SIM_CLASSES[class] or class:upper()) or nil
	local name = "WoWSims"
	if class then name = name .. " " .. (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class] or class:sub(1, 1) .. class:sub(2):lower()) end
	local data = { name = name, class = class, auto = true, cond = {}, items = {}, unknown = {}, fromWowSims = true }
	local seen, picks = {}, {}
	local function add(id, slot)
		id = tonumber(id)
		if not id or id == 0 or seen[id .. (slot or "")] or ns.Catalog.IsHealthstone(id) then return end
		seen[id .. (slot or "")] = true
		picks[#picks + 1] = { id, slot }
	end
	-- in the export's order
	for key, value in body:gmatch('"(%w+)"%s*:%s*([^,}]+)') do
		local field = SIM_FIELDS[key]
		if field then
			if value:find("^%s*%[") then
				-- a list: "elixirIds": [13452, 9187]
				local list = body:match('"' .. key .. '"%s*:%s*(%b[])')
				for id in (list or ""):gmatch("%d+") do add(id) end
			else
				add(value:match("%d+"), field ~= true and field or nil)
			end
		end
	end
	-- the hands chosen with the unknown items too: one is still on its hand
	for _, pick in ipairs(ns.Presets.AutoHands(picks)) do
		local id = pick[1]
		if Known(id) then
			local e = { id = id, slot = pick[2] }
			ns.Presets.SetDefaultManual(e)
			data.items[#data.items + 1] = e
		else data.unknown[#data.unknown + 1] = id end
	end
	if #data.items == 0 and #data.unknown == 0 then return nil, L["this WoWSims export has no consumables set"] end
	return data
end

-- The preset a line describes, or nil and why. data = { name, class, icon,
-- auto, cond, items, unknown = { ids the game does not know } }. A WoWSims
-- JSON export too.
function Share.Decode(text)
	text = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
	if text:sub(1, 1) == "{" then return Share.DecodeWowSims(text) end
	local f = Split(text, ";")
	if f[1] ~= PREFIX then return nil, L["neither a preset (it starts with %s) nor a WoWSims JSON export"]:format(PREFIX) end
	if #f ~= 7 then return nil, L["the text is cut or changed"] end
	local data = { name = Unescape(f[2]), class = f[3] ~= "" and f[3] or nil, icon = f[4] ~= "" and Unescape(f[4]) or nil,
		auto = f[5] ~= "0", cond = {}, items = {}, unknown = {} }
	if data.name == "" then data.name = L["Imported preset"] end
	if f[6] ~= "" then
		for _, part in ipairs(Split(f[6], "/")) do
			local key, values = part:match("^(%a):(.+)$")
			local field
			for _, c in ipairs(CONDS) do if c[1] == key then field = c[2] end end
			if not field then return nil, L["the conditions are not readable"] end
			data.cond[field] = {}
			for _, v in ipairs(Split(values, "+")) do data.cond[field][tonumber(v) or v] = true end
		end
	end
	if f[7] ~= "" then
		for _, part in ipairs(Split(f[7], ",")) do
			local id, want, flags = part:match("^(%d+)%.(%d+)%.?(%a*)$")
			id, want = tonumber(id), tonumber(want)
			if not id then return nil, L["the consumables are not readable"] end
			if ns.Catalog.IsHealthstone(id) then -- not in presets: the Raid buffs tab's
			elseif Known(id) then
				data.items[#data.items + 1] = { id = id, want = want,
					slot = flags:find("m") and "mh" or (flags:find("o") and "oh") or (flags:find("a") and "auto") or nil, off = flags:find("x") and true or nil,
					light = flags:find("l") and true or nil, manual = flags:find("n") and true or nil }
			else
				data.unknown[#data.unknown + 1] = id
			end
		end
	end
	return data
end

-- A new preset from decoded data: this character's, shared with its class
-- like a preset it makes. A name already taken gets "(imported)". The marks
-- are the export's, Manual too (WoWSims has none: the default ones).
function Share.Import(data)
	local name = data.name
	for _, q in ipairs(ns.Presets.Mine()) do
		if q.name == name then name = name .. L[" (imported)"]; break end
	end
	local p = ns.Presets.New(name)
	p.icon, p.auto, p.cond, p.unset = data.icon, data.auto, data.cond or {}, nil
	for _, e in ipairs(data.items) do
		if not ns.Catalog.IsHealthstone(e.id) then -- the Raid buffs tab's
			local item = { id = e.id, want = e.want, slot = e.slot, off = e.off, light = e.light, manual = e.manual }
			if not item.want then ns.Presets.SetDefaultWant(item) end -- WoWSims: a stack
			p.items[#p.items + 1] = item
		end
	end
	ns.Presets.MergeHands(p)
	if data.fromWowSims then
		for _, e in ipairs(p.items) do
			if e.manual then ns.ConfigUI.ManualTip(p, e.id) break end
		end
	end
	ns.Presets.Changed()
	return p
end

-- What the import confirmation says about a line before it is taken.
function Share.Summary(data)
	local lines = { L["Import \"%s\": %d consumable(s)?"]:format(data.name, #data.items) }
	local class = ns.ClassInfo()
	if data.class and data.class ~= class then
		local name = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[data.class] or data.class
		lines[#lines + 1] = L["Made for %s: what your class cannot use stays aside."]:format(name)
	end
	if #data.unknown > 0 then
		lines[#lines + 1] = L["%d unknown item(s) left out."]:format(#data.unknown)
	end
	return table.concat(lines, "\n")
end
