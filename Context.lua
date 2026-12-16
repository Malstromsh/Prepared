-- ShConsums - Context
-- Where the character is and with whom, for the presets' conditions:
--   group    : "solo", "party" or "raid"
--   instance : "world", "dungeon", "raid", "pvp" or "arena"
--   size     : maximum players of the raid instance (10, 20, 40...), else nil
--   places   : "inst:<instanceID>" inside an instance, else "map:<uiMapID>"
--              for the zone and its parent zones
--   spec     : active talent set (1 or 2), nil when the client has no API
-- Every change bumps Context.version and calls the listeners.
local _, ns = ...
local L = ns.L -- the client's language (Locales.lua)

local Context = { name = "Context", version = 0, group = "solo", instance = "world", places = {} }
ns.Context = Context

local INSTANCE_TYPES = { none = "world", party = "dungeon", raid = "raid", pvp = "pvp", arena = "arena", scenario = "dungeon" }

-- instanceID (8th return of GetInstanceInfo) -> { enUS name, kind }.
-- The catalog also learns every instance and zone visited (db.placeNames).
Context.INSTANCES = {
	[389] = { L["Ragefire Chasm"], "dungeon" }, [43] = { L["Wailing Caverns"], "dungeon" }, [36] = { L["The Deadmines"], "dungeon" },
	[33] = { L["Shadowfang Keep"], "dungeon" }, [48] = { L["Blackfathom Deeps"], "dungeon" }, [34] = { L["The Stockade"], "dungeon" },
	[90] = { L["Gnomeregan"], "dungeon" }, [47] = { L["Razorfen Kraul"], "dungeon" }, [189] = { L["Scarlet Monastery"], "dungeon" },
	[129] = { L["Razorfen Downs"], "dungeon" }, [70] = { L["Uldaman"], "dungeon" }, [209] = { L["Zul'Farrak"], "dungeon" },
	[349] = { L["Maraudon"], "dungeon" }, [109] = { L["The Temple of Atal'Hakkar"], "dungeon" }, [230] = { L["Blackrock Depths"], "dungeon" },
	[229] = { L["Blackrock Spire"], "dungeon" }, [429] = { L["Dire Maul"], "dungeon" }, [329] = { L["Stratholme"], "dungeon" },
	[289] = { L["Scholomance"], "dungeon" },
	[409] = { L["Molten Core"], "raid" }, [249] = { L["Onyxia's Lair"], "raid" }, [309] = { L["Zul'Gurub"], "raid" },
	[469] = { L["Blackwing Lair"], "raid" }, [509] = { L["Ruins of Ahn'Qiraj"], "raid" }, [531] = { L["Temple of Ahn'Qiraj"], "raid" },
	[533] = { L["Naxxramas"], "raid" },
	[489] = { L["Warsong Gulch"], "pvp" }, [529] = { L["Arathi Basin"], "pvp" }, [30] = { L["Alterac Valley"], "pvp" },
}

Context.GROUPS = { { key = "solo", label = L["Solo"] }, { key = "party", label = L["Party"] }, { key = "raid", label = L["Raid group"] } }
Context.INSTANCE_KINDS = { { key = "world", label = L["Open world"] }, { key = "dungeon", label = L["Dungeon"] },
	{ key = "raid", label = L["Raid instance"] }, { key = "pvp", label = L["Battleground"] }, { key = "arena", label = L["Arena"] } }
Context.SIZES = { 5, 10, 20, 25, 40 }
Context.SPECS = { { key = 1, label = L["Spec 1"] }, { key = 2, label = L["Spec 2"] } }

-- Dual spec: Forever has C_SpecializationInfo.GetActiveSpecGroup (no
-- GetActiveTalentGroup). Without it the condition is neither offered nor
-- applied.
function Context.HasSpecs()
	return C_SpecializationInfo ~= nil and type(C_SpecializationInfo.GetActiveSpecGroup) == "function"
end

local function ActiveSpec()
	if not Context.HasSpecs() then return nil end
	local ok, n = pcall(C_SpecializationInfo.GetActiveSpecGroup)
	n = ok and ns.Public(n) or nil
	return (n == 1 or n == 2) and n or nil
end

local listeners = {}
function Context.Listen(fn) table.insert(listeners, fn) end

local function Changed()
	Context.version = Context.version + 1
	for _, fn in ipairs(listeners) do ns.SafeCall("Context listener", fn) end
end

local function SameSet(a, b)
	for k in pairs(a) do if not b[k] then return false end end
	for k in pairs(b) do if not a[k] then return false end end
	return true
end

function Context.PlaceName(key)
	local names = ns.db and ns.db.placeNames
	if names and names[key] then return names[key] end
	local inst = tonumber(key:match("^inst:(%d+)$"))
	if inst then
		local name = GetRealZoneText and GetRealZoneText(inst)
		if type(name) == "string" and name ~= "" then return name end
		return Context.INSTANCES[inst] and Context.INSTANCES[inst][1] or key
	end
	local map = tonumber(key:match("^map:(%d+)$"))
	local info = map and C_Map and C_Map.GetMapInfo(map)
	return info and info.name or key
end

-- Places a preset can name: the built-in instances plus every place visited.
function Context.KnownPlaces()
	local out, seen = {}, {}
	local function add(key, kind)
		if seen[key] then return end
		seen[key] = true
		out[#out + 1] = { key = key, kind = kind, name = Context.PlaceName(key) }
	end
	for id, info in pairs(Context.INSTANCES) do add("inst:" .. id, info[2]) end
	for key, _ in pairs(ns.db and ns.db.placeNames or {}) do
		local kind = ns.db.placeKinds and ns.db.placeKinds[key] or (key:match("^map:") and "zone" or "dungeon")
		add(key, kind)
	end
	table.sort(out, function(a, b) return a.name < b.name end)
	return out
end

function Context.Update()
	local group = (IsInRaid and IsInRaid() and "raid") or (IsInGroup and IsInGroup() and "party") or "solo"
	local name, itype, _, _, maxPlayers, _, _, instanceID = GetInstanceInfo()
	itype = ns.Public(itype) or "none"
	local instance = INSTANCE_TYPES[itype] or itype
	local size = (instance == "raid" and tonumber(ns.Public(maxPlayers)) or nil)
	if size == 0 then size = nil end
	local places, primary = {}, nil
	instanceID = tonumber(ns.Public(instanceID))
	if itype ~= "none" and instanceID then
		primary = "inst:" .. instanceID
		places[primary] = true
		name = ns.Public(name)
		if name and name ~= "" and ns.db then
			ns.db.placeNames = ns.db.placeNames or {}
			ns.db.placeKinds = ns.db.placeKinds or {}
			ns.db.placeNames[primary] = name
			ns.db.placeKinds[primary] = instance
		end
	elseif C_Map and C_Map.GetBestMapForUnit then
		local id, guard = C_Map.GetBestMapForUnit("player"), 0
		while id and id > 0 and guard < 8 do
			local info = C_Map.GetMapInfo(id)
			if not info then break end
			if (info.mapType or 0) >= 3 then -- zones and below; not continents
				places["map:" .. id] = true
				if not primary or info.mapType == 3 then primary = "map:" .. id end
			end
			id = info.parentMapID
			guard = guard + 1
		end
	end
	Context.primary = primary
	-- the talents change out of combat only: a change seen during a fight
	-- (the switch just before it) waits for its end
	local spec = Context.spec
	if spec == nil or not ns.InCombat() then
		spec = ActiveSpec() or spec
		Context.specPending = nil
	end
	if group == Context.group and instance == Context.instance and size == Context.size and spec == Context.spec and SameSet(places, Context.places) then
		return
	end
	Context.group, Context.instance, Context.size, Context.places, Context.spec = group, instance, size, places, spec
	Changed()
end

-- Snapshot handed to the conditions.
function Context.Get()
	return { group = Context.group, instance = Context.instance, size = Context.size, places = Context.places, spec = Context.spec }
end

-- "Solo, Open world, Ironforge": where the character is, for the menus.
function Context.DescribeHere()
	local function label(list, key)
		for _, e in ipairs(list) do if e.key == key then return e.label end end
		return key
	end
	local parts = { label(Context.GROUPS, Context.group), label(Context.INSTANCE_KINDS, Context.instance) }
	if Context.size then parts[#parts + 1] = L["%d players"]:format(Context.size) end
	if Context.primary then parts[#parts + 1] = Context.PlaceName(Context.primary) end
	return table.concat(parts, ", ")
end

function Context.Describe()
	local places = {}
	for k in pairs(Context.places) do places[#places + 1] = Context.PlaceName(k) end
	table.sort(places)
	return string.format("%s, %s%s%s%s", Context.group, Context.instance, Context.size and (" " .. Context.size) or "",
		Context.spec and (", spec " .. Context.spec) or "",
		#places > 0 and (", " .. table.concat(places, " / ")) or "")
end

-------------------------------------------------------------------------------
-- Conditions: { group = set, instance = set, size = set, places = set,
-- spec = set }.
-- Every condition set must contain the current value (an absent or empty set
-- matches anything); within a set any value matches. An unknown spec (no API)
-- does not hold a preset back.
-------------------------------------------------------------------------------
local function IsEmpty(t) return not t or next(t) == nil end

function Context.Matches(cond, ctx)
	ctx = ctx or Context.Get()
	if not cond then return true end
	if not IsEmpty(cond.group) and not cond.group[ctx.group] then return false end
	if not IsEmpty(cond.instance) and not cond.instance[ctx.instance] then return false end
	if not IsEmpty(cond.size) and not (ctx.size and cond.size[ctx.size]) then return false end
	if not IsEmpty(cond.spec) and ctx.spec and not cond.spec[ctx.spec] then return false end
	if not IsEmpty(cond.places) then
		local any = false
		for key in pairs(ctx.places or {}) do if cond.places[key] then any = true break end end
		if not any then return false end
	end
	return true
end

function Context.IsAny(cond)
	return not cond or (IsEmpty(cond.group) and IsEmpty(cond.instance) and IsEmpty(cond.size) and IsEmpty(cond.places)
		and IsEmpty(cond.spec))
end

-- Short text of a condition, for the preset list and the tracker title.
function Context.DescribeCond(cond)
	if Context.IsAny(cond) then return L["anywhere"] end
	local parts = {}
	local function labels(set, list)
		local out = {}
		for _, e in ipairs(list) do if set[e.key] then out[#out + 1] = e.label end end
		return table.concat(out, "/")
	end
	if not IsEmpty(cond.group) then parts[#parts + 1] = labels(cond.group, Context.GROUPS) end
	if not IsEmpty(cond.instance) then parts[#parts + 1] = labels(cond.instance, Context.INSTANCE_KINDS) end
	if not IsEmpty(cond.size) then
		local sizes = {}
		for _, n in ipairs(Context.SIZES) do if cond.size[n] then sizes[#sizes + 1] = tostring(n) end end
		parts[#parts + 1] = L["%s players"]:format(table.concat(sizes, "/"))
	end
	if not IsEmpty(cond.places) then
		local names = {}
		for key in pairs(cond.places) do names[#names + 1] = Context.PlaceName(key) end
		table.sort(names)
		parts[#parts + 1] = table.concat(names, "/")
	end
	if not IsEmpty(cond.spec) then parts[#parts + 1] = labels(cond.spec, Context.SPECS) end
	return table.concat(parts, ", ")
end

function Context.OnLogin()
	Context.Update()
	local update = ns.Debounce(0.3, Context.Update, "where you are")
	for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS",
		"GROUP_ROSTER_UPDATE", "RAID_INSTANCE_WELCOME" }) do
		ns.On(e, update)
	end
	ns.On("ACTIVE_TALENT_GROUP_CHANGED", function() Context.specPending = true; update() end)
	ns.On("PLAYER_REGEN_ENABLED", function() if Context.specPending then update() end end)
end
ns.RegisterModule(Context)
