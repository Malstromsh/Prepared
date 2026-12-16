-- ShConsums - Context
-- Where the character is and with whom, for the presets' conditions:
--   group    : "solo", "party" or "raid"
--   instance : "world", "dungeon", "raid", "pvp" or "arena"
--   size     : maximum players of the raid instance (10, 20, 40...), else nil
--   places   : "inst:<instanceID>" inside an instance, else "map:<uiMapID>"
--              for the zone and its parent zones
--   spec     : active talent set (1 or 2), nil without dual spec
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
-- The two talent sets, named as in the game's talent window.
Context.SPECS = {
	{ key = 1, label = DUAL_SPEC_PRIMARY or TALENT_SPEC_PRIMARY or L["Primary"] },
	{ key = 2, label = DUAL_SPEC_SECONDARY or TALENT_SPEC_SECONDARY or L["Secondary"] },
}

-- Dual spec: Forever has GetNumSpecGroups and C_SpecializationInfo's
-- GetActiveSpecGroup (no GetNumTalentGroups / GetActiveTalentGroup). Bought
-- at level 40: until then one set, and the spec conditions count as Both
-- (Context.dualSpec false, Context.spec nil), as without the API.
-- Returns dualSpec, spec; a value that cannot be read: the last one known.
local function ReadSpecs()
	local api = C_SpecializationInfo and C_SpecializationInfo.GetActiveSpecGroup
	if not api or not GetNumSpecGroups then return false, nil end
	local ok, count = pcall(GetNumSpecGroups)
	count = ok and ns.Public(count) or nil
	if type(count) ~= "number" then return Context.dualSpec, Context.spec end
	if count < 2 then return false, nil end
	local okSpec, spec = pcall(api)
	spec = okSpec and ns.Public(spec) or nil
	return true, (spec == 1 or spec == 2) and spec or Context.spec
end

-- The class's trees in the talent window's order, with the points a talent
-- set has in each. Each set is a trait config of its own; the trees are the
-- node groups of its one trait tree.
local function ReadTrees(spec)
	local config = C_SpecializationInfo.GetCombatConfigIDForSpecGroup(spec)
	local info = config and C_Traits.GetConfigInfo(config)
	local treeID = info and info.treeIDs and info.treeIDs[1]
	if not treeID then return nil end
	local trees, ids, spent = {}, {}, {}
	for i, g in ipairs(C_Traits.GetGroupDisplayInfoByTreeID(treeID) or {}) do trees[i] = g end
	table.sort(trees, function(a, b) return a.orderIndex < b.orderIndex end)
	for i, g in ipairs(trees) do ids[i] = g.groupID end
	for _, g in ipairs(C_Traits.GetGroupCurrencyInfo(config, ids) or {}) do
		local currency = g.currencyInfos and g.currencyInfos[1]
		spent[g.traitNodeGroupID] = currency and ns.Public(currency.spent)
	end
	local out = {}
	for i, g in ipairs(trees) do out[i] = { name = ns.Public(g.displayName), points = spent[g.groupID] or 0 } end
	return out
end

-- Index and name of the tree holding the most points of a talent set (the
-- first one on a tie), nil when the set is empty or cannot be read. Without
-- spec: the active set (the first one without dual spec, where Context.spec
-- is nil).
function Context.TopTree(spec)
	if not (C_Traits and C_SpecializationInfo and C_SpecializationInfo.GetCombatConfigIDForSpecGroup) then return nil end
	if not spec then
		local ok, active = pcall(C_SpecializationInfo.GetActiveSpecGroup)
		active = ok and ns.Public(active) or nil
		spec = (active == 1 or active == 2) and active or Context.spec or 1
	end
	local ok, trees = pcall(ReadTrees, spec)
	local best, most = nil, 0
	for i, t in ipairs(ok and trees or {}) do
		if t.points > most then best, most = i, t.points end
	end
	if best then return best, trees[best].name end
end

-- "Primary (Balance)", or "Primary" for an empty set.
function Context.SpecLabel(spec)
	local label = Context.SPECS[spec].label
	local _, tree = Context.TopTree(spec)
	return tree and tree ~= "" and ("%s (%s)"):format(label, tree) or label
end

-- The talent set a condition asks for (1 or 2), nil for both.
function Context.CondSpec(cond)
	local set = cond and cond.spec
	return set and (set[1] and 1 or set[2] and 2) or nil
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
	-- the talent sets are read out of combat only (at login whatever happens,
	-- then again after the fight): a change seen during a fight waits for its end
	local dual, spec = Context.dualSpec, Context.spec
	local fight = ns.InCombat()
	if not fight or dual == nil then
		dual, spec = ReadSpecs()
		Context.specPending = fight or nil
	end
	if group == Context.group and instance == Context.instance and size == Context.size and spec == Context.spec
		and dual == Context.dualSpec and SameSet(places, Context.places) then
		return
	end
	Context.group, Context.instance, Context.size, Context.places = group, instance, size, places
	Context.dualSpec, Context.spec = dual, spec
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
-- matches anything); within a set any value matches. Without dual spec the
-- spec asked counts for nothing: it holds no preset back and is not described.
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
		and not (Context.dualSpec and Context.CondSpec(cond)))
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
	local spec = Context.dualSpec and Context.CondSpec(cond)
	if spec then parts[#parts + 1] = Context.SpecLabel(spec) end
	return table.concat(parts, ", ")
end

function Context.OnLogin()
	Context.Update()
	local update = ns.Debounce(0.3, Context.Update, "where you are")
	for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS",
		"GROUP_ROSTER_UPDATE", "RAID_INSTANCE_WELCOME" }) do
		ns.On(e, update)
	end
	-- the active set changed, or the second one bought
	local function specs()
		Context.specPending = true
		if not ns.InCombat() then update() end
	end
	ns.On("ACTIVE_TALENT_GROUP_CHANGED", specs)
	ns.On("PLAYER_TALENT_UPDATE", specs)
	ns.On("PLAYER_REGEN_ENABLED", function() if Context.specPending then update() end end)
end
ns.RegisterModule(Context)
