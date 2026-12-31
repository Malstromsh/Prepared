-- ShConsums - Catalog
-- The consumables the item picker offers: the generated data (Data.lua) plus
-- the items added by hand, filtered by the character's class and roles.
local _, ns = ...
local L = ns.L -- the client's language (Locales.lua)

local Catalog = { name = "Catalog" }
ns.Catalog = Catalog

-- Picker order and labels of the kinds.
Catalog.KINDS = {
	{ key = "flask", label = L["Flasks"] },
	{ key = "elixir", label = L["Elixirs & Jujus"] },
	{ key = "food", label = L["Food"] },
	{ key = "weapon", label = L["Weapon stones & oils"] },
	{ key = "imbue", label = L["Poisons & weapon imbues"] },
	{ key = "scroll", label = L["Scrolls"] },
	{ key = "potion", label = L["Potions"] },
	{ key = "conjured", label = L["Runes, gems & tea"] },
	{ key = "explosive", label = L["Explosives"] },
	{ key = "other", label = L["Other"] },
	{ key = "device", label = L["Devices"] },
	{ key = "herb", label = L["Herbs"] },
	{ key = "bandage", label = L["Bandages"] },
}
Catalog.KIND_LABEL = {}
for _, k in ipairs(Catalog.KINDS) do Catalog.KIND_LABEL[k.key] = k.label end

-- Kinds that enchant a weapon (tracked on the weapon, not as an aura).
Catalog.WEAPON_KINDS = { weapon = true, imbue = true }

Catalog.ROLES = {
	{ key = "P", label = L["Physical damage"] },
	{ key = "T", label = L["Tank"] },
	{ key = "C", label = L["Caster damage"] },
	{ key = "H", label = L["Healer"] },
}

-- Roles of each talent tree, in tree order.
local TREE_ROLES = {
	DRUID = { "C", "PT", "H" }, WARRIOR = { "P", "P", "TP" }, PALADIN = { "H", "TP", "P" },
	PRIEST = { "H", "H", "C" }, SHAMAN = { "C", "P", "H" }, MAGE = { "C", "C", "C" },
	WARLOCK = { "C", "C", "C" }, ROGUE = { "P", "P", "P" }, HUNTER = { "P", "P", "P" },
}

local byId, byName = {}, {}
Catalog.byId = byId
local sameBuff -- Catalog.SameBuff's foods by what they give, built when asked
local searchIndex -- Catalog.Search's words of each consumable, built when asked
local groups, flaskGroups = {}, {} -- Catalog.GroupMembers' lists, by exclusive group
local rivals = {} -- Catalog.Rivals' lists, by item id

-- Where a consumable stands among the others: its item level when it requires
-- no level (lvl 1: usable from the start, as the Jujus are), else that level.
-- What the character can use is c.lvl alone.
local function ItemRank(c)
	return c.il or c.lvl or 0
end

function Catalog.Build()
	sameBuff, searchIndex = nil, nil
	groups, flaskGroups = {}, {}
	rivals = {}
	wipe(byId)
	wipe(byName)
	for _, c in ipairs(ns.CONSUMABLES or {}) do
		byId[c.id] = c
		-- the same consumable under several ids (the healthstones of each
		-- Improved Healthstone talent rank) counts as one
		local key = c.k .. ":" .. c.n
		byName[key] = byName[key] or {}
		table.insert(byName[key], c.id)
	end
	for _, ids in pairs(byName) do table.sort(ids) end
	for id in pairs(ns.db and ns.db.custom or {}) do
		if not byId[id] then
			local fn = (C_Item and C_Item.GetItemSpell) or GetItemSpell
			local spellID
			if fn then
				local ok, _, sid = pcall(fn, id)
				spellID = ok and sid or nil
			end
			byId[id] = { id = id, k = "other", n = "item:" .. id, b = ns.Public(spellID), r = "", custom = true }
		end
	end
end

function Catalog.Get(id) return byId[id] end

-- The other Well Fed foods that give exactly the same (Agility +20: Flank au
-- Poivre and Swiftstrike Steak), by name; empty for anything else.
function Catalog.SameBuff(id)
	local c = byId[id]
	if not (c and c.k == "food" and c.s and not Catalog.Stacks(id)) then return {} end
	if not sameBuff then
		sameBuff = {}
		for _, o in pairs(byId) do
			if o.k == "food" and o.s and not Catalog.Stacks(o.id) then
				sameBuff[o.s] = sameBuff[o.s] or {}
				table.insert(sameBuff[o.s], o)
			end
		end
		for _, list in pairs(sameBuff) do table.sort(list, function(a, b) return a.n < b.n end) end
	end
	local out = {}
	for _, o in ipairs(sameBuff[c.s] or {}) do
		if o.id ~= id then out[#out + 1] = o.id end
	end
	return out
end

-- Words of the kinds, beside their labels (English and the client's):
-- what a player types for them.
local KIND_WORDS = {
	elixir = { "elixir" }, flask = { "flask" }, food = { "food", "meal" }, scroll = { "scroll" },
	potion = { "potion", "pot" }, weapon = { "stone", "oil", "weightstone", "sharpening" },
	imbue = { "poison", "imbue" }, conjured = { "rune", "tea" }, explosive = { "bomb", "explosive" },
	bandage = { "bandage" },
}
-- Short words for the stats: the whole word typed means the stat, no
-- more (sp is spell power, not spirit).
local STAT_ABBR = {
	str = "strength", agi = "agility", sta = "stamina", stam = "stamina", int = "intellect", spi = "spirit",
	ap = "attack power", rap = "ranged attack power", sp = "spell power", mp5 = "mana per 5 sec",
	hp5 = "health per 5 sec", res = "resistance", resist = "resistance", dmg = "damage",
}

-- Each consumable's words of its kind and its stats (built when first
-- searched, again after Build).
local function SearchIndex()
	if searchIndex then return searchIndex end
	searchIndex = {}
	for _, c in ipairs(ns.CONSUMABLES or {}) do
		local kinds, stats = {}, {}
		local function addWords(list, text)
			for word in tostring(text or ""):lower():gmatch("[^%s&,]+") do list[#list + 1] = word end
		end
		for _, w in ipairs(KIND_WORDS[c.k] or {}) do kinds[#kinds + 1] = w end
		addWords(kinds, c.k)
		addWords(kinds, Catalog.KIND_LABEL[c.k])
		for _, label in ipairs(Catalog.StatLabels(c)) do
			stats[#stats + 1] = label:lower()
			local translated = L[label]
			if translated and translated ~= label then stats[#stats + 1] = translated:lower() end
		end
		searchIndex[c.id] = { kinds = kinds, stats = stats }
	end
	return searchIndex
end

local function StartsWord(phrase, word)
	if phrase:sub(1, #word) == word then return true end
	return phrase:find(" " .. word, 1, true) ~= nil
end

-- How a word typed matches a consumable: "name", "kind", "stat" or nil.
local function WordMatch(c, entry, word, en, local_)
	local abbr = STAT_ABBR[word]
	-- a stat's short word is that stat ("sp" is not in "Spirit")
	if not abbr and (en:find(word, 1, true) or (local_ and local_:find(word, 1, true))) then return "name" end
	for _, k in ipairs(entry.kinds) do
		if k:sub(1, #word) == word then return "kind" end
	end
	for _, s in ipairs(entry.stats) do
		if abbr then
			if s:find(abbr, 1, true) then return "stat" end
		elseif StartsWord(s, word) then
			return "stat"
		end
	end
end

-- The consumables whose name holds the text typed (its English name, or
-- its name in the client's language once the game has it), the ones that
-- start with it first, then by level; then those where every word typed
-- is in the name, the kind or the stats ("elixir str": the Strength
-- elixirs), those naming the kind first: at most max. Each keystroke: a
-- pass over a few hundred consumables, no request to the game (no item
-- loading).
function Catalog.Search(text, max)
	text = type(text) == "string" and text:lower():gsub("^%s+", ""):gsub("%s+$", "") or ""
	if #text < 2 then return {} end
	local words = {}
	for word in text:gmatch("%S+") do
		if #word >= 2 then words[#words + 1] = word end
	end
	local index = #words > 0 and SearchIndex() or {}
	local first, rest, byKind, byStat = {}, {}, {}, {}
	local nameByID = C_Item and C_Item.GetItemNameByID
	for _, c in ipairs(ns.CONSUMABLES or {}) do
		if not Catalog.IsHealthstone(c.id) and (Catalog.Equivalents(c.id)[1] == c.id) then
			local en = c.n:lower()
			local local_ = nameByID and nameByID(c.id)
			local_ = type(local_) == "string" and local_:lower() or nil
			if en:sub(1, #text) == text or (local_ and local_:sub(1, #text) == text) then
				first[#first + 1] = c
			elseif en:find(text, 1, true) or (local_ and local_:find(text, 1, true)) then
				rest[#rest + 1] = c
			elseif #words > 0 and index[c.id] then
				-- every word somewhere: the name, the kind, the stats
				local kind, all = false, true
				for _, word in ipairs(words) do
					local how = WordMatch(c, index[c.id], word, en, local_)
					if not how then all = false break end
					kind = kind or how == "kind"
				end
				if all then table.insert(kind and byKind or byStat, c) end
			end
		end
	end
	local function byLevel(a, b)
		if ItemRank(a) ~= ItemRank(b) then return ItemRank(a) > ItemRank(b) end
		return a.n < b.n
	end
	table.sort(first, byLevel)
	table.sort(rest, byLevel)
	table.sort(byKind, byLevel)
	table.sort(byStat, byLevel)
	local out = {}
	for _, list in ipairs({ first, rest, byKind, byStat }) do
		for _, c in ipairs(list) do
			if #out >= (max or 10) then return out end
			out[#out + 1] = c
		end
	end
	return out
end

-------------------------------------------------------------------------------
-- Item names and icons (client cache; the English name until it is loaded)
-------------------------------------------------------------------------------
-- The item's name as the game knows it (its language), or nil while the
-- client has not loaded it (asked for). The global GetItemInfo is gone
-- from newer clients: C_Item first.
function Catalog.GameName(id)
	local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)
	if not name and C_Item and C_Item.GetItemInfo then name = C_Item.GetItemInfo(id) end
	if not name and GetItemInfo then name = GetItemInfo(id) end
	if name then return name end
	if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
	return nil
end

function Catalog.Name(id)
	local name = Catalog.GameName(id)
	if name then return name end
	local c = byId[id]
	return c and c.n or (id == Catalog.MAUARI_CACHE and "Cache of Mau'ari") or ("item:" .. id)
end

function Catalog.Icon(id)
	local icon = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)
	if not icon and GetItemIcon then icon = GetItemIcon(id) end
	return icon or 134400 -- question mark
end

-------------------------------------------------------------------------------
-- Roles and filtering
-------------------------------------------------------------------------------
-- Roles of the talent tree holding the most points, or every role of the
-- class without talents, or when they cannot be read.
function Catalog.SpecRoles()
	local class = ns.ClassInfo()
	local trees = TREE_ROLES[class]
	local roles = {}
	if not trees then
		for _, r in ipairs(Catalog.ROLES) do roles[r.key] = true end
		return roles
	end
	-- not GetTalentTabInfo: Forever has none, and the one another addon may
	-- define (ItemRack) always says 0 points
	local best = ns.Context.TopTree()
	if best and trees[best] then
		for r in trees[best]:gmatch(".") do roles[r] = true end
	else
		for _, t in ipairs(trees) do for r in t:gmatch(".") do roles[r] = true end end
	end
	return roles
end

-- Roles the picker shows: the character's own choice, else its talents.
function Catalog.ActiveRoles()
	if ns.char and ns.char.roles then return ns.char.roles end
	return Catalog.SpecRoles()
end

-- classID: another character's (its preset prepared by this one).
function Catalog.UsableByClass(c, classID)
	if not c.cls then return true end
	if not classID then classID = select(2, ns.ClassInfo()) end
	for _, id in ipairs(c.cls) do if id == classID then return true end end
	return false
end

-- Professions a consumable can require (WoWSims' profession IDs), with a
-- spell of the profession whose name is the skill line's in the client's
-- language, and the English name as a fallback.
local PROFESSIONS = { [4] = { spell = 4036, name = "Engineering" } }
local known -- { [profession ID] = true }, nil until read
function Catalog.ResetProfessions() known = nil end

-- True when the character has the profession, or when the client does not
-- say (then nothing is hidden). Many explosives no longer need Engineering
-- on Forever (Ez-Thro, SAF-T...): only those WoWSims marks need it.
function Catalog.HasProfession(prof)
	if not (GetNumSkillLines and GetSkillLineInfo) then return true end
	if not known then
		known = {}
		local names = {}
		for id, p in pairs(PROFESSIONS) do
			names[p.name] = id
			local info = (C_Spell and C_Spell.GetSpellInfo) and C_Spell.GetSpellInfo(p.spell)
			local localName = (type(info) == "table" and info.name) or (GetSpellInfo and GetSpellInfo(p.spell))
			if localName then names[localName] = id end
		end
		for i = 1, GetNumSkillLines() or 0 do
			local name = GetSkillLineInfo(i)
			if name and names[name] then known[names[name]] = true end
		end
	end
	return known[prof] or false
end

-- Classes with mana: the mana potions are only for them.
local MANA_CLASS = { DRUID = true, HUNTER = true, MAGE = true, PALADIN = true, PRIEST = true, SHAMAN = true, WARLOCK = true }

-- Roles of a consumable: its tags (from its stats), or for the potions,
-- from what they are for (Frenzy: physical, Spellblasting: caster,
-- Mender's: healer). "" for everyone.
function Catalog.Roles(c)
	if c.r and c.r ~= "" then return c.r end
	if c.k ~= "potion" then return "" end
	local n = c.n
	if n:find("Frenzy") or n:find("Slaying") then return "PT" end
	if n:find("Spellblasting") or n:find("Purging") then return "C" end
	if n:find("Mender") then return "H" end
	return ""
end

function Catalog.Relevant(c, roles)
	if c.custom then return true end
	if not Catalog.UsableByClass(c) then return false end
	if c.prof and not Catalog.HasProfession(c.prof) then return false end
	-- mana potions for the classes with mana
	if c.k == "potion" and (c.n:find("Mana") or Catalog.Section(c) == "Health and mana")
		and not MANA_CLASS[ns.ClassInfo() or ""] then
		return false
	end
	-- what WoWSims sets up for the class, whatever the role tags say (a
	-- spell power elixir for a holy shock retribution paladin, mana regen
	-- for a hunter, stamina for a warlock)
	if Catalog.ClassSimPick(c.id, roles) then return true end
	local tags = Catalog.Roles(c)
	if tags == "" then return true end
	for r in tags:gmatch(".") do if roles[r] then return true end end
	return false
end

-- Items of one kind for the picker, sorted by level then name: one entry
-- per consumable (not per id), the character's roles, what its level allows
-- and, unless allLevels, the best of each bucket. showAll lifts every filter.
-- Healthstones: not in presets, the Raid buffs tab expects one when a
-- warlock is in the group.
function Catalog.IsHealthstone(id)
	local c = byId[id]
	return c ~= nil and c.k == "conjured" and type(c.n) == "string" and c.n:find("Healthstone") ~= nil
end

function Catalog.List(kind, showAll, allLevels)
	local roles = Catalog.ActiveRoles()
	local out = {}
	for _, c in pairs(byId) do
		if c.k == kind and (showAll or Catalog.Relevant(c, roles)) and Catalog.Equivalents(c.id)[1] == c.id
			and not Catalog.IsHealthstone(c.id) then
			out[#out + 1] = c
		end
	end
	if not showAll then
		if allLevels then
			-- every rank, but none the character cannot use yet
			local level = UnitLevel and tonumber(UnitLevel("player")) or 60
			local usable = {}
			for _, c in ipairs(out) do if (c.lvl or 0) <= level then usable[#usable + 1] = c end end
			out = usable
		else
			out = Catalog.BestOnly(out, roles)
		end
	end
	table.sort(out, function(a, b)
		if ItemRank(a) ~= ItemRank(b) then return ItemRank(a) > ItemRank(b) end
		return a.n < b.n
	end)
	return out
end

-- True for a consumable that stacks with the one-per-kind picks: a food
-- buff that is not Well Fed, such as Dragonbreath Chili, a rum (the rums do
-- not stack with each other: their group) or a holiday hit food. WoWSims
-- picks them as extras, and its groups of foods sit outside the food pick.
function Catalog.Stacks(id)
	if ns.WOWSIMS_STACKING and ns.WOWSIMS_STACKING[id] then return true end
	local c = byId[id]
	return c and c.k == "food" and c.g ~= nil or false
end

-- Drinks among the kind "food" (the data does not tell them apart): the teas,
-- the smoothies, Blessed Sunfruit Juice. Used when the game does not say it
-- (Tracker.IsDrink).
Catalog.DRINKS = { [13813] = true }
for id = 249865, 249876 do Catalog.DRINKS[id] = true end

-- The Jujus: used only with the Cache of Mau'ari (a quest item) in the bags.
Catalog.JUJUS = { [12450] = true, [12451] = true, [12455] = true, [12457] = true, [12458] = true,
	[12459] = true, [12460] = true }
Catalog.MAUARI_CACHE = 12384

-- Ids that are the same consumable as id (same kind and name), id included.
function Catalog.Equivalents(id)
	local c = byId[id]
	return c and byName[c.k .. ":" .. c.n] or { id }
end

-- Where a consumable comes from when it is not bought or crafted:
-- "warlock" for healthstones (traded in the raid, they cannot be banked).
-- Whether an item can change hands (mail, auction house, trade): false and
-- why ("bop": binds when picked up, "quest", "conjured"), true, or nil
-- while the game has not loaded it. Kept once known.
local tradable, tradableWhy = {}, {}
function Catalog.Tradable(id)
	if tradable[id] ~= nil then return tradable[id], tradableWhy[id] end
	local info = C_Item and C_Item.GetItemInfo or GetItemInfo
	if not info then return nil end
	local name, _, _, _, _, _, _, _, _, _, _, _, _, bindType = info(id)
	if not name then
		if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
		return nil
	end
	local why
	if bindType == 1 then why = "bop" elseif bindType == 4 then why = "quest" end
	-- conjured: told by its tooltip ("Conjured Item"), when the game gives it
	if not why and ITEM_CONJURED and C_TooltipInfo and C_TooltipInfo.GetItemByID then
		local ok, data = pcall(C_TooltipInfo.GetItemByID, id)
		for _, line in ipairs(ok and data and data.lines or {}) do
			if line.leftText == ITEM_CONJURED then why = "conjured" break end
		end
	end
	tradable[id], tradableWhy[id] = why == nil, why
	return why == nil, why
end

-- How many of an item one may carry when it is unique (R.O.I.D.S.: 1):
-- a number; false when it is not unique; nil while the game has not given
-- its tooltip yet. Read from its tooltip ("Unique", "Unique (5)").
local uniqueCount = {}
function Catalog.UniqueCount(id)
	if uniqueCount[id] ~= nil then return uniqueCount[id] end
	if not (C_TooltipInfo and C_TooltipInfo.GetItemByID) then return nil end
	local ok, data = pcall(C_TooltipInfo.GetItemByID, id)
	local lines = ok and data and data.lines
	if not lines or #lines == 0 then
		if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
		return nil
	end
	local unique = ITEM_UNIQUE or "Unique"
	local multiple = (ITEM_UNIQUE_MULTIPLE or "Unique (%d)"):gsub("[%(%)]", "%%%0"):gsub("%%d", "(%%d+)")
	local n = false
	for _, line in ipairs(lines) do
		local text = line.leftText
		if text == unique then n = 1 break end
		local m = text and tonumber(text:match("^" .. multiple .. "$"))
		if m then n = m break end
	end
	uniqueCount[id] = n
	return n
end

-- The weapons a stone goes on, by item id, never by its name: the Elemental
-- Sharpening Stone goes on any melee weapon. "blade", "blunt", "any" (any
-- melee weapon), false: no restriction (the oils).
Catalog.STONES = {
	[2862] = "blade", [2863] = "blade", [2871] = "blade", [7964] = "blade", [12404] = "blade",
	[3239] = "blunt", [3240] = "blunt", [3241] = "blunt", [7965] = "blunt", [12643] = "blunt",
	[18262] = "any",
	[3824] = false, [3829] = false, [20744] = false, [20745] = false, [20746] = false, [20747] = false,
	[20748] = false, [20749] = false, [20750] = false,
}

-- The same for any item (false for what is no weapon stone). One missing from
-- the table: told by its tooltip (English or French), read once, out of
-- combat; no restriction when it says nothing known, or until it is loaded.
local stoneKind = {}
function Catalog.StoneKind(id)
	if Catalog.STONES[id] ~= nil then return Catalog.STONES[id] end
	if stoneKind[id] ~= nil then return stoneKind[id] end
	local c = byId[id]
	if not (c and c.k == "weapon") or ns.InCombat() or not (C_TooltipInfo and C_TooltipInfo.GetItemByID) then return false end
	local ok, data = pcall(C_TooltipInfo.GetItemByID, id)
	local lines = ok and data and data.lines
	if not lines or #lines == 0 then
		if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
		return false
	end
	local blade, blunt, melee
	for i = 2, #lines do -- not the name: "Sharpening" has "sharp" in it
		local text = ns.Public(lines[i].leftText)
		text = type(text) == "string" and text:lower() or ""
		if text:find("sharp") or text:find("bladed") or text:find("tranchant") then blade = true end
		if text:find("blunt") or text:find("contondant") then blunt = true end
		if text:find("melee") or text:find("mêlée") or text:find("corps à corps") then melee = true end
	end
	local kind = false
	if blade and not blunt then kind = "blade"
	elseif blunt and not blade then kind = "blunt"
	elseif blade or melee then kind = "any" end
	stoneKind[id] = kind
	return kind
end

function Catalog.Source(id)
	local c = byId[id]
	if c and c.k == "conjured" and c.n:find("Healthstone") then
		return ns.ClassInfo() == "WARLOCK" and "self" or "warlock"
	end
end

-------------------------------------------------------------------------------
-- Picker sections and the "best of each" filter
-------------------------------------------------------------------------------
-- Stat labels of a consumable, from its stats text ("Agility +25, Crit +2%").
function Catalog.StatLabels(c)
	local out = {}
	for part in (c.s or ""):gmatch("[^,]+") do
		local label = part:match("^%s*(.-)%s+[%+%-]%d")
		if label then out[#out + 1] = label end
	end
	return out
end

-- Tier words of a series (Minor, Lesser... Rough, Coarse...) and roman
-- numerals: what is left names the family (Healing Potion, Weightstone).
local TIERS = { Minor = true, Lesser = true, Greater = true, Superior = true, Major = true, Mighty = true, Great = true,
	Rough = true, Coarse = true, Heavy = true, Solid = true, Dense = true }
function Catalog.Family(c)
	local words = {}
	for word in c.n:gmatch("%S+") do
		if not TIERS[word] and not word:match("^[IVX]+$") then words[#words + 1] = word end
	end
	return table.concat(words, " ")
end

-- Consumables of one bucket replace each other: the same exclusive group,
-- else the same stats, else the same family.
function Catalog.Bucket(c)
	if c.g then return "g:" .. c.g end
	-- one Well Fed at a time: foods compete by the stat they buff; the
	-- foods that stack beside them (chili, rums) only with their own family
	if c.k == "food" and not Catalog.Stacks(c.id) then return "food:" .. (Catalog.StatLabels(c)[1] or ""):lower() end
	local labels = Catalog.StatLabels(c)
	if #labels > 0 then return "s:" .. table.concat(labels, ",") end
	return "f:" .. Catalog.Family(c)
end

-- Submenu of a consumable inside its kind: the stat it buffs for elixirs,
-- scrolls and food, nil for the kinds listed flat.
-- Potions by what they are for, from their names and stats.
local function PotionSection(c)
	local n, s = c.n, c.s or ""
	if n:find("Rejuvenation") or n == "Lily Root" or n == "Wildvine Potion" or n == "Tessa's Tonic" then
		return "Health and mana"
	end
	if n:find("Healing") then return "Healing" end
	if n:find("Mana") then return "Mana" end
	if n:find("Protection") or n:find("Stoneshield") or n:find("Resistance") then return "Protection" end
	if n:find("Rage") or n:find("Frenzy") or n:find("Spellblasting") or n:find("Mender") or n:find("Slaying")
		or n:find("Purging") or s:find("power") then
		return "Combat"
	end
	if n:find("Dragonfire") or n:find("Smog") then return "Damage" end
	return "Other"
end

-- Blasted Lands' quest buffs (parts of the zone's beasts, handed in), unique:
-- one of each on you.
local BLASTED_LANDS = { [8410] = true, [8411] = true, [8412] = true, [8423] = true, [8424] = true }
Catalog.BLASTED_LANDS = BLASTED_LANDS

-- Long and costly (a flask lasts a whole raid, the Blasted Lands' buffs go
-- on once): added to a preset as Manual, for the player to use.
function Catalog.ManualByDefault(id)
	local c = Catalog.Get(id)
	return BLASTED_LANDS[id] == true or (c ~= nil and c.k == "flask")
end

local SECTIONED = { elixir = true, scroll = true, food = true, potion = true, other = true }
function Catalog.Section(c)
	if not SECTIONED[c.k] then return nil end
	if c.k == "potion" then return PotionSection(c) end
	if c.k == "other" then return BLASTED_LANDS[c.id] and "Blasted Lands buffs (one of each)" or "Other" end
	-- the rums, Dragonbreath Chili... apart from the Well Fed foods
	if c.k == "food" and Catalog.Stacks(c.id) then return "Stacks with Well Fed" end
	if c.gn then return c.gn end
	return Catalog.StatLabels(c)[1] or "Other"
end

-- The main stats, in the picker's order: their sections come first.
Catalog.MAIN_STATS = { "Strength", "Agility", "Stamina", "Intellect", "Spirit" }
local MAIN_STAT = {}
for i, s in ipairs(Catalog.MAIN_STATS) do MAIN_STAT[s:lower()] = i end
function Catalog.MainStatOrder(label) return label and MAIN_STAT[label:lower()] end

-- Every section a consumable shows in: its own (Section), then each main
-- stat it also gives (Elixir of the Mongoose: Critical Strike, and
-- Agility). Nil for the kinds listed flat.
function Catalog.Sections(c)
	local first = Catalog.Section(c)
	if not first then return nil end
	-- by use, not by stat; the foods beside Well Fed in their section only
	if c.k == "potion" or c.k == "other" or (c.k == "food" and Catalog.Stacks(c.id)) then return { first } end
	local out, seen = { first }, { [first:lower()] = true }
	for _, label in ipairs(Catalog.StatLabels(c)) do
		if MAIN_STAT[label:lower()] and not seen[label:lower()] then
			seen[label:lower()] = true
			out[#out + 1] = label
		end
	end
	return out
end

-- Consumables WoWSims picks for some spec: worth offering whatever their level.
local simPicks
local function SimPick(id)
	if not simPicks then
		simPicks = {}
		for _, sim in ipairs(ns.WOWSIMS_PRESETS or {}) do
			for _, pick in ipairs(sim.items) do simPicks[pick[1]] = true end
		end
		for id2 in pairs(ns.WOWSIMS_STACKING or {}) do simPicks[id2] = true end
	end
	return simPicks[id]
end

-- Roles of WoWSims' specs (its names), as the talent trees give them.
local SIM_SPEC_ROLES = {
	Balance = "C", ["Feral bear"] = "PT", ["Feral cat"] = "PT", Restoration = "H", Holy = "H",
	Retribution = "P", Elemental = "C", Enhancement = "P", Healer = "H",
	-- per class where the name is shared
	PALADIN_Protection = "TP", WARRIOR_Protection = "TP",
	WARRIOR_DPS = "P", HUNTER_DPS = "P", ROGUE_DPS = "P", MAGE_DPS = "C", WARLOCK_DPS = "C", PRIEST_DPS = "C",
}

-- Consumables WoWSims picks for a spec of the character's class whose
-- roles meet the given ones (every spec of the class without roles).
local pickSets = {} -- "CLASS:roles" -> { [itemID] = true }
function Catalog.ClassSimPick(id, roles)
	local class, classID = ns.ClassInfo()
	local keys = {}
	for r in pairs(roles or {}) do keys[#keys + 1] = r end
	table.sort(keys)
	local key = tostring(class) .. ":" .. (roles and table.concat(keys) or "*")
	local set = pickSets[key]
	if not set then
		set = {}
		for _, sim in ipairs(ns.WOWSIMS_PRESETS or {}) do
			if sim.cls == classID then
				local specRoles = SIM_SPEC_ROLES[(class or "") .. "_" .. sim.spec] or SIM_SPEC_ROLES[sim.spec]
				local meets = not roles or not specRoles
				if not meets then
					for r in specRoles:gmatch(".") do if roles[r] then meets = true break end end
				end
				if meets then for _, pick in ipairs(sim.items) do set[pick[1]] = true end end
			end
		end
		pickSets[key] = set
	end
	return set[id] or false
end

-- Keeps, in each bucket, the consumables of its two highest levels, drops
-- what the character cannot use yet and what is far below its level (unless
-- WoWSims uses it, like Thistle Tea or the rums).
local LEVEL_GAP = 25
function Catalog.BestOnly(list, roles)
	local level = UnitLevel and tonumber(UnitLevel("player")) or 60
	local levels = {}
	for _, c in ipairs(list) do
		local b = Catalog.Bucket(c)
		levels[b] = levels[b] or {}
		levels[b][ItemRank(c)] = true
	end
	local threshold = {}
	for b, set in pairs(levels) do
		local sorted = {}
		for l in pairs(set) do if l <= level then sorted[#sorted + 1] = l end end
		table.sort(sorted, function(x, y) return x > y end)
		threshold[b] = sorted[2] or sorted[1] or 0
	end
	-- far below the character's level, a WoWSims pick keeps its rank just
	-- under it (Rumsey Rum Dark under Black Label: the same level, less
	-- stamina), as the other consumables show their two best ranks
	local function Strength(c)
		local m = 0
		for _, v in pairs(c.st or {}) do if v > m then m = v end end
		return m
	end
	local pickStrength, below = {}, {}
	for _, c in ipairs(list) do
		if SimPick(c.id) and (c.lvl or 0) <= level then
			local b = Catalog.Bucket(c)
			pickStrength[b] = math.max(pickStrength[b] or 0, Strength(c))
		end
	end
	for _, c in ipairs(list) do
		local b, st = Catalog.Bucket(c), Strength(c)
		if pickStrength[b] and (c.lvl or 0) <= level and st < pickStrength[b] and st > (below[b] or 0) then below[b] = st end
	end
	local out = {}
	for _, c in ipairs(list) do
		local l = ItemRank(c)
		-- a pick of WoWSims for the class stays whatever its rank
		local classPick = Catalog.ClassSimPick(c.id, roles)
		local b = Catalog.Bucket(c)
		local underPick = below[b] ~= nil and Strength(c) == below[b]
		-- the utility potions (Free Action...): useful at any level past theirs
		if (c.lvl or 0) <= level and (c.extra or ((l >= threshold[b] or classPick) and (l >= level - LEVEL_GAP or SimPick(c.id) or underPick))) then
			out[#out + 1] = c
		end
	end
	return out
end

-- Alternatives to a consumable, for the "Replace with" menu: per section it
-- shows in (two at most: its own, then a main stat it also gives), up to
-- `per` consumables of the same kind: first its other ranks (closest level
-- first, lower ones included: cheaper), then the others of the section,
-- highest level first. Only what the character can use at its level and
-- what suits its roles ("Show all": any role); `exclude` (a set of ids,
-- the preset's) left out. { { label, items = { c, ... } }, ... }
local ALSO_KIND = { scroll = "elixir" }
function Catalog.Alternatives(id, exclude, per, showAll)
	local c = byId[id]
	if not c then return {} end
	per = per or 3
	local level = UnitLevel and tonumber(UnitLevel("player")) or 60
	local roles = Catalog.ActiveRoles()
	local sections = Catalog.Sections(c) or { Catalog.KIND_LABEL[c.k] or c.k }
	local bucket, family = Catalog.Bucket(c), Catalog.Family(c)
	-- far below the character's level: left out, but for the rank just
	-- under this one (a cheaper Fire Protection Potion)
	local floor = level - LEVEL_GAP
	local lowerRank
	for _, o in pairs(byId) do
		if o.k == c.k and Catalog.Family(o) == family and ItemRank(o) < ItemRank(c)
			and (not lowerRank or ItemRank(o) > ItemRank(lowerRank)) then
			lowerRank = o
		end
	end
	-- a food that stacks with Well Fed (a rum...) is replaced by another
	-- one, a Well Fed food by another Well Fed food
	local stacks = Catalog.Stacks(c.id)
	local out, shown = {}, {}
	for i = 1, math.min(2, #sections) do
		local label = sections[i]
		local pool = {}
		for _, o in pairs(byId) do
			if o.k == c.k and o.id ~= c.id and Catalog.Equivalents(o.id)[1] == o.id and not (exclude and exclude[o.id])
				and not shown[o.id] and (o.lvl or 0) <= level and (ItemRank(o) >= floor or o == lowerRank
					or ((Catalog.Family(o) == family or Catalog.Bucket(o) == bucket) and ItemRank(o) >= ItemRank(c)))
				and (showAll or Catalog.Relevant(o, roles)) and (c.k ~= "food" or Catalog.Stacks(o.id) == stacks) then
				local inSection = true
				if Catalog.Sections(c) then
					inSection = false
					-- by name, whatever the case: WoWSims' group "Attack Power" (Winterfall
					-- Firewater) and the stat "Attack power" (Juju Might) are one section,
					-- as in the picker
					for _, l in ipairs(Catalog.Sections(o) or {}) do
						if l:lower() == label:lower() then inSection = true break end
					end
				end
				if inSection then pool[#pool + 1] = o end
			end
		end
		-- its other ranks first (same family), then what replaces it (same
		-- bucket), then the rest of the section; ranks by closest level
		local function Rank(o)
			if Catalog.Family(o) == family then return 0 end
			return Catalog.Bucket(o) == bucket and 1 or 2
		end
		table.sort(pool, function(a, b)
			local ra, rb = Rank(a), Rank(b)
			if ra ~= rb then return ra < rb end
			if ra < 2 then
				local da, db = math.abs(ItemRank(a) - ItemRank(c)), math.abs(ItemRank(b) - ItemRank(c))
				if da ~= db then return da < db end
			end
			if ItemRank(a) ~= ItemRank(b) then return ItemRank(a) > ItemRank(b) end
			return a.n < b.n
		end)
		local items = {}
		for j = 1, math.min(per, #pool) do items[j] = pool[j]; shown[pool[j].id] = true end
		if #items > 0 then out[#out + 1] = { label = label, items = items } end
	end
	-- a scroll of Strength or Agility: the elixirs and Jujus of its stat
	-- too, in a section of their own (highest level first)
	local also = ALSO_KIND[c.k]
	if also and sections[1] then
		local stat = sections[1]:lower()
		local pool = {}
		for _, o in pairs(byId) do
			if o.k == also and Catalog.Equivalents(o.id)[1] == o.id and not (exclude and exclude[o.id]) and not shown[o.id]
				and (o.lvl or 0) <= level and ItemRank(o) >= floor and (showAll or Catalog.Relevant(o, roles)) then
				for _, l in ipairs(Catalog.Sections(o) or {}) do
					if l:lower() == stat then pool[#pool + 1] = o break end
				end
			end
		end
		table.sort(pool, function(a, b)
			if ItemRank(a) ~= ItemRank(b) then return ItemRank(a) > ItemRank(b) end
			return a.n < b.n
		end)
		local items = {}
		for j = 1, math.min(per, #pool) do items[j] = pool[j] end
		if #items > 0 then out[#out + 1] = { label = Catalog.KIND_LABEL[also] or also, items = items } end
	end
	return out
end

-- Two consumables of one exclusive group: the data's group, or two flasks.
function Catalog.SameGroup(a, b)
	return (a.g ~= nil and a.g == b.g) or (a.k == "flask" and b.k == "flask")
end

-- Every consumable of the same exclusive group (they do not stack). Asked for
-- each line at each redraw: one pass over the catalog for each group, kept.
-- The list is shared: read only.
local NONE = {}
function Catalog.GroupMembers(c)
	if not c or not (c.g or c.k == "flask") then return NONE end
	local lists, key = c.k == "flask" and flaskGroups or groups, c.g or false
	local out = lists[key]
	if not out then
		out = {}
		for _, o in pairs(byId) do
			if Catalog.SameGroup(o, c) then out[#out + 1] = o end
		end
		lists[key] = out
	end
	return out
end

-- The consumables of other groups that cover c when their buff is on: both
-- count with the elixirs (Stacking rule 2: one stat counts only the
-- strongest amount) and the other gives at least as much of each stat of c
-- (Elixir of the Phalanx for Elixir of Greater Defense). Worked out once for
-- each consumable, kept until the catalog is built again. Shared: read only.
function Catalog.Rivals(c)
	if not c then return NONE end
	local out = rivals[c.id]
	if out then return out end
	out = {}
	local S = ns.Stacking
	if c.st and S.CountsWithElixirs(c) then
		for _, o in pairs(byId) do
			if o ~= c and o.b and not Catalog.SameGroup(o, c) and S.CountsWithElixirs(o) and S.AtLeastAsStrong(o, c) then
				out[#out + 1] = o
			end
		end
		table.sort(out, function(a, b) return a.id < b.id end)
	end
	rivals[c.id] = out
	return out
end

function Catalog.AddCustom(id)
	id = tonumber(id)
	if not id or id <= 0 then return false end
	if byId[id] and not byId[id].custom then return true end
	ns.db.custom[id] = true
	Catalog.Build()
	return true
end

function Catalog.OnLogin()
	Catalog.Build()
	-- a profession learned or dropped: read again when needed
	ns.On("SKILL_LINES_CHANGED", Catalog.ResetProfessions)
end
ns.RegisterModule(Catalog)
