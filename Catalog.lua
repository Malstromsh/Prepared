-- ShConsums - Catalog
-- The consumables the item picker offers: the generated data (Data.lua) plus
-- the items added by hand, filtered by the character's class and roles.
local _, ns = ...

local Catalog = { name = "Catalog" }
ns.Catalog = Catalog

-- Picker order and labels of the kinds.
Catalog.KINDS = {
	{ key = "flask", label = "Flasks" },
	{ key = "elixir", label = "Elixirs" },
	{ key = "food", label = "Food" },
	{ key = "weapon", label = "Weapon stones & oils" },
	{ key = "imbue", label = "Poisons & weapon imbues" },
	{ key = "scroll", label = "Scrolls" },
	{ key = "potion", label = "Potions" },
	{ key = "conjured", label = "Healthstones & conjured" },
	{ key = "explosive", label = "Explosives" },
	{ key = "other", label = "Other" },
	{ key = "device", label = "Devices" },
	{ key = "herb", label = "Herbs" },
	{ key = "bandage", label = "Bandages" },
}
Catalog.KIND_LABEL = {}
for _, k in ipairs(Catalog.KINDS) do Catalog.KIND_LABEL[k.key] = k.label end

-- Kinds that enchant a weapon (tracked on the weapon, not as an aura).
Catalog.WEAPON_KINDS = { weapon = true, imbue = true }

Catalog.ROLES = {
	{ key = "P", label = "Physical damage" },
	{ key = "T", label = "Tank" },
	{ key = "C", label = "Caster damage" },
	{ key = "H", label = "Healer" },
}

-- Roles of each talent tree, in tree order.
local TREE_ROLES = {
	DRUID = { "C", "PT", "H" }, WARRIOR = { "P", "P", "TP" }, PALADIN = { "H", "TP", "P" },
	PRIEST = { "H", "H", "C" }, SHAMAN = { "C", "P", "H" }, MAGE = { "C", "C", "C" },
	WARLOCK = { "C", "C", "C" }, ROGUE = { "P", "P", "P" }, HUNTER = { "P", "P", "P" },
}

local byId = {}
Catalog.byId = byId

function Catalog.Build()
	wipe(byId)
	for _, c in ipairs(ns.CONSUMABLES or {}) do byId[c.id] = c end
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

-------------------------------------------------------------------------------
-- Item names and icons (client cache; the English name until it is loaded)
-------------------------------------------------------------------------------
function Catalog.Name(id)
	local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)
	if not name and GetItemInfo then name = GetItemInfo(id) end
	if name then return name end
	if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
	local c = byId[id]
	return c and c.n or ("item:" .. id)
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
-- class when talents cannot be read.
function Catalog.SpecRoles()
	local class = ns.ClassInfo()
	local trees = TREE_ROLES[class]
	local roles = {}
	if not trees then
		for _, r in ipairs(Catalog.ROLES) do roles[r.key] = true end
		return roles
	end
	local best, bestPoints = nil, 0
	if GetNumTalentTabs and GetTalentTabInfo then
		for i = 1, GetNumTalentTabs() do
			local ok, a, _, c, _, e = pcall(GetTalentTabInfo, i)
			-- classic era: name, icon, points; later clients: id, name, desc, icon, points
			local points = ok and ((type(a) == "number" and e) or c) or nil
			points = ns.Public(points)
			if type(points) == "number" and points > bestPoints then best, bestPoints = i, points end
		end
	end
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

function Catalog.UsableByClass(c)
	if not c.cls then return true end
	local _, classID = ns.ClassInfo()
	for _, id in ipairs(c.cls) do if id == classID then return true end end
	return false
end

function Catalog.Relevant(c, roles)
	if c.custom then return true end
	if not Catalog.UsableByClass(c) then return false end
	if not c.r or c.r == "" then return true end
	for r in c.r:gmatch(".") do if roles[r] then return true end end
	return false
end

-- Items of one kind for the picker, sorted by level then name.
function Catalog.List(kind, showAll)
	local roles = Catalog.ActiveRoles()
	local out = {}
	for _, c in pairs(byId) do
		if c.k == kind and (showAll or Catalog.Relevant(c, roles)) then out[#out + 1] = c end
	end
	table.sort(out, function(a, b)
		if (a.lvl or 0) ~= (b.lvl or 0) then return (a.lvl or 0) > (b.lvl or 0) end
		return a.n < b.n
	end)
	return out
end

-- True for a consumable that stacks with the one-per-kind picks (a food
-- buff that is not Well Fed, such as Dragonbreath Chili or a rum).
function Catalog.Stacks(id)
	return ns.WOWSIMS_STACKING and ns.WOWSIMS_STACKING[id] or false
end

-- Every consumable of the same exclusive group (they do not stack).
function Catalog.GroupMembers(c)
	local out = {}
	if not c or not c.g then return out end
	for _, o in pairs(byId) do
		if o.g == c.g then out[#out + 1] = o end
	end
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
end
ns.RegisterModule(Catalog)
