-- ShConsums - Share
-- A preset as a line of text to copy (Discord, another account) and back:
--   SHC1;<name>;<class>;<icon>;<auto>;<conditions>;<items>
-- conditions "g:solo+party/i:raid/s:20+40" (group, instance type, raid
-- size; never the places, whose names depend on the client's language),
-- items "id.want[.flags]" by commas, flags m / o (main / off hand) and x
-- (disabled). Text fields are %-escaped for ; , / ~ % and the pipe (the
-- game reads a pipe as an escape code), so the line pastes as it is.
-- An import is always a new preset of this character's class, made by it.
local _, ns = ...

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

function Share.Encode(p)
	local cond = {}
	for _, c in ipairs(CONDS) do
		local keys = SortedKeys(p.cond and p.cond[c[2]])
		if #keys > 0 then cond[#cond + 1] = c[1] .. ":" .. table.concat(keys, "+") end
	end
	local items = {}
	for _, e in ipairs(p.items or {}) do
		local flags = (e.slot == "mh" and "m" or (e.slot == "oh" and "o" or "")) .. (e.off and "x" or "")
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

-- The preset a line describes, or nil and why. data = { name, class, icon,
-- auto, cond, items, unknown = { ids the game does not know } }.
function Share.Decode(text)
	text = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
	local f = Split(text, ";")
	if f[1] ~= PREFIX then return nil, "not a preset (it starts with " .. PREFIX .. ")" end
	if #f ~= 7 then return nil, "the text is cut or changed" end
	local data = { name = Unescape(f[2]), class = f[3] ~= "" and f[3] or nil, icon = f[4] ~= "" and Unescape(f[4]) or nil,
		auto = f[5] ~= "0", cond = {}, items = {}, unknown = {} }
	if data.name == "" then data.name = "Imported preset" end
	if f[6] ~= "" then
		for _, part in ipairs(Split(f[6], "/")) do
			local key, values = part:match("^(%a):(.+)$")
			local field
			for _, c in ipairs(CONDS) do if c[1] == key then field = c[2] end end
			if not field then return nil, "the conditions are not readable" end
			data.cond[field] = {}
			for _, v in ipairs(Split(values, "+")) do data.cond[field][tonumber(v) or v] = true end
		end
	end
	if f[7] ~= "" then
		for _, part in ipairs(Split(f[7], ",")) do
			local id, want, flags = part:match("^(%d+)%.(%d+)%.?(%a*)$")
			id, want = tonumber(id), tonumber(want)
			if not id then return nil, "the consumables are not readable" end
			if Known(id) then
				data.items[#data.items + 1] = { id = id, want = want,
					slot = flags:find("m") and "mh" or (flags:find("o") and "oh" or nil), off = flags:find("x") and true or nil }
			else
				data.unknown[#data.unknown + 1] = id
			end
		end
	end
	return data
end

-- A new preset from decoded data: this character's, shared with its class
-- like a preset it makes. A name already taken gets "(imported)".
function Share.Import(data)
	local name = data.name
	for _, q in ipairs(ns.Presets.Mine()) do
		if q.name == name then name = name .. " (imported)"; break end
	end
	local p = ns.Presets.New(name)
	p.icon, p.auto, p.cond = data.icon, data.auto, data.cond or {}
	for _, e in ipairs(data.items) do
		p.items[#p.items + 1] = { id = e.id, want = e.want, slot = e.slot, off = e.off }
	end
	ns.Presets.Changed()
	return p
end

-- What the import confirmation says about a line before it is taken.
function Share.Summary(data)
	local lines = { string.format("Import \"%s\": %d consumable%s?", data.name, #data.items, #data.items == 1 and "" or "s") }
	local class = ns.ClassInfo()
	if data.class and data.class ~= class then
		local name = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[data.class] or data.class
		lines[#lines + 1] = "Made for " .. name .. ": what your class cannot use stays aside."
	end
	if #data.unknown > 0 then
		lines[#lines + 1] = #data.unknown .. " unknown item" .. (#data.unknown == 1 and "" or "s") .. " left out."
	end
	return table.concat(lines, "\n")
end
