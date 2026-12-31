-- ShConsums - ConfigUI
-- Preset editor. Header: the selected preset (its title opens the menu of
-- the class's presets, in priority order), its state, auto and force.
-- Body: the consumables to keep up with the count to keep in the bags.
-- Footer: shopping. Second tab: raid buffs (RaidUI.lua). Third: settings.
local _, ns = ...
local L = ns.L -- the client's language (Locales.lua)
local W = ns.Widgets

local ConfigUI = { name = "ConfigUI", itemRows = {} }
ns.ConfigUI = ConfigUI

local WIDTH, HEIGHT = 520, 540
local DRAWER_W = 240 -- the previews, beside the window on the Settings tab
local DRAWER_MAX = 400 -- wider for a tracker scaled above 100%, up to this
ConfigUI.DRAWER_W, ConfigUI.WIDTH = DRAWER_W, WIDTH
local HEADER_H, FOOTER_H = 58, 34 -- header band under the title bar, footer band
local PAGE_RAID, PAGE_SETTINGS = 2, 3 -- the tabs: Presets, Raid buffs, Settings
ConfigUI.PAGE_RAID, ConfigUI.PAGE_SETTINGS = PAGE_RAID, PAGE_SETTINGS
local ITEM_ROW_H = 30
-- the Presets tab footer (costs, bag room): between the small and the normal font
local FOOTER_SIZE, FOOTER_ICON = 11, 14
local function FooterFont(fs, size)
	if fs.GetFont and fs.SetFont then
		local font, _, flags = fs:GetFont()
		if font then fs:SetFont(font, size or FOOTER_SIZE, flags) end
	end
	return fs
end
local GOLD, GREY, ORANGE, RED, GREEN = "ffd100", "999999", "ff9933", "ff4040", "66dd66"

local function Selected()
	return ConfigUI.selected and ns.Presets.Get(ConfigUI.selected)
end

local function Select(id)
	ConfigUI.selected = id
	ConfigUI.Refresh()
end

-------------------------------------------------------------------------------
-- Menus
-------------------------------------------------------------------------------
-- A preset made in the editor: Off until told where it activates (unset:
-- the editor asks; the first condition chosen turns it to Auto).
function ConfigUI.NewPreset(name)
	local p = ns.Presets.New(name)
	p.auto, p.unset = false, true
	ns.Presets.Changed()
	return p
end

-- A condition chosen: a new preset (Off until told where) activates by
-- itself from then on.
local function CondChosen(p)
	if p.unset then p.unset, p.auto = nil, true end
	ns.Presets.Changed()
end

local function CondMenu(field, entries, title)
	return function(_, root)
		local p = Selected()
		if not p then return end
		root:CreateTitle(title)
		local here = ns.Context.Get()[field]
		for _, e in ipairs(entries) do
			root:CreateCheckbox(e.label .. (e.key == here and W.Color(GREY, L["  (here)"]) or ""),
				function() return p.cond[field] and p.cond[field][e.key] or false end,
				function() W.ToggleSet(p.cond, field, e.key); CondChosen(p) end)
		end
		root:CreateDivider()
		root:CreateButton(L["Any (clear)"], function() p.cond[field] = nil; CondChosen(p) end)
	end
end

local function SizeEntries()
	local out = {}
	for _, n in ipairs(ns.Context.SIZES) do out[#out + 1] = { key = n, label = L["%d players"]:format(n) } end
	return out
end

local PLACE_KINDS = { { "dungeon", L["Dungeons"] }, { "raid", L["Raids"] }, { "pvp", L["Battlegrounds"] }, { "zone", L["Zones"] } }

local function PlacesMenu(_, root)
	local p = Selected()
	if not p then return end
	local function toggle(key) return function() W.ToggleSet(p.cond, "places", key); CondChosen(p) end end
	local function isSet(key) return function() return p.cond.places and p.cond.places[key] or false end end
	root:CreateTitle(L["Active in any of these places"])
	local here = ns.Context.primary
	if here then root:CreateCheckbox(L["Here: %s"]:format(ns.Context.PlaceName(here)), isSet(here), toggle(here)) end
	for key in pairs(p.cond.places or {}) do
		if key ~= here then root:CreateCheckbox(ns.Context.PlaceName(key), isSet(key), toggle(key)) end
	end
	root:CreateDivider()
	local known = ns.Context.KnownPlaces()
	for _, kind in ipairs(PLACE_KINDS) do
		local sub
		for _, place in ipairs(known) do
			if place.kind == kind[1] then
				sub = sub or root:CreateButton(kind[2])
				sub:CreateCheckbox(place.name, isSet(place.key), toggle(place.key))
			end
		end
	end
	root:CreateDivider()
	root:CreateButton(L["Anywhere (clear)"], function() p.cond.places = nil; CondChosen(p) end)
end

-- A preset set to a talent spec on a character without dual spec (shared, or
-- not bought yet): the condition counts as Both, said in grey. Else nil.
local function NoDualSpec(p)
	local spec = ns.Context.CondSpec(p.cond)
	if not spec or ns.Context.dualSpec then return nil end
	return W.Color(GREY, ns.Context.SPECS[spec].label .. " · " .. L["no dual spec on this character"])
end

-- Dual spec: one choice of three (both: no condition).
local function SpecMenu(_, root)
	local p = Selected()
	if not p then return end
	local function radio(label, spec)
		root:CreateRadio(label, function()
			local set = p.cond.spec
			if not spec then return set == nil or next(set) == nil end
			return set ~= nil and set[spec] == true
		end, function() p.cond.spec = spec and { [spec] = true } or nil; CondChosen(p) end)
	end
	root:CreateTitle(L["Talent spec"])
	radio(L["Both"])
	for _, e in ipairs(ns.Context.SPECS) do
		radio(ConfigUI.SpecIcon(e.key) .. ns.Context.SpecLabel(e.key) .. (e.key == ns.Context.spec and W.Color(GREY, L["  (active)"]) or ""), e.key)
	end
end

-- Every activation setting in one menu: automatic, then one submenu per
-- condition.
local function ActivationMenu(owner, root)
	local p = Selected()
	if not p then return end
	if not ns.InCombat() then ns.Context.Update() end -- dual spec just bought
	-- where the character is, and whether this preset matches it
	root:CreateTitle(L["Here: %s"]:format(ns.Context.DescribeHere()))
	local matches = ns.Context.Matches(p.cond)
	root:CreateTitle(matches and W.Color("66dd66", L["This preset's conditions match here"])
		or W.Color(GREY, L["This preset's conditions do not match here"]))
	root:CreateDivider()
	root:CreateCheckbox(L["Activate automatically"], function() return p.auto end,
		function() p.auto = not p.auto; p.unset = nil; ns.Presets.Changed() end)
	root:CreateDivider()
	root:CreateTitle(L["Where (every condition must match)"])
	local group = root:CreateButton(L["Group"])
	CondMenu("group", ns.Context.GROUPS, L["Group"])(owner, group)
	local instance = root:CreateButton(L["Instance type"])
	CondMenu("instance", ns.Context.INSTANCE_KINDS, L["Instance type"])(owner, instance)
	local size = root:CreateButton(L["Raid size"])
	CondMenu("size", SizeEntries(), L["Raid size"])(owner, size)
	local places = root:CreateButton(L["Places"])
	PlacesMenu(owner, places)
	if ns.Context.dualSpec then SpecMenu(owner, root:CreateButton(L["Talent spec"])) end
	local noDual = NoDualSpec(p)
	if noDual then root:CreateTitle(noDual) end
	root:CreateDivider()
	root:CreateButton(L["Anywhere (clear every condition)"], function() p.cond = {}; CondChosen(p) end)
end

local function RolesText()
	local roles, names = ns.Catalog.ActiveRoles(), {}
	for _, r in ipairs(ns.Catalog.ROLES) do if roles[r.key] then names[#names + 1] = r.label end end
	return #names > 0 and table.concat(names, ", ") or "none"
end

local function InPreset(p, id)
	for i, e in ipairs(p.items) do if e.id == id then return i end end
end

local ICON_CROP = ":16:16:0:0:64:64:5:59:5:59|t "

-- What a consumable would add to a set of consumables, for the menus:
-- "Strength +18" (in a light grey), "Intellect +25, Agility covered"
-- with what is covered, "adds nothing (Juju Power)". Stats as such for the
-- consumables outside the elixirs' count (flasks, food...).
local function Short(text) return #text > 44 and (text:sub(1, 42) .. "...") or text end
function ConfigUI.GainText(ids, id, raid)
	local c = ns.Catalog.Get(id)
	if not c then return "" end
	if not ns.Stacking.CountsWithElixirs(c) then
		-- one of a group at a time: the one first in the list applies
		local with = { unpack(ids) }
		with[#with + 1] = id
		local r = ns.Stacking.Evaluate(with, raid)[id]
		if r and r.blockedBy and r.blockedBy ~= id then
			return W.Color("e08040", L["not applied: %s first"]:format(ns.Stacking.ShortName(r.blockedBy)))
		end
		return c.s and W.Color(GREY, Short(ns.StatText(c.s))) or ""
	end
	local gain, cover = ns.Stacking.Gain(ids, id, raid)
	if #gain == 0 then
		return W.Color("e08040", L["adds nothing"] .. (cover and (" (" .. ns.Stacking.ShortName(cover) .. ")") or ""))
	end
	local got, texts, covered = {}, {}, {}
	for _, g in ipairs(gain) do got[g.label] = true; texts[#texts + 1] = ns.Stacking.PartText(g) end
	for _, part in ipairs(ns.Stacking.Parts(c)) do
		if not got[part.label] then covered[#covered + 1] = L[part.label] end
	end
	local text = W.Color("a8d8a8", Short(table.concat(texts, ", ")))
	if #covered > 0 then text = text .. W.Color("e08040", ", " .. L["%s covered"]:format(table.concat(covered, ", "))) end
	return text
end

-- What replacing the item at index with newId changes, for "Replace with":
-- the net stats, gains in green and losses in red ("Strength -5, Agility
-- -25"), and why when a group decides it ("Mongoose first", "Mongoose
-- left out"). Stats as such for a disabled line.
function ConfigUI.ReplaceText(p, index, newId, raid)
	local e, c = p.items[index], ns.Catalog.Get(newId)
	if not (e and c) then return "" end
	if e.off then return c.s and W.Color(GREY, Short(ns.StatText(c.s))) or "" end
	local before = ns.Stacking.PresetIds(p)
	local delta, res = ns.Stacking.Delta(before, ns.Stacking.SwapIds(p, index, newId), raid, newId)
	local texts = {}
	for _, d in ipairs(delta) do
		texts[#texts + 1] = W.Color(d.amount > 0 and "a8d8a8" or "e06060", ns.Stacking.PartText(d))
	end
	local text = #texts > 0 and table.concat(texts, W.Color("a8d8a8", ", ")) or W.Color(GREY, L["no change"])
	local r = res[newId]
	local why
	if r and r.blockedBy then
		why = L["%s first"]:format(ns.Stacking.ShortName(r.blockedBy))
	elseif c.g then
		for _, id in ipairs(before) do
			local o = ns.Catalog.Get(id)
			if id ~= e.id and o and o.g == c.g then why = L["%s left out"]:format(ns.Stacking.ShortName(id)); break end
		end
	end
	if why then text = text .. W.Color("e08040", " (" .. why .. ")") end
	-- what it would bring that another one already gives: why "no change"
	-- (Grizzly's Strength under Juju Power)
	if r and not r.blockedBy then
		for _, part in ipairs(r.parts or {}) do
			if part.by then
				text = text .. W.Color("e08040", ", " .. L["%s already given (%s)"]:format(ns.Stacking.PartText(part), ns.Stacking.ShortName(part.by)))
			end
		end
	end
	return text
end

local function PickerEntry(menu, p, c, raid)
	local text = "|T" .. ns.Catalog.Icon(c.id) .. ICON_CROP .. ns.Catalog.Name(c.id)
	-- not in the preset yet: what it would add
	if not InPreset(p, c.id) then
		local gain = ConfigUI.GainText(ns.Stacking.PresetIds(p), c.id, raid)
		if gain ~= "" then text = text .. "  " .. gain end
	end
	local cb = menu:CreateCheckbox(text, function() return InPreset(p, c.id) ~= nil end, function()
		local index = InPreset(p, c.id)
		if index then ns.Presets.RemoveItem(p, index) else ns.Presets.AddItem(p, c.id) end
	end)
	if cb and cb.SetTooltip then
		cb:SetTooltip(function(tooltip)
			if tooltip.SetItemByID then tooltip:SetItemByID(c.id) end
			if c.gn then
				local what = (c.k == "scroll" and L["Does not stack with another %s scroll"])
					or (c.k == "elixir" and L["Does not stack with another %s elixir"]) or L["Does not stack with another %s consumable"]
				tooltip:AddLine(what:format(L[c.gn]), 1, 0.6, 0.2, true)
			end
			if c.k == "food" and ns.Catalog.Stacks(c.id) then
				tooltip:AddLine(L["Stacks with a Well Fed food"], 0.4, 0.87, 0.4, true)
			end
			if #ns.Catalog.Equivalents(c.id) > 1 then
				tooltip:AddLine(L["Any Improved Healthstone rank counts"], 0.6, 0.8, 1, true)
			end
		end)
	end
end

-- Items of a kind split by the stat they buff (elixirs, scrolls, food):
-- { { label, items }, ... }. The main stats first (Strength, Agility,
-- Stamina, Intellect, Spirit), then the others alphabetically, the foods
-- that stack beside Well Fed and "Other" last. An item giving a main stat
-- besides its own section shows in both (Mongoose: Agility, Critical
-- Strike).
local LAST = { other = 1, ["stacks with well fed"] = 2 }
-- potions: by use, in this order
local USES = { healing = 1, mana = 2, ["health and mana"] = 3, combat = 4, damage = 5, protection = 6 }
local function Sections(list)
	local byKey, out = {}, {}
	for _, c in ipairs(list) do
		for _, label in ipairs(ns.Catalog.Sections(c) or { "Other" }) do
			local key = label:lower()
			if not byKey[key] then
				byKey[key] = { key = key, label = label:sub(1, 1):upper() .. label:sub(2), items = {} }
				out[#out + 1] = byKey[key]
			end
			table.insert(byKey[key].items, c)
		end
	end
	local function Rank(s)
		local main = ns.Catalog.MainStatOrder(s.key)
		if main then return main end
		if USES[s.key] then return 20 + USES[s.key] end
		if LAST[s.key] then return 100 + LAST[s.key] end
		return 50
	end
	table.sort(out, function(a, b)
		local ra, rb = Rank(a), Rank(b)
		if ra ~= rb then return ra < rb end
		return a.label < b.label
	end)
	return out
end

ConfigUI.PickerSections = Sections

local PickerMenu
PickerMenu = function(owner, root)
	local p = Selected()
	if not p then return end
	local showAll, allLevels = ns.char.showAll, ns.char.allLevels
	root:CreateTitle(showAll and L["All consumables"] or L["For: %s"]:format(RolesText()))
	-- the filters change the lists: rebuild the menu
	root:CreateCheckbox(L["Show all consumables"], function() return ns.char.showAll or false end, function()
		ns.char.showAll = not ns.char.showAll or nil
		return W.ReopenMenu(owner, PickerMenu)
	end)
	local lower = root:CreateCheckbox(L["Show lower ranks"], function() return ns.char.allLevels or false end, function()
		ns.char.allLevels = not ns.char.allLevels or nil
		return W.ReopenMenu(owner, PickerMenu)
	end)
	-- "Show all" already includes the lower ranks: greyed, its own state kept
	if showAll and lower then
		if lower.SetEnabled then lower:SetEnabled(false) end
		if lower.SetTooltip then
			lower:SetTooltip(function(tooltip)
				tooltip:SetText(L["Show lower ranks"])
				tooltip:AddLine(L["Included in Show all consumables."], 1, 1, 1, true)
			end)
		end
	end
	root:CreateDivider()
	local raid = ns.Stacking.GroupRaid()
	for _, kind in ipairs(ns.Catalog.KINDS) do
		local list = ns.Catalog.List(kind.key, showAll, allLevels)
		if #list > 0 then
			local sub = root:CreateButton(string.format("%s (%d)", kind.label, #list))
			if sub.SetScrollMode then pcall(sub.SetScrollMode, sub, 560) end
			local sections = ns.Catalog.Section(list[1]) and Sections(list) or nil
			if sections and #sections > 1 then
				-- one list, a header line per stat
				for i, section in ipairs(sections) do
					if i > 1 then sub:CreateDivider() end
					sub:CreateTitle(L[section.label])
					for _, c in ipairs(section.items) do PickerEntry(sub, p, c, raid) end
				end
			else
				for _, c in ipairs(list) do PickerEntry(sub, p, c, raid) end
			end
		end
	end
	ConfigUI.WowSimsInto(root, p)
end

-- what a WoWSims setup holds, in a tooltip
function ConfigUI.SimTooltip(tooltip, sim, note)
	tooltip:SetText(ConfigUI.SimLabel(sim))
	W.TipList(tooltip, sim.items, function(pick)
		tooltip:AddLine(W.IconName(pick[1]) .. (pick[2] and (" (" .. pick[2]:upper() .. ")") or ""), 1, 1, 1)
	end)
	if sim.stones and (#sim.stones.mh > 0 or #sim.stones.oh > 0) then
		tooltip:AddLine(L["Weapon stones: chosen for the weapons in your hands."], 0.4, 0.87, 0.4, true)
	end
	if note then tooltip:AddLine(note, 0.6, 0.6, 0.6, true) end
end

-- Add consumable > From WoWSims: a setup's consumables added to this preset
function ConfigUI.WowSimsInto(root, p)
	local sims = ns.Presets.WowSimsForClass()
	if #sims == 0 then return end
	root:CreateDivider()
	local sub = root:CreateButton(L["From WoWSims"])
	sub:CreateTitle(L["Add what WoWSims sets up for"])
	for _, sim in ipairs(sims) do
		local b = sub:CreateButton(L["%s (%d items)"]:format(ConfigUI.SimLabel(sim), #sim.items), function()
			ns.Presets.ImportWowSims(p, sim)
		end)
		if b and b.SetTooltip then
			b:SetTooltip(function(tooltip) ConfigUI.SimTooltip(tooltip, sim, L["Items already in the preset are kept as they are."]) end)
		end
	end
end

-------------------------------------------------------------------------------
-- Presets of the class: a menu under the header's title (the selected
-- preset). Radio per preset with its state, then new, and the selected
-- preset's actions. Their order is the priority: the first automatic
-- preset whose conditions match wins.
-------------------------------------------------------------------------------
local function DeletePreset(p)
	local function doDelete()
		ns.Presets.Delete(p.id)
		if ConfigUI.selected == p.id then ConfigUI.selected = nil end
		ConfigUI.Refresh()
	end
	if StaticPopup_Show and StaticPopupDialogs then
		StaticPopupDialogs.SHCONSUMS_DELETE_PRESET = StaticPopupDialogs.SHCONSUMS_DELETE_PRESET or {
			text = L["Delete the preset %s?"], button1 = YES or L["Yes"], button2 = NO or L["No"],
			OnAccept = function(_, data) if data then data() end end,
			timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
		}
		-- shared: gone for the other characters too
		local name = p.name
		if p.scope == "all" then name = name .. L[" (all your characters)"]
		elseif p.scope == nil and #ns.Presets.Mine() > 0 then name = name .. L[" (all your %ss)"]:format(ns.ClassName()) end
		StaticPopup_Show("SHCONSUMS_DELETE_PRESET", name, nil, doDelete)
	else
		doDelete()
	end
end

-- the merchant bag of the gossip menus: drawn on transparency, no pointer
local PREPARE_ICON = "|TInterface\\GossipFrame\\VendorGossipIcon:14:14:0:0|t "

local function NewPreset()
	W.Prompt(L["Name of the new preset"], L["New preset"], function(name) Select(ConfigUI.NewPreset(name).id) end)
end

-- A preset as a line of text to copy, and a pasted line as a new preset
-- (Share.lua), with what it holds said first.
function ConfigUI.ExportPreset(p)
	W.CopyBox(L["Preset \"%s\" as text, to paste with Import in the presets menu:"]:format(p.name), ns.Share.Encode(p))
end

-- from: who sent it (a chat link). What it holds is shown first
-- (ImportUI.lua), Import takes it.
function ConfigUI.ImportPreset(text, from)
	local function take(value)
		local data, why = ns.Share.Decode(value)
		if not data then return ns.Print(L["cannot import this preset: %s."], why) end
		ConfigUI.ShowImport(data, from)
	end
	if text then return take(text) end
	ConfigUI.ShowPaste(take)
end

-- "Feral cat", "Beast Mastery" (the hunters' DPS builds), "Holy - Raid".
-- The talent trees' English names (translated through Locales.lua).
local TREES = {
	[1] = { "Arms", "Fury", "Protection" }, [2] = { "Holy", "Protection", "Retribution" },
	[3] = { "Beast Mastery", "Marksmanship", "Survival" }, [4] = { "Assassination", "Combat", "Subtlety" },
	[5] = { "Discipline", "Holy", "Shadow" }, [7] = { "Elemental", "Enhancement", "Restoration" },
	[8] = { "Arcane", "Fire", "Frost" }, [9] = { "Affliction", "Demonology", "Destruction" },
	[11] = { "Balance", "Feral", "Restoration" },
}



-- "Marksmanship / Survival": each build's name in the client's language.
local function BuildNames(name)
	local out = {}
	for part in (name .. " / "):gmatch("(.-) / ") do out[#out + 1] = L[part] end
	return table.concat(out, " / ")
end

-- A tree's name for a class, translated (asked of the game, Forever named
-- the hunters' Beast Mastery "Hunter").
local function TreeLabel(cls, tree)
	return TREES[cls] and TREES[cls][tree] and L[TREES[cls][tree]]
end

-- The talent trees a setup is for, by its builds' names ("Survival melee":
-- Survival), in the trees' order; the names that are no tree kept as they
-- are ("SM/Ruin").
local function SimTrees(sims)
	local trees, others, seen = {}, {}, {}
	for _, sim in ipairs(sims) do
		local parts = {}
		if sim.name == "Default" and sim.tree then parts[1] = TREES[sim.cls] and TREES[sim.cls][sim.tree]
		else for part in ((sim.name or "") .. " / "):gmatch("(.-) / ") do parts[#parts + 1] = part end end
		for _, part in ipairs(parts) do
			local tree
			for i, t in ipairs(TREES[sim.cls] or {}) do
				if part == t or part:sub(1, #t + 1) == t .. " " then tree = i end
			end
			if tree and not seen[tree] then seen[tree] = true; trees[#trees + 1] = tree
			elseif not tree and part ~= "Default" and not seen[part] then seen[part] = true; others[#others + 1] = part end
		end
	end
	table.sort(trees)
	return trees, others
end

-- The names of a shared setup, by talent tree: the tree's name ("Arms /
-- Fury"), but a build's own name ("Demonology fire", "Survival melee") when
-- another setup of the class is for the same tree too (else two setups
-- would both read "Demonology"); then the builds of no tree ("SM/Ruin").
local function SimParts(sim)
	local out = {}
	for _, m in ipairs(sim.members or { sim }) do
		if m.name == "Default" and m.tree then
			out[#out + 1] = { tree = m.tree }
		else
			for part in ((m.name or "") .. " / "):gmatch("(.-) / ") do
				local tree
				for i, t in ipairs(TREES[m.cls] or {}) do
					if part == t then tree = i
					elseif part:sub(1, #t + 1) == t .. " " then tree = i; out[#out + 1] = { tree = i, own = part } end
				end
				if tree and part == (TREES[m.cls] or {})[tree] then out[#out + 1] = { tree = tree }
				elseif not tree and part ~= "Default" then out[#out + 1] = { other = part } end
			end
		end
	end
	return out
end

function ConfigUI.SimNames(sim)
	-- the trees more than one setup of the class is for
	local count = {}
	for _, s in ipairs(ns.Presets.WowSimsForClass(sim.cls)) do
		local mine = {}
		for _, part in ipairs(SimParts(s)) do if part.tree then mine[part.tree] = true end end
		for t in pairs(mine) do count[t] = (count[t] or 0) + 1 end
	end
	local byTree, others, seen = {}, {}, {}
	for _, part in ipairs(SimParts(sim)) do
		if part.tree then
			local entry = byTree[part.tree] or {}
			byTree[part.tree] = entry
			if part.own then
				if not entry.seen then entry.seen = {} end
				if not entry.seen[part.own] then entry.seen[part.own] = true; entry[#entry + 1] = part.own end
			else entry.plain = true end
		elseif not seen[part.other] then
			seen[part.other] = true; others[#others + 1] = part.other
		end
	end
	local names = {}
	for t = 1, 3 do
		local entry = byTree[t]
		if entry then
			if (count[t] or 0) > 1 and #entry > 0 then
				for _, own in ipairs(entry) do names[#names + 1] = L[own] end
			else
				names[#names + 1] = TreeLabel(sim.cls, t)
			end
		end
	end
	for _, o in ipairs(others) do names[#names + 1] = L[o] end
	return names
end

-- The talent trees' icons, by class (the icon of each spec).
local TREE_ICONS = {
	[1] = { "Ability_Warrior_SavageBlow", "Ability_Warrior_InnerRage", "INV_Shield_06" },
	[2] = { "Spell_Holy_HolyBolt", "Spell_Holy_DevotionAura", "Spell_Holy_AuraOfLight" },
	[3] = { "Ability_Hunter_BeastTaming", "Ability_Marksmanship", "Ability_Hunter_SwiftStrike" },
	[4] = { "Ability_Rogue_Eviscerate", "Ability_BackStab", "Ability_Stealth" },
	[5] = { "Spell_Holy_WordFortitude", "Spell_Holy_HolyBolt", "Spell_Shadow_ShadowWordPain" },
	[7] = { "Spell_Nature_Lightning", "Spell_Nature_LightningShield", "Spell_Nature_MagicImmunity" },
	[8] = { "Spell_Holy_MagicalSentry", "Spell_Fire_FireBolt02", "Spell_Frost_FrostBolt02" },
	[9] = { "Spell_Shadow_DeathCoil", "Spell_Shadow_Metamorphosis", "Spell_Shadow_RainOfFire" },
	[11] = { "Spell_Nature_StarFall", "Ability_Racial_BearForm", "Spell_Nature_HealingTouch" },
}
-- the trees a class's only DPS or healer setup is for
local ROLE_TREES = {
	DPS = { [1] = { 1, 2 }, [3] = { 1, 2, 3 }, [4] = { 1, 2, 3 }, [5] = { 3 }, [8] = { 1, 2, 3 }, [9] = { 1, 2, 3 } },
	Healer = { [5] = { 1, 2 } },
}
-- a spec's own sim: its tree (the druids' cat form apart)
local SPEC_TREE = { Balance = 1, ["Feral bear"] = 2, ["Feral cat"] = 2, Holy = 1, Retribution = 3,
	Elemental = 1, Enhancement = 2, Restoration = 3 }

-- The icon of a talent set's main tree, for a menu entry; "" for an empty set.
function ConfigUI.SpecIcon(spec)
	local tree = ns.Context.TopTree(spec)
	local _, class = ns.ClassInfo()
	local icon = tree and TREE_ICONS[class] and TREE_ICONS[class][tree]
	return icon and ("|TInterface\\Icons\\" .. icon .. ICON_CROP) or ""
end

-- The icons of the specs a WoWSims setup is for: one per talent tree.
function ConfigUI.SimIcons(sim)
	local trees
	if sim.spec == "DPS" or sim.spec == "Healer" then
		if #ns.Presets.WowSimsForClass(sim.cls) == 1 then trees = ROLE_TREES[sim.spec][sim.cls]
		else trees = (SimTrees(sim.members or { sim })) end
	elseif sim.spec == "Protection" then
		trees = { sim.cls == 2 and 2 or 3 }
	else
		trees = { SPEC_TREE[sim.spec] }
	end
	local out = {}
	for _, t in ipairs(trees or {}) do
		local icon = TREE_ICONS[sim.cls] and TREE_ICONS[sim.cls][t]
		if sim.spec == "Feral cat" then icon = "Ability_Druid_CatForm" end
		if icon then out[#out + 1] = "Interface\\Icons\\" .. icon end
	end
	return out
end

-- A WoWSims setup's name: its spec, its build; the setups of a sim shared
-- by several specs (DPS, Healer) by the talent trees they are for (the
-- warriors' DPS sim: Fury / Arms; the hunters': Marksmanship / Survival);
-- a class's only one by its role (one setup for every rogue: DPS).
function ConfigUI.SimLabel(sim)
	local shared = sim.spec == "DPS" or sim.spec == "Healer"
	if shared then
		local alone = #ns.Presets.WowSimsForClass(sim.cls) == 1
		if alone then return L[sim.spec] end
		local names = ConfigUI.SimNames(sim)
		if #names > 0 then return table.concat(names, " / ") end
		return L[sim.spec]
	end
	if sim.members then
		local labels = {}
		for _, m in ipairs(sim.members) do labels[#labels + 1] = ConfigUI.SimLabel(m) end
		return table.concat(labels, " / ")
	end
	if sim.name == "Default" then return L[sim.spec] end
	return L[sim.spec] .. " - " .. BuildNames(sim.name)
end

-- A first preset from a WoWSims setup, active everywhere until told where.
function ConfigUI.StartFromWowSims(sim)
	local first = #ns.Presets.Mine() == 0
	local p = ConfigUI.NewPreset(ConfigUI.SimLabel(sim))
	ns.Presets.ImportWowSims(p, sim)
	Select(p.id)
	-- the first one: where it turns on, asked now rather than missed
	if first then ConfigUI.AskActivation(p) end
end

-- The beta note, once per account (settings.betaSeen), the first time the
-- window opens: over the welcome on a new install, over the editor for those
-- who have presets already. It covers the pages (no preset is made, and so
-- no activation asked, before it is read); the window can still be closed,
-- the note is then back at its next opening. Everything in Reset all
-- brings it back too.
local BETA_W = 360
function ConfigUI.MaybeBeta()
	local f = ConfigUI.frame
	if not f or ns.settings.betaSeen then return end
	local s = f.beta
	if not s then
		-- the shade: under the title bar, it takes the clicks and the wheel
		s = CreateFrame("Frame", nil, f)
		f.beta = s
		s:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -22)
		s:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -4, 4)
		s:EnableMouse(true)
		if s.EnableMouseWheel then s:EnableMouseWheel(true) end
		local shade = s:CreateTexture(nil, "BACKGROUND")
		shade:SetAllPoints()
		shade:SetColorTexture(0, 0, 0, 0.7)
		local b = CreateFrame("Frame", nil, s, "BackdropTemplate")
		s.box = b
		b:SetPoint("CENTER", s, "CENTER", 0, 20)
		b:SetWidth(BETA_W)
		if b.SetBackdrop then
			b:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
				edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
			b:SetBackdropColor(0.05, 0.05, 0.05, 0.97)
			b:SetBackdropBorderColor(1, 0.82, 0, 0.9)
		end
		ns.Skin.Track("frame", b)
		s.title = W.Text(b, "GameFontNormalLarge", L["%s is in beta"]:format(ns.DISPLAY_NAME))
		s.title:SetPoint("TOPLEFT", b, "TOPLEFT", 16, -16)
		s.text = W.Text(b, "GameFontHighlight",
			L["The rebuff button only uses consumables from your presets, taken from your bags."] .. "\n\n"
			.. L["If something looks off, turn that consumable off in the preset and let us know."])
		s.text:SetPoint("TOPLEFT", s.title, "BOTTOMLEFT", 0, -10)
		s.text:SetWidth(BETA_W - 32)
		s.text:SetJustifyH("LEFT")
		if s.text.SetWordWrap then s.text:SetWordWrap(true) end
		s.ok = W.Button(b, L["Got it"], 110, 22)
		s.ok:SetPoint("BOTTOM", b, "BOTTOM", 0, 14)
		s.ok:SetScript("OnClick", function()
			ns.settings.betaSeen = true
			s:Hide()
			ConfigUI.MaybeTips() -- they waited for it
			ConfigUI.MaybeManualTip()
		end)
	end
	-- above the pages, their drop zone and the activation question
	s:SetFrameLevel((tonumber(f:GetFrameLevel()) or 1) + 100)
	-- as tall as its texts, measured again once drawn
	local function Fit()
		s.box:SetHeight(16 + (tonumber(s.title:GetStringHeight()) or 16) + 10
			+ (tonumber(s.text:GetStringHeight()) or 80) + 16 + 22 + 14)
	end
	Fit()
	s:Show()
	C_Timer.After(0, Fit)
end
function ConfigUI.BetaShown()
	local f = ConfigUI.frame
	return f and f.beta and f.beta:IsShown() or false
end

-- Where a new preset turns on, asked as it is made (the first one, from the
-- welcome): a few common answers, raids ticked; Escape leaves it Off, the
-- Activation dropdown then asking (and pulsing).
local ASK_CHOICES = {
	{ L["In raids"], { instance = { raid = true } }, nil, L["The tracker shows in raids. To see it now: Prepare."] },
	{ L["In dungeons"], { instance = { dungeon = true } }, nil, L["The tracker shows in dungeons. To see it now: Prepare."] },
	{ L["In raids and dungeons"], { instance = { raid = true, dungeon = true } }, nil,
		L["The tracker shows in raids and dungeons. To see it now: Prepare."] },
	{ L["Everywhere"], {}, L["The tracker shows your missing consumables all the time, even while questing."] },
}
local ASK_DESC = 12 -- the line under Everywhere
function ConfigUI.AskActivation(p)
	local f = ConfigUI.frame
	if not (f and p) then return end
	local a = f.ask
	if not a then
		a = CreateFrame("Frame", nil, f, "BackdropTemplate")
		a:SetSize(330, 44 + #ASK_CHOICES * 24 + ASK_DESC + 44)
		a:SetPoint("CENTER", f, "CENTER", 0, 20)
		a:SetFrameLevel((f:GetFrameLevel() or 1) + 30)
		a:EnableMouse(true)
		if a.SetBackdrop then
			a:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
				edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
			a:SetBackdropColor(0.05, 0.05, 0.05, 0.97)
			a:SetBackdropBorderColor(1, 0.82, 0, 0.9)
		end
		if ns.Skin then ns.Skin.Track("frame", a) end
		a.title = W.Text(a, "GameFontNormal")
		a.title:SetPoint("TOPLEFT", 14, -14)
		a.title:SetPoint("RIGHT", a, "RIGHT", -14, 0)
		a.title:SetJustifyH("LEFT")
		a.checks = {}
		for i, c in ipairs(ASK_CHOICES) do
			local cb = W.Check(a, c[1], function()
				a.choice = i
				for k, o in ipairs(a.checks) do o:SetChecked(k == i) end
				ConfigUI.Refresh() -- the Activation dropdown shows it, still pulsing
			end)
			cb:SetPoint("TOPLEFT", a, "TOPLEFT", 12, -38 - (i - 1) * 24)
			-- Everywhere: what it means, in grey under it
			if c[3] then
				cb.desc = W.Text(a, "GameFontDisableSmall", c[3])
				cb.desc:SetPoint("TOPLEFT", cb.label, "BOTTOMLEFT", 0, -1)
				cb.desc:SetPoint("RIGHT", a, "RIGHT", -14, 0)
				cb.desc:SetJustifyH("LEFT")
			end
			a.checks[i] = cb
		end
		a.hint = W.Text(a, "GameFontDisableSmall", L["Changed any time: Activation, under its name."])
		a.hint:SetPoint("BOTTOMLEFT", a, "BOTTOMLEFT", 14, 16)
		a.ok = W.Button(a, OKAY or "OK", 80, 22)
		a.ok:SetPoint("BOTTOMRIGHT", a, "BOTTOMRIGHT", -12, 10)
		a.ok:SetScript("OnClick", function()
			local q, c = a.preset, ASK_CHOICES[a.choice or 1]
			a:Hide()
			if not q then return end
			local cond = {}
			for field, set in pairs(c[2]) do
				cond[field] = {}
				for k, v in pairs(set) do cond[field][k] = v end
			end
			q.cond, q.auto, q.unset = cond, true, nil
			-- where it shows, in the window while it does not here (ConfigUI.Refresh)
			ConfigUI.hereNote = c[4] and { id = q.id, text = c[4] } or nil
			ns.Presets.Changed()
			ConfigUI.Refresh()
			ConfigUI.FirstTips(q)
		end)
		-- Escape: asked later by the Activation dropdown
		a:SetScript("OnKeyDown", function(self, key)
			if key == "ESCAPE" then self:Hide() end
			if self.SetPropagateKeyboardInput then self:SetPropagateKeyboardInput(key ~= "ESCAPE") end
		end)
		a:EnableKeyboard(true)
		-- closed: the dropdown back to its own text
		a:SetScript("OnHide", function() ConfigUI.Refresh(); ConfigUI.ManualTipSoon() end)
		f.ask = a
		-- the line on where it shows: until the window closes
		f:HookScript("OnHide", function() ConfigUI.hereNote = nil end)
	end
	a.preset, a.choice = p, 1
	a.title:SetText(L["Where should \"%s\" turn on?"]:format(p.name))
	for k, o in ipairs(a.checks) do o:SetChecked(k == 1) end
	a:Show()
	ConfigUI.Refresh()
end

-- The line on where a new preset shows, over the list: for that preset while
-- it is not active here nor prepared (ConfigUI.hereNote, until the window closes).
local NOTE_H = 16
function ConfigUI.PlaceHereNote(p, away)
	local f = ConfigUI.frame
	local note = ConfigUI.hereNote
	local shown = away and note ~= nil and note.id == p.id or false
	if shown then f.hereNote:SetText(note.text) end
	f.hereNote:SetShown(shown)
	f.itemsPanel:SetPoint("TOPLEFT", f.itemsPanel:GetParent(), "TOPLEFT", 12, ConfigUI.BODY_TOP - 26 - (shown and NOTE_H or 0))
end

-- After the first preset's activation: two tips. Auto, Off and Always
-- (here, where it does not turn on, the tracker stays hidden: Always shows
-- it now), then Prepare (what to bring, before a raid). The rest of the
-- screen darkened; seen once closed, never in combat.
function ConfigUI.FirstTips(p)
	local f = ConfigUI.frame
	if not (f and p and ns.Tips) or ns.InCombat() then return end
	-- the beta note first: the tips (/prep tips too) once it is closed
	if ConfigUI.BetaShown() then ns.settings.tipsSeen = nil; return end
	local where = ns.Context.IsAny(p.cond) and L["Anywhere"] or (ns.Context.DescribeCond(p.cond):gsub(", ", " · "))
	-- a button's name: in brackets, gold (a text cannot be bold in part)
	local function Name(label) return W.Color("ffd100", "[" .. label .. "]") end
	-- each button, then what it does; where it is not on now, why nothing shows
	local modes = {
		L["%s: turns on by itself where you chose (%s)."]:format(Name(L["Auto"]), where),
		L["%s: never turns on by itself."]:format(Name(L["Never"])),
		L["%s: on everywhere, whatever the conditions."]:format(Name(L["Always"])),
	}
	if ns.Presets.Active() ~= p then
		modes[#modes + 1] = W.Color(ORANGE, L["It does not turn on here, so the tracker stays hidden. To see it now, click %s."]:format("|r" .. Name(L["Always"]) .. "|cffff9933"))
	end
	ns.Tips.Show(f, {
		{ target = f.mode, side = "below", veil = true, text = table.concat(modes, "\n") },
		{ target = f.shopOpen, side = "above", veil = true,
			text = L["%s: before a raid, the list of what to bring, from your bank, the auction house or your other characters."]:format(Name(L["Prepare"])) },
	}, function()
		ns.settings.tipsSeen = true
		ConfigUI.ManualTipSoon()
	end)
end

-- The tips, once for everyone (those who made a preset before them too):
-- the first time the editor shows a preset.
function ConfigUI.MaybeTips()
	local f = ConfigUI.frame
	if ns.settings.tipsSeen or not f or ConfigUI.page ~= 1 then return end
	if ConfigUI.BetaShown() or (f.ask and f.ask:IsShown()) then return end
	local p = ConfigUI.selected and ns.Presets.Get(ConfigUI.selected)
	if p and not p.unset then ConfigUI.FirstTips(p) end
end

-- What Manual does, once per account (settings.manualTipSeen), the rest of
-- the screen darkened: the first time a consumable is marked so (added with
-- the mark, or by its pill), or as the window opens after the migration
-- turned some on (db.manualMoved, then listed). Seen once closed by Got it
-- or Escape; cut short by a fight or with the window, it comes back.
function ConfigUI.ManualTip(p, id)
	if ns.settings.manualTipSeen then return end
	ConfigUI.manualDue = { preset = p.id, item = id }
	ConfigUI.ManualTipSoon()
end
-- once the line is drawn, and what is being opened or closed is done
function ConfigUI.ManualTipSoon()
	if ns.settings.manualTipSeen or not (ConfigUI.manualDue or ns.db.manualMoved) then return end
	C_Timer.After(0, function() ns.SafeCall("Manual tip", ConfigUI.MaybeManualTip) end)
end

-- "Raid: Flask of the Titans, Gizzard Gum", a line per preset
local MOVED_LINES = 8
local function MovedText(moved)
	local names, order = {}, {}
	for _, m in ipairs(moved) do
		local p = ns.Presets.Get(m.preset)
		if p then
			if not names[p] then names[p] = {}; order[#order + 1] = p end
			table.insert(names[p], ns.Catalog.Name(m.item))
		end
	end
	if #order == 0 then return nil end
	local lines = {}
	for i = 1, math.min(#order, MOVED_LINES) do
		lines[i] = L["%s: %s"]:format(W.Color(GOLD, order[i].name), table.concat(names[order[i]], ", "))
	end
	if #order > MOVED_LINES then lines[#lines + 1] = L["and %d more presets"]:format(#order - MOVED_LINES) end
	return L["These were disabled, they are now enabled and Manual:"] .. "\n" .. table.concat(lines, "\n")
		.. "\n\n" .. L["To go back: right-click the line and untick Enabled."]
end

-- The list scrolled so that a line is in its middle, as far as it goes;
-- true when the line is still in the lower half.
local function ScrollToItem(f, p, i)
	local view = math.max(ITEM_ROW_H, (tonumber(f.scroll:GetHeight()) or 0) - ns.OrderUI.Covered())
	local top = (i - 1) * ITEM_ROW_H
	local at = math.max(0, math.min(#p.items * ITEM_ROW_H - view, top + ITEM_ROW_H / 2 - view / 2))
	local function Set() f.scroll.scrollTarget = at; f.scroll:SetVerticalScroll(at) end
	-- a line just added: the scroll bar stops at the old end of the list
	-- until the game has measured it, hence again at the next frame
	if f.scroll.UpdateScrollChildRect then f.scroll:UpdateScrollChildRect() end
	Set()
	C_Timer.After(0, Set)
	return top - at > view / 2
end

-- Where a Manual consumable (m: { preset, item }) is: its preset, its place;
-- nil when gone, not Manual anymore, or in a preset not seen here.
local function FindManual(m)
	local p = m and ns.Presets.Get(m.preset)
	if not ns.Presets.Visible(p) then return nil end
	for i, e in ipairs(p.items) do if e.id == m.item and e.manual then return p, i end end
end

function ConfigUI.MaybeManualTip()
	local f = ConfigUI.frame
	if ns.settings.manualTipSeen or not (f and f:IsShown()) or ConfigUI.page ~= 1 or ns.InCombat() then return end
	if ConfigUI.BetaShown() or (f.ask and f.ask:IsShown()) or ns.Tips.Shown() then return end -- it follows them
	local moved = ns.db.manualMoved
	local list = moved and MovedText(moved)
	if moved and not list then ns.db.manualMoved, moved = nil, nil end -- their presets deleted since
	-- always on a line: the one just marked, else the first one moved in the
	-- preset shown, else in another this character sees (then shown). None:
	-- it waits (another class's presets: until a character sees them).
	local p, index = FindManual(ConfigUI.manualDue)
	if not p then
		ConfigUI.manualDue = nil
		for _, m in ipairs(moved or {}) do
			local q, i = FindManual(m)
			if q and (not p or (q.id == ConfigUI.selected and p ~= q)) then p, index = q, i end
		end
	end
	if not p then return end
	ConfigUI.selected = p.id
	ConfigUI.Refresh()
	local row, low = ConfigUI.itemRows[index], ScrollToItem(f, p, index)
	local text = W.Color(GOLD, "[" .. L["Manual"] .. "]") .. " "
		.. L["Tracked and bought, never used by the rebuff button: click its line in the tracker to use it."]
		.. "\n\n" .. L["Flasks and Blasted Lands buffs are Manual by default: they last long and cost a lot."]
		.. "\n\n" .. L["To remove it: click Manual on the line."]
	if list then text = text .. "\n\n" .. list end
	-- the search box would keep the keys, Escape too
	local box = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
	if box and box.ClearFocus then box:ClearFocus() end
	ns.Tips.Show(f, { { target = row, arrowTo = row.manualPill, scroll = f.scroll, side = low and "above" or "below", text = text, veil = true,
		width = 320 } }, function()
		ns.settings.manualTipSeen = true
		ns.db.manualMoved, ConfigUI.manualDue = nil, nil
	end)
end

-- The answer ticked while the question is open, for the Activation
-- dropdown (nil: not asking about this preset).
function ConfigUI.AskedCond(p)
	local a = ConfigUI.frame and ConfigUI.frame.ask
	if not (a and a:IsShown() and a.preset == p) then return nil end
	return ASK_CHOICES[a.choice or 1][2]
end

-- The welcome (no preset for this character yet): what a preset is, then
-- the starts, as a list on the left like the rest of the window: one line
-- per WoWSims setup of the class, an empty preset, an import.
local SIM_ROW_H = 34

-- What sets a WoWSims setup apart from the class's others (often only the
-- weapon oil or stone): its items the others do not all have, two at most.
function ConfigUI.SimOwnItems(sim, sims)
	if #sims < 2 then return {} end
	local seen = {}
	for _, other in ipairs(sims) do
		for _, pick in ipairs(other.items) do
			local key = pick[1] .. ":" .. (pick[2] or "")
			seen[key] = (seen[key] or 0) + 1
		end
	end
	local out, more = {}, 0
	for _, pick in ipairs(sim.items) do
		if seen[pick[1] .. ":" .. (pick[2] or "")] < #sims then
			if #out < 2 then
				out[#out + 1] = ns.Catalog.Name(pick[1]) .. (pick[2] == "oh" and " (OH)" or "")
			else more = more + 1 end
		end
	end
	if more > 0 then out[#out] = out[#out] .. " +" .. more end
	return out
end
function ConfigUI.CreateWelcome(f, page)
	local w = CreateFrame("Frame", nil, page)
	w:SetPoint("TOPLEFT", page, "TOPLEFT", 18, -(22 + HEADER_H + 8) - 10)
	w:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -18, 4 + FOOTER_H + 6)
	f.welcome, f.none = w, w
	w.title = W.Text(w, "GameFontNormalLarge", L["Welcome to %s"]:format(ns.DISPLAY_NAME))
	w.title:SetPoint("TOPLEFT", w, "TOPLEFT", 0, 0)
	w.text = W.Text(w, "GameFontHighlight",
		L["No more forgotten elixirs. Make a preset for each activity (raids, dungeons, farming): the tracker shows what is missing, and the rebuff button puts it back up in one click."])
	w.text:SetPoint("TOPLEFT", w.title, "BOTTOMLEFT", 0, -8)
	w.text:SetPoint("RIGHT", w, "RIGHT", 0, 0)
	w.text:SetJustifyH("LEFT")
	w.start = W.Heading(w, "")
	w.start:SetPoint("TOPLEFT", w.text, "BOTTOMLEFT", 0, -18)
	w.start.line:SetPoint("RIGHT", w, "RIGHT", 0, 0)
	-- /prep sims: another class's setups, to check them (preview only)
	w.classBtn = W.DropButton(w, 150, function(_, root)
		for _, cls in ipairs({ 1, 2, 3, 4, 5, 7, 8, 9, 11 }) do
			root:CreateRadio(ConfigUI.ClassNameOf(cls), function() return ConfigUI.WelcomeClass() == cls end, function()
				ConfigUI.previewClass = cls
				ConfigUI.Refresh()
			end)
		end
	end)
	w.classBtn:SetHeight(18)
	w.classBtn:SetPoint("BOTTOMRIGHT", w.start.line, "TOPRIGHT", 0, 3)
	w.classBtn:Hide()
	w.sims, w.simRows = {}, {}
	-- the other start, as much a card as WoWSims': a custom preset, and how
	-- its consumables come in (at the bottom of the window, over the footer)
	w.hints = W.Text(w, "GameFontHighlightSmall", L["Add its consumables: |T%s:14|t drag them from your bags  ·  |T%s:14|t search by name or stat (\"elixir str\")  ·  |T%s:14|t pick them from the list"]:format(
		"Interface\\Icons\\INV_Misc_Bag_08", "Interface\\Common\\UI-Searchbox-Icon", "Interface\\Icons\\INV_Misc_Note_01"))
	w.hints:SetPoint("BOTTOMLEFT", w, "BOTTOMLEFT", 6, 6)
	w.hints:SetPoint("RIGHT", w, "RIGHT", 0, 0)
	w.hints:SetJustifyH("LEFT")
	local custom = CreateFrame("Frame", nil, w)
	custom:SetHeight(SIM_ROW_H)
	custom:SetPoint("BOTTOMLEFT", w.hints, "TOPLEFT", -6, 6)
	custom:SetPoint("RIGHT", w, "RIGHT", 0, 0)
	custom.icon = custom:CreateTexture(nil, "ARTWORK")
	custom.icon:SetSize(22, 22)
	custom.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	custom.icon:SetPoint("LEFT", custom, "LEFT", 6, 0)
	custom.icon:SetTexture("Interface\\Icons\\INV_Misc_Bag_10")
	custom.name = W.Text(custom, "GameFontHighlight", L["Custom preset"])
	custom.name:SetPoint("LEFT", custom.icon, "RIGHT", 8, 0)
	custom.count = W.Text(custom, "GameFontDisableSmall", L["your own pick, for any activity"])
	custom.count:SetPoint("LEFT", custom.name, "RIGHT", 8, 0)
	f.new = W.Button(custom, L["Create"], 70, 22)
	f.new:SetPoint("RIGHT", custom, "RIGHT", -4, 0)
	f.new:SetScript("OnClick", function()
		W.Prompt(L["Name of the new preset"], L["New preset"], function(name)
			local p = ConfigUI.NewPreset(name)
			Select(p.id)
			ConfigUI.AskActivation(p)
		end)
	end)
	w.custom = custom
	w.other = W.Heading(w, L["Custom preset"])
	w.other:SetPoint("BOTTOMLEFT", custom, "TOPLEFT", 0, 10)
	w.other.line:SetPoint("RIGHT", w, "RIGHT", 0, 0)
	-- a preset someone shared: its import, on the heading's line
	w.import = W.Button(w, L["Import..."], 90, 18)
	w.import:SetPoint("BOTTOMRIGHT", w.other.line, "TOPRIGHT", 0, 3)
	w.import:SetScript("OnClick", function() ConfigUI.ImportPreset() end)
	ConfigUI.FillWelcome()
end

local CLASS_FILES = { [1] = "WARRIOR", [2] = "PALADIN", [3] = "HUNTER", [4] = "ROGUE", [5] = "PRIEST",
	[7] = "SHAMAN", [8] = "MAGE", [9] = "WARLOCK", [11] = "DRUID" }
ConfigUI.CLASS_FILES = CLASS_FILES
function ConfigUI.ClassNameOf(cls)
	if cls == select(2, ns.ClassInfo()) then return ns.ClassName() end
	local file = CLASS_FILES[cls]
	return (LOCALIZED_CLASS_NAMES_MALE and file and LOCALIZED_CLASS_NAMES_MALE[file]) or file or tostring(cls)
end
-- The class the welcome shows the setups of: the character's, or another
-- one previewed (/prep sims).
function ConfigUI.WelcomeClass()
	return ConfigUI.previewing and ConfigUI.previewClass or select(2, ns.ClassInfo())
end

-- The welcome's WoWSims setups, for the class shown. Another class's are a
-- preview: their Create buttons greyed.
function ConfigUI.FillWelcome()
	local f = ConfigUI.frame or {}
	local w = f.welcome
	if not w then return end
	local cls = ConfigUI.WelcomeClass()
	local preview = cls ~= select(2, ns.ClassInfo())
	local sims = ns.Presets.WowSimsForClass(cls)
	w.start:SetText(#sims > 0 and L["Start from WoWSims - %s"]:format(ConfigUI.ClassNameOf(cls)) or L["Start"])
	w.classBtn:SetShown(ConfigUI.previewing and true or false)
	w.classBtn:SetText(ConfigUI.ClassNameOf(cls))
	for i, sim in ipairs(sims) do
		local row = w.simRows[i]
		if not row then
			row = CreateFrame("Frame", nil, w)
			row:SetHeight(SIM_ROW_H)
			row:SetPoint("TOPLEFT", w.start, "BOTTOMLEFT", 0, -8 - (i - 1) * SIM_ROW_H)
			row:SetPoint("RIGHT", w, "RIGHT", 0, 0)
			row.hl = row:CreateTexture(nil, "BACKGROUND")
			row.hl:SetAllPoints()
			row.hl:SetColorTexture(1, 1, 1, i % 2 == 0 and 0.03 or 0)
			-- the icons of the specs it is for, then its name
			row.icons = {}
			for k = 1, 3 do
				local t = row:CreateTexture(nil, "ARTWORK")
				t:SetSize(22, 22)
				t:SetTexCoord(0.07, 0.93, 0.07, 0.93)
				t:SetPoint("LEFT", row, "LEFT", 6 + (k - 1) * 24, 0)
				row.icons[k] = t
			end
			row.name = W.Text(row, "GameFontHighlight")
			row.count = W.Text(row, "GameFontDisableSmall")
			row.count:SetPoint("LEFT", row.name, "RIGHT", 8, 0)
			row.count:SetJustifyH("LEFT")
			if row.count.SetWordWrap then row.count:SetWordWrap(false) end
			local b = W.Button(row, L["Create"], 70, 22)
			b:SetPoint("RIGHT", row, "RIGHT", -4, 0)
			row.count:SetPoint("RIGHT", b, "LEFT", -8, 0)
			b:SetScript("OnClick", function() if row.sim then ConfigUI.StartFromWowSims(row.sim) end end)
			-- its consumables in a tooltip, over the whole line (lit) as over
			-- its button
			local function Tip(owner)
				W.TipOpen(owner)
				ConfigUI.SimTooltip(GameTooltip, row.sim, L["A preset with these consumables, to adjust as you like."])
				W.TipShow()
			end
			row.over = row:CreateTexture(nil, "BACKGROUND", nil, 1)
			row.over:SetAllPoints()
			row.over:SetColorTexture(1, 0.82, 0, 0.08)
			row.over:Hide()
			row:EnableMouse(true)
			row:SetScript("OnEnter", function(self) self.over:Show(); Tip(b) end)
			row:SetScript("OnLeave", function(self) self.over:Hide(); GameTooltip:Hide() end)
			b:SetScript("OnEnter", function() row.over:Show(); Tip(b) end)
			b:SetScript("OnLeave", function() row.over:Hide(); GameTooltip:Hide() end)
			row.button = b
			w.simRows[i] = row
		end
		row.sim, row.preview = sim, preview
		local icons = ConfigUI.SimIcons(sim)
		for k, t in ipairs(row.icons) do
			t:SetShown(icons[k] ~= nil)
			if icons[k] then t:SetTexture(icons[k]) end
		end
		row.name:ClearAllPoints()
		row.name:SetPoint("LEFT", row, "LEFT", 6 + #icons * 24 + (#icons > 0 and 4 or 0), 0)
		row.name:SetText(ConfigUI.SimLabel(sim))
		local own = ConfigUI.SimOwnItems(sim, sims)
		local stones = sim.stones and (#sim.stones.mh > 0 or #sim.stones.oh > 0) and 1 or 0
		row.count:SetText(L["%d consumables"]:format(#sim.items + stones)
			.. (#own > 0 and L[", with %s"]:format(table.concat(own, ", ")) or ""))
		row.button:SetEnabled(true) -- another class's too: made on this character, to look at it
		row:Show()
		w.sims[i] = row.button
	end
	for i = #sims + 1, #w.simRows do w.simRows[i]:Hide(); w.sims[i] = nil end
	w.other:SetText(L["Custom preset"])
end

-- No preset: the header shows the class (its icon, "Presets - Class", a
-- line under it) and the footer how to come back.
function ConfigUI.RefreshNoPreset()
	local f = ConfigUI.frame
	ConfigUI.FillWelcome()
	local classFile = CLASS_FILES[ConfigUI.WelcomeClass()]
	local coords = CLASS_ICON_TCOORDS and classFile and CLASS_ICON_TCOORDS[classFile]
	if coords then
		f.classIcon:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes")
		f.classIcon:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
	else
		f.classIcon:SetTexture(ns.ICON)
	end
	f.presetBtn:SetText(L["Presets - %s"]:format(ConfigUI.ClassNameOf(ConfigUI.WelcomeClass())))
	f.noneSub:SetText(ConfigUI.previewing and L["Preview of the WoWSims setups: /prep sims again to stop"]
		or L["No preset on this character yet"])
end

-- "active", "forced", "auto: raid instance", "never auto"
local function PresetState(q, active, how)
	if q == active then return how == "forced" and W.Color(ORANGE, L["always"]) or W.Color(GREEN, L["active"]) end
	if not q.auto then return W.Color(GREY, L["never auto"]) end
	return W.Color(GREY, ns.Context.DescribeCond(q.cond))
end

-- A preset's icon: the one chosen, or its first consumable's, or the addon's.
function ConfigUI.PresetIcon(p)
	if not p then return ns.ICON end
	if p.icon then return p.icon end
	local first = p.items and p.items[1]
	return first and ns.Catalog.Icon(first.id) or ns.ICON
end

-- Auto / Off / Forced for the selected preset.
function ConfigUI.SetMode(key)
	local p = Selected()
	if not p then return end
	p.unset = nil -- a mode chosen: no more "choose where"
	if key == "forced" then
		ns.Presets.Force(p.id)
		return
	end
	p.auto = key == "auto"
	if ns.char.forced == p.id then ns.Presets.Force(nil) else ns.Presets.Changed() end
end

local function IconText(icon, text) return "|T" .. icon .. ICON_CROP .. L[text] end

-- Icons to choose from: the preset's consumables, then a few themes.
local ICON_CHOICES = {
	{ "Interface\\Icons\\INV_Potion_62", "Flask" },
	{ "Interface\\Icons\\INV_Misc_Head_Dragon_01", "Raid" },
	{ "Interface\\Icons\\INV_Misc_Key_03", "Dungeon" },
	{ "Interface\\Icons\\INV_Sword_04", "Damage" },
	{ "Interface\\Icons\\INV_Shield_06", "Tank" },
	{ "Interface\\Icons\\Spell_Fire_FireBolt02", "Caster" },
	{ "Interface\\Icons\\Spell_Holy_HolyBolt", "Healer" },
	{ "Interface\\Icons\\Ability_Druid_CatForm", "Cat" },
	{ "Interface\\Icons\\Ability_Racial_BearForm", "Bear" },
	{ "Interface\\Icons\\INV_Misc_Map_01", "Questing" },
	{ "Interface\\Icons\\INV_Pick_02", "Farming" },
	{ "Interface\\Icons\\Spell_Fire_FireArmor", "Fire resistance" },
	{ "Interface\\Icons\\Spell_Nature_ProtectionformNature", "Nature resistance" },
	{ "Interface\\Icons\\Spell_Shadow_AntiShadow", "Shadow resistance" },
}

local function IconMenu(_, root)
	local p = Selected()
	if not p then return end
	local function Choice(icon, text)
		root:CreateRadio(IconText(icon, text), function() return p.icon == icon end,
			function() p.icon = icon; ns.Presets.Changed() end)
	end
	local first = p.items[1]
	root:CreateRadio(IconText(first and ns.Catalog.Icon(first.id) or ns.ICON, L["Automatic (its first consumable)"]),
		function() return p.icon == nil end, function() p.icon = nil; ns.Presets.Changed() end)
	if #p.items > 0 then
		root:CreateTitle(L["Its consumables"])
		local seen = {}
		for _, e in ipairs(p.items) do
			local icon = ns.Catalog.Icon(e.id)
			if icon and not seen[icon] then
				seen[icon] = true
				Choice(icon, ns.Catalog.Name(e.id))
			end
		end
	end
	root:CreateTitle(L["Icons"])
	for _, c in ipairs(ICON_CHOICES) do Choice(c[1], c[2]) end
end

-------------------------------------------------------------------------------
-- The other characters' presets, to prepare from this one (a bank
-- character): a heading per character (its class colour), a line per preset
-- with how far it is; one click prepares it (again: stops).
-------------------------------------------------------------------------------
function ConfigUI.OthersPresets()
	local out = {}
	for _, o in ipairs(ns.Stock.OtherChars()) do
		local presets = ns.Presets.For(o.key)
		if #presets > 0 then out[#out + 1] = { o = o, presets = presets } end
	end
	return out
end

-- the name in its class colour; full: with the surname (Forever)
function ConfigUI.CharName(o, full)
	local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[o.char.class or ""]
	local name = full and ns.Stock.FullName(o.key) or o.name
	return color and color.colorStr and ("|c" .. color.colorStr .. name .. "|r") or name
end

-- "ready", "2 to fetch" (bank, mail, here, alts), "3 to get"
function ConfigUI.ReadyText(q, key)
	local c = ns.Presets.ShoppingCounts(q, key)
	if c.total == 0 then return W.Color(GREY, L["nothing set"]) end
	if c.get > 0 then return W.Color(RED, L["%d to get"]:format(c.get)) end
	if c.farm > 0 then return W.Color("8888ff", L["%d to farm"]:format(c.farm)) end
	if c.ready < c.total then return W.Color(ORANGE, L["%d to fetch"]:format(c.total - c.ready)) end
	return W.Color(GREEN, L["ready"])
end

function ConfigUI.PreparingIt(id, key) return ns.char.preparing == id and ns.char.preparingFor == key end

function ConfigUI.TogglePreparing(id, key)
	if ConfigUI.PreparingIt(id, key) then ns.Presets.SetPreparing(nil) else ns.Presets.SetPreparing(id, key) end
	ConfigUI.Refresh()
end

-- "Prepare for": every other character's presets in one list, under their
-- name (like the kinds in Add consumable). direct: in root itself (the
-- header's button), else in a "Prepare for" submenu.
function ConfigUI.PrepareForMenu(root, direct)
	local others = ConfigUI.OthersPresets()
	local sub = direct and root or root:CreateButton(L["Prepare for"])
	if sub.SetScrollMode then sub:SetScrollMode(480) end
	if #others == 0 then
		local none = sub:CreateButton(W.Color(GREY, L["no other character's preset seen yet"]), function() end)
		if none.SetEnabled then none:SetEnabled(false) end
		return
	end
	for i, e in ipairs(others) do
		if i > 1 then sub:CreateDivider() end
		sub:CreateTitle(ConfigUI.CharName(e.o))
		for _, q in ipairs(e.presets) do
			local id, key = q.id, e.o.key
			sub:CreateRadio(IconText(ConfigUI.PresetIcon(q), q.name) .. "   " .. ConfigUI.ReadyText(q, key),
				function() return ConfigUI.PreparingIt(id, key) end,
				function() ConfigUI.TogglePreparing(id, key) end)
		end
	end
	if ns.Presets.PreparingFor() then
		sub:CreateDivider()
		sub:CreateButton(L["Stop preparing"], function() ns.Presets.SetPreparing(nil); ConfigUI.Refresh() end)
	end
end

-- The minimap button's Prepare: this character's presets, the
-- active one or not (back in town after a raid, none is).
function ConfigUI.PrepareMenu(root)
	local sub = root:CreateButton(L["Prepare"])
	for _, q in ipairs(ns.Presets.Mine()) do
		local id = q.id
		sub:CreateButton(IconText(ConfigUI.PresetIcon(q), q.name) .. "   " .. ConfigUI.ReadyText(q),
			function() ns.Presets.SetPreparing(id) end)
	end
end

-- "Shared with": who sees the preset.
function ConfigUI.ScopeMenu(root, p)
	local sub = root:CreateButton(L["Shared with"])
	local className = ns.ClassName()
	local me = UnitName("player") or L["this character"]
	local mine = ns.Presets.CanShare(p)
	for _, e in ipairs({ { "char", L["Only %s"]:format(me) }, { "class", L["All %ss"]:format(className) }, { "all", L["All characters"] } }) do
		local key = e[1]
		local radio = sub:CreateRadio(e[2], function() return (p.scope or "class") == key end,
			function() ns.Presets.SetScope(p, key) end)
		if not mine and radio and radio.SetEnabled then radio:SetEnabled(false) end
	end
	if sub.SetTooltip then
		sub:SetTooltip(function(tooltip)
			tooltip:SetText(L["Shared with"])
			if mine then
				tooltip:AddLine(L["Which of your characters see this preset."], 1, 1, 1, true)
			else
				-- another character's: only its maker shares it differently
				tooltip:AddLine(L["Made by %s: only %s changes who sees it. Duplicate it for a copy of your own."]
					:format(ns.Presets.CreatorName(p), ns.Presets.CreatorName(p)), 1, 1, 1, true)
			end
		end)
	end
end

-- New preset: empty, from a WoWSims setup of the class (like the
-- welcome), or imported
function ConfigUI.NewPresetMenu(root)
	local sub = root:CreateButton(L["New preset"])
	sub:CreateButton(L["Empty preset..."], NewPreset)
	local sims = ns.Presets.WowSimsForClass()
	if #sims > 0 then
		sub:CreateDivider()
		sub:CreateTitle(L["From WoWSims - %s"]:format(ns.ClassName()))
		for _, sim in ipairs(sims) do
			local b = sub:CreateButton(ConfigUI.SimLabel(sim), function() ConfigUI.StartFromWowSims(sim) end)
			if b and b.SetTooltip then
				b:SetTooltip(function(tooltip) ConfigUI.SimTooltip(tooltip, sim, L["A new preset with these consumables."]) end)
			end
		end
	end
	sub:CreateDivider()
	sub:CreateButton(L["Import..."], function() ConfigUI.ImportPreset() end)
end

local function PresetsMenu(_, root)
	local mine = ns.Presets.Mine()
	local active, how = ns.Presets.Active()
	root:CreateTitle(L["Presets - %s"]:format(ns.ClassName()))
	for _, q in ipairs(mine) do
		local id = q.id
		local by = q.creator and not ns.Presets.CanShare(q) and L[", by %s"]:format(ns.Presets.CreatorName(q)) or ""
		local shared = q.scope == "char" and W.Color(GREY, L["  - this character"])
			or (q.scope == "all" and W.Color(GREY, L["  - all characters"] .. by)) or ""
		root:CreateRadio(IconText(ConfigUI.PresetIcon(q), q.name) .. "   " .. PresetState(q, active, how) .. shared,
			function() return ConfigUI.selected == id end, function() Select(id) end)
	end
	if #mine == 0 then root:CreateTitle(W.Color(GREY, L["none yet"])) end
	ConfigUI.NewPresetMenu(root)
	ConfigUI.PrepareForMenu(root)
	local p = Selected()
	if not p then return end
	root:CreateDivider()
	root:CreateTitle(p.name)
	root:CreateButton(L["Rename..."], function()
		W.Prompt(L["Rename the preset"], p.name, function(name) p.name = name; ns.Presets.Changed() end)
	end)
	root:CreateButton(L["Duplicate"], function() Select(ns.Presets.New(p.name .. L[" (copy)"], p).id) end)
	ConfigUI.ScopeMenu(root, p)
	root:CreateButton(L["Export..."], function() ConfigUI.ExportPreset(p) end)
	if #mine > 1 then
		-- the order is the priority between automatic presets
		local up = root:CreateButton(L["Move up (checked first)"], function() ns.Presets.Move(p.id, -1) end)
		local down = root:CreateButton(L["Move down"], function() ns.Presets.Move(p.id, 1) end)
		if mine[1] == p and up.SetEnabled then up:SetEnabled(false) end
		if mine[#mine] == p and down.SetEnabled then down:SetEnabled(false) end
	end
	root:CreateButton(W.Color(RED, L["Delete..."]), function() DeletePreset(p) end)
end

-------------------------------------------------------------------------------
-- Consumable rows: in use, icon, name and stats, count to keep in the bags
-- (-/+ by stack, Shift: by one), weapon hand, remove.
-------------------------------------------------------------------------------
local function SaveWant(box)
	local p, row = Selected(), box:GetParent()
	local e = p and row.index and p.items[row.index]
	if not e then return end
	e.want = math.max(0, tonumber(box:GetText()) or 0)
	e.stackPending = nil
	ns.Presets.CapUnique(e)
	box:ClearFocus()
	ns.Presets.Changed()
end

function ConfigUI.ItemRowUnderMouse()
	local f = ConfigUI.frame
	if not (f and f.scroll:IsMouseOver()) or ns.OrderUI.UnderMouse() then return end
	for _, row in ipairs(ConfigUI.itemRows) do
		if row:IsShown() and row.index and row:IsMouseOver() then return row end
	end
end

function ConfigUI.HighlightRows()
	local f = ConfigUI.frame
	local hovered = ConfigUI.ItemRowUnderMouse()
	for _, row in ipairs(ConfigUI.itemRows) do
		local on = row == hovered and not ConfigUI.itemDrag
		if row.highlight:IsShown() ~= on then
			row.highlight:SetShown(on)
			ConfigUI.DrawPills(row)
		end
	end
	-- while dragging a line: where it would go (above the hovered line when
	-- moving up, under it when moving down)
	local line = f and f.itemDropLine
	if not line then return end
	local from = ConfigUI.itemDrag
	if from and hovered and hovered.index ~= from then
		line:ClearAllPoints()
		local edge = hovered.index < from and "TOP" or "BOTTOM"
		line:SetPoint(edge .. "LEFT", hovered, edge .. "LEFT", 0, 0)
		line:SetPoint(edge .. "RIGHT", hovered, edge .. "RIGHT", 0, 0)
		line:Show()
	elseif line:IsShown() then
		line:Hide()
	end
end

-- The stats line of a consumable and its tooltip lines, from the stacking:
-- what counts in a light grey, what another gives more of in a dark grey
-- with its name, an elixir its group's first one keeps out in orange.
local LIGHT, DARK = "c8c8c8", "6e6e6e"
function ConfigUI.StackingInfo(c, e, r, beats, conflicts, raid)
	local lines = {}
	if not c then return "", lines end
	local S = ns.Stacking
	if not (r and #r.parts > 0) then
		-- no stats to weigh: the old line, and its clashes (flask, food, hand)
		local info = ns.StatText(c.s) or ns.Catalog.KIND_LABEL[c.k] or ""
		if conflicts and not e.off then
			info = W.Color(ORANGE, L["does not stack with %s"]:format(table.concat(conflicts, ", ")))
			lines[#lines + 1] = { L["Does not stack with %s"]:format(table.concat(conflicts, ", ")), 1, 0.6, 0.2 }
		end
		return info, lines
	end
	-- what it adds first, then in orange what another one already gives
	-- (a light grey went unnoticed)
	local texts, lost = {}, {}
	for _, part in ipairs(r.parts) do
		if part.by and not r.blockedBy then
			lost[#lost + 1] = W.Color(ORANGE, L["%s already given (%s)"]:format(S.PartText(part), S.ShortName(part.by)))
			if type(part.by) == "string" then
				lines[#lines + 1] = { L["%s: replaced by %s"]:format(S.PartText(part), S.ShortName(part.by)), 1, 0.6, 0.2 }
			else
				lines[#lines + 1] = { L["%s: %s gives as much or more"]:format(S.PartText(part), ns.Catalog.Name(part.by)), 1, 0.6, 0.2 }
			end
		else
			texts[#texts + 1] = W.Color(r.blockedBy and DARK or LIGHT, S.PartText(part))
		end
	end
	for _, t in ipairs(lost) do texts[#texts + 1] = t end
	local info = table.concat(texts, W.Color(DARK, ", "))
	if e.off then return info, lines end
	if r.blockedBy then
		local name = S.ShortName(r.blockedBy)
		info = W.Color(ORANGE, L["not applied: %s first"]:format(name)) .. "  " .. info
		lines[#lines + 1] = { L["Not applied: %s comes first (same group)"]:format(ns.Catalog.Name(r.blockedBy)), 1, 0.6, 0.2 }
	elseif beats then
		info = info .. "  " .. W.Color(ORANGE, L["(%s left out)"]:format(table.concat(beats, ", ")))
		lines[#lines + 1] = { L["%s left out (same group)"]:format(table.concat(beats, ", ")), 1, 0.6, 0.2 }
	elseif conflicts then
		-- a clash outside the groups (two flasks, two Well Fed foods, one hand)
		lines[#lines + 1] = { L["Does not stack with %s"]:format(table.concat(conflicts, ", ")), 1, 0.6, 0.2 }
		info = W.Color(ORANGE, L["does not stack with %s"]:format(table.concat(conflicts, ", ")))
	end
	return info, lines
end

-- The selected preset's effective stats: what counts once the stacking is
-- weighed, main stats first.
function ConfigUI.StatsTooltip(owner)
	local p = Selected()
	if not p then return end
	local raid = ns.Stacking.GroupRaid()
	local _, totals = ns.Stacking.Evaluate(ns.Stacking.PresetIds(p), raid)
	W.TipOpen(owner)
	GameTooltip:SetText(L["What the preset gives"])
	local labels = {}
	for label in pairs(totals) do labels[#labels + 1] = label end
	table.sort(labels, function(a, b)
		local ma, mb = ns.Catalog.MainStatOrder(a) or 99, ns.Catalog.MainStatOrder(b) or 99
		if ma ~= mb then return ma < mb end
		return a < b
	end)
	local pctLabels = { Crit = true, Hit = true, ["Spell hit"] = true, ["Spell crit"] = true, Dodge = true, Parry = true,
		Block = true, Haste = true, ["Spell haste"] = true, ["Attack speed"] = true, ["Cast speed"] = true }
	W.TipList(GameTooltip, labels, function(label)
		GameTooltip:AddDoubleLine(L[label], string.format("%+g%s", totals[label], pctLabels[label] and "%" or ""), 1, 1, 1, 0.6, 1, 0.6)
	end)
	if #labels == 0 then GameTooltip:AddLine(L["No stats from its consumables."], 0.7, 0.7, 0.7) end
	W.TipShow()
end

-- Next or previous multiple of the stack (by one with Shift).
function ConfigUI.StepWant(want, stack, dir, single)
	want, stack = want or 0, math.max(1, stack or 1)
	if single then return math.max(0, math.min(999, want + dir)) end
	local n
	if dir > 0 then n = (math.floor(want / stack) + 1) * stack
	elseif want % stack ~= 0 then n = math.floor(want / stack) * stack
	else n = want - stack end
	return math.max(0, math.min(999, n))
end

local function WantTooltip(self)
	local row = self.row or self:GetParent()
	W.TipOpen(self)
	GameTooltip:SetText(L["Keep in bags"])
	local unique = row.id and ns.Catalog.UniqueCount(row.id)
	if unique then
		GameTooltip:AddLine(L["Unique: you can carry %d at a time."]:format(unique), 1, 1, 1, true)
		W.TipShow()
		return
	end
	GameTooltip:AddLine(L["How many to have on you. The checklist and the shopping line count what is missing (from the bank, to buy or craft)."], 1, 1, 1, true)
	GameTooltip:AddLine(L["- / +: a stack less or more. Shift: one by one."], 0.6, 0.6, 0.6, true)
	W.TipShow()
end

local function StepButton(row, text, dir)
	local b = W.Button(row, text, 20, 20)
	b.row = row
	b:SetScript("OnClick", function()
		local p = Selected()
		local e = p and row.index and p.items[row.index]
		if not e then return end
		e.want = ConfigUI.StepWant(e.want, ns.Presets.StackSize(e.id), dir, IsShiftKeyDown())
		e.stackPending = nil
		ns.Presets.CapUnique(e)
		ns.Presets.Changed()
	end)
	b:SetScript("OnEnter", WantTooltip)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return b
end

-- from the right edge: remove 0-22, + 28-48, count 56-86, - 94-114
local NAME_RIGHT = 120

-- Another consumable in place of one, keeping its place in the list, its
-- count to keep, its hand and whether it is in use. Its Manual mark too,
-- unless only one of the two has it by default: then the new one's.
function ConfigUI.ReplaceItem(p, index, newId)
	local e = p and p.items[index]
	if not e or e.id == newId then return end
	for _, o in ipairs(p.items) do if o.id == newId then return end end
	local old = ns.Catalog.Get(e.id)
	if ns.Catalog.ManualByDefault(e.id) ~= ns.Catalog.ManualByDefault(newId) then
		local was = e.manual
		e.manual = ns.Catalog.ManualByDefault(newId) or nil
		if e.manual and not was then ConfigUI.ManualTip(p, newId) end
	end
	e.id = newId
	local c, weapons = ns.Catalog.Get(newId), ns.Catalog.WEAPON_KINDS
	if not (c and weapons[c.k]) then e.slot = nil
	elseif c.k == "weapon" and not (old and weapons[old.k]) then e.slot = "auto" end
	ns.Presets.Changed()
end

-- Right-click menu of a consumable line: in use, weapon hand, craft or buy,
-- another in its place or under it, order, links, remove. (Its count and
-- its marks are on the line itself.)
-- the game's coin stack (the auctioneers on the minimap), and Craft or buy's arrows
local COINS = "|TInterface\\Minimap\\Tracking\\Auctioneer:16:16:0:0|t "
local TO_TOP = "|TInterface\\Buttons\\Arrow-Up-Up:12:12:0:3:16:16:0:16:0:16|t "
local TO_BOTTOM = "|TInterface\\Buttons\\Arrow-Down-Up:12:12:0:-3:16:16:0:16:0:16|t "
local function ItemMenu(owner, root)
	local p = Selected()
	local index = owner.index
	local e = p and index and p.items[index]
	if not e then return end
	local c = ns.Catalog.Get(e.id)
	root:CreateTitle(ns.Catalog.Name(e.id))
	local enabled = root:CreateCheckbox(L["Enabled"], function() return not e.off end, function()
		e.off = not e.off or nil
		ns.Presets.Changed()
	end)
	if enabled and enabled.SetTooltip then
		enabled:SetTooltip(function(tooltip)
			tooltip:SetText(L["Enabled"])
			tooltip:AddLine(L["Tracked, counted in the shopping and used by the rebuff button. Disabled: kept in the list, ignored."], 1, 1, 1, true)
		end)
	end
	if c and ns.Catalog.WEAPON_KINDS[c.k] then
		local auto = root:CreateRadio(L["Auto"], function() return e.slot == "auto" end, function() e.slot = "auto"; ns.Presets.Changed() end)
		if auto and auto.SetTooltip then
			auto:SetTooltip(function(tooltip)
				tooltip:SetText(L["Auto"])
				tooltip:AddLine(L["On each melee weapon in hand it goes on. The count to keep is the total, for both hands."], 1, 1, 1, true)
			end)
		end
		root:CreateRadio(L["Main hand"], function() return e.slot ~= "oh" and e.slot ~= "auto" end, function() e.slot = "mh"; ns.Presets.Changed() end)
		root:CreateRadio(L["Off hand"], function() return e.slot == "oh" end, function() e.slot = "oh"; ns.Presets.Changed() end)
	end
	if ns.CraftUI.Has(e.id) then
		root:CreateButton(COINS .. L["Craft or buy..."], function() ns.CraftUI.Open(e.id) end)
	end
	-- alternatives: its other ranks, the others of its sections
	local inPreset = {}
	for _, o in ipairs(p.items) do inPreset[o.id] = true end
	-- every one of its sections, not the closest three; those already in
	-- the preset shown greyed (a disabled Greater Agility still names the
	-- Mongoose)
	local alts = ns.Catalog.Alternatives(e.id, nil, 12, ns.char.showAll)
	local raid = ns.Stacking.GroupRaid()
	-- text: what each would change; pick: a click on it
	local function Similar(label, text, pick)
		local menu = root:CreateButton(label)
		for i, sec in ipairs(alts) do
			if i > 1 then menu:CreateDivider() end
			menu:CreateTitle(sec.label)
			for _, alt in ipairs(sec.items) do
				local altId = alt.id
				local gain = inPreset[altId] and W.Color(GREY, L["in this preset"]) or text(altId)
				local b = menu:CreateButton("|T" .. ns.Catalog.Icon(altId) .. ICON_CROP .. ns.Catalog.Name(altId)
					.. (gain ~= "" and ("  " .. gain) or ""), function() pick(altId) end)
				if inPreset[altId] and b and b.SetEnabled then b:SetEnabled(false) end
				if b and b.SetTooltip then
					b:SetTooltip(function(tooltip) if tooltip.SetItemByID then tooltip:SetItemByID(altId) end end)
				end
			end
		end
	end
	if #alts > 0 then
		Similar(L["Replace with"], function(id) return ConfigUI.ReplaceText(p, index, id, raid) end,
			function(id) ConfigUI.ReplaceItem(p, index, id) end)
		-- one more, just under this line
		local ids = ns.Stacking.PresetIds(p)
		Similar(L["Add similar"], function(id) return ConfigUI.GainText(ids, id, raid) end,
			function(id) ns.Presets.AddItem(p, id, index + 1) end)
	end
	root:CreateDivider()
	local n = #p.items
	local top = root:CreateButton(TO_TOP .. L["Move to top"], function() ns.Presets.MoveItem(p, index, 1) end)
	local bottom = root:CreateButton(TO_BOTTOM .. L["Move to bottom"], function() ns.Presets.MoveItem(p, index, n) end)
	if index == 1 and top.SetEnabled then top:SetEnabled(false) end
	if index == n and bottom.SetEnabled then bottom:SetEnabled(false) end
	root:CreateDivider()
	root:CreateButton(L["Wowhead link"], function()
		W.CopyBox(L["%s on Wowhead"]:format(ns.Catalog.Name(e.id)), "https://www.wowhead.com/forever/item=" .. e.id)
	end)
	root:CreateButton(L["Link in chat"], function()
		local link = ConfigUI.ItemLink(e.id)
		if link and ChatEdit_InsertLink and not ChatEdit_InsertLink(link) and ChatFrame_OpenChat then ChatFrame_OpenChat(link) end
	end)
	root:CreateDivider()
	root:CreateButton(W.Color(RED, L["Remove"]), function() ns.Presets.RemoveItem(p, index) end)
end

function ConfigUI.ItemLink(id)
	local info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	local _, link = info(id)
	return link
end

function ConfigUI.ModifiedItemClick(id)
	local link = id and ConfigUI.ItemLink(id)
	if not link then return false end
	if HandleModifiedItemClick then return HandleModifiedItemClick(link) end
	if IsShiftKeyDown() and ChatEdit_InsertLink then return ChatEdit_InsertLink(link) end
	return false
end

-- The line being dragged follows the cursor as a shadow (icon and name);
-- the list scrolls near its edges.
local AUTOSCROLL_EDGE, AUTOSCROLL_SPEED = 24, 260
function ConfigUI.DragGhost()
	if ConfigUI.ghost then return ConfigUI.ghost end
	local g = CreateFrame("Frame", nil, UIParent)
	g:SetFrameStrata("TOOLTIP")
	g:SetSize(260, ITEM_ROW_H)
	g.bg = g:CreateTexture(nil, "BACKGROUND")
	g.bg:SetAllPoints()
	g.bg:SetColorTexture(0, 0, 0, 0.75)
	g.icon = g:CreateTexture(nil, "ARTWORK")
	g.icon:SetSize(22, 22)
	g.icon:SetPoint("LEFT", 4, 0)
	g.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	g.text = W.Text(g, "GameFontNormal")
	g.text:SetPoint("LEFT", g.icon, "RIGHT", 6, 0)
	g.text:SetPoint("RIGHT", -6, 0)
	g.text:SetJustifyH("LEFT")
	if g.text.SetWordWrap then g.text:SetWordWrap(false) end
	g:Hide()
	g:SetScript("OnUpdate", function(self, elapsed)
		local x, y = GetCursorPosition()
		local scale = UIParent:GetEffectiveScale()
		self:ClearAllPoints()
		self:SetPoint("LEFT", UIParent, "BOTTOMLEFT", x / scale + 14, y / scale)
		local f = ConfigUI.frame
		local s = f and f.scroll
		if not s then return end
		local top, bottom = s:GetTop(), s:GetBottom()
		local cy = y / (s:GetEffectiveScale() or 1)
		if not (top and bottom) then return end
		local current, range = s:GetVerticalScroll() or 0, s:GetVerticalScrollRange() or 0
		if cy > top - AUTOSCROLL_EDGE and cy < top + AUTOSCROLL_EDGE * 2 and current > 0 then
			s:SetVerticalScroll(math.max(0, current - AUTOSCROLL_SPEED * (elapsed or 0)))
		elseif cy < bottom + AUTOSCROLL_EDGE and cy > bottom - AUTOSCROLL_EDGE * 2 and current < range then
			s:SetVerticalScroll(math.min(range, current + AUTOSCROLL_SPEED * (elapsed or 0)))
		end
	end)
	ConfigUI.ghost = g
	return g
end

-- The marks of a line, two pills before its count: "Light" (e.light) and, on
-- its left, "Manual" (e.manual), each a thin border and its text in its own
-- color, no background. Not marked: pale, under the mouse only. Each keeps
-- its place; the name and the stats stop before them, whatever the font.
local PILL_GAP = 4
function ConfigUI.DrawPills(row)
	local hover, room = row.highlight:IsShown(), 0
	for _, pill in ipairs({ row.lightPill, row.manualPill }) do
		local on = row[pill.field] == true
		pill:SetShown(on or hover)
		pill:SetAlpha((on and 1 or 0.45) * (row.off and 0.5 or 1))
		if on or hover then
			room = row.lightPill:GetWidth() + (pill == row.manualPill and PILL_GAP + pill:GetWidth() or 0) + 6
		end
	end
	row.name:SetPoint("RIGHT", row, "RIGHT", -NAME_RIGHT - room, 0)
	row.info:SetPoint("RIGHT", row, "RIGHT", -NAME_RIGHT - room, 0)
end

-- field: the entry's ("light", "manual"); about: the mark's tooltip, under
-- title; mark: what a click does when not marked
local function CreatePill(row, field, label, rgb, title, about, mark)
	local pill = CreateFrame("Button", nil, row, "BackdropTemplate")
	pill.field = field
	W.PixelBorder(pill, rgb[1], rgb[2], rgb[3], 1)
	pill.text = W.Text(pill, "GameFontHighlightSmall", label)
	pill.text:SetPoint("CENTER")
	pill.text:SetTextColor(rgb[1], rgb[2], rgb[3])
	pill:SetSize(W.TextWidth(pill.text) + 12, 20) -- as tall as - and +
	pill:SetFrameLevel((tonumber(row.hover:GetFrameLevel()) or 1) + 2) -- over the line's own mouse area
	pill:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	pill:SetScript("OnClick", function(_, button)
		GameTooltip:Hide()
		if button == "RightButton" then return W.OpenMenu(row, ItemMenu) end
		if ConfigUI.DropCursorItem() then return end
		local p = Selected()
		local e = p and row.index and p.items[row.index]
		if not e then return end
		e[field] = not e[field] or nil
		row[field] = e[field]
		ConfigUI.DrawPills(row)
		if field == "manual" and e.manual then ConfigUI.ManualTip(p, e.id) end
		ns.Presets.Changed()
	end)
	pill:SetScript("OnReceiveDrag", function() ConfigUI.DropCursorItem() end)
	pill:SetScript("OnEnter", function(self)
		W.TipOpen(self)
		GameTooltip:SetText(title)
		GameTooltip:AddLine(about, 1, 1, 1, true)
		GameTooltip:AddLine(row[field] and L["Click: unmark it"] or mark, 0.4, 0.87, 0.4)
		W.TipShow()
	end)
	pill:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return pill
end

local function CreateItemRow(parent, i)
	local row = CreateFrame("Frame", nil, parent)
	row:SetSize(parent:GetWidth() or 470, ITEM_ROW_H)
	row:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -(i - 1) * ITEM_ROW_H)
	-- shown while the mouse is anywhere on the line (ConfigUI.HighlightRows)
	row.highlight = row:CreateTexture(nil, "BACKGROUND")
	row.highlight:SetAllPoints()
	row.highlight:SetColorTexture(1, 1, 1, 0.07)
	row.highlight:Hide()
	row.hover = CreateFrame("Frame", nil, row)
	row.hover:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
	row.hover:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -NAME_RIGHT, 0)
	row.hover:EnableMouse(true)
	row.hover:SetScript("OnEnter", function(self)
		local d = self:GetParent().id
		if d and not ConfigUI.itemDrag then
			local lines = {}
			for _, l in ipairs(self:GetParent().stackLines or {}) do lines[#lines + 1] = l end
			lines[#lines + 1] = { L["Right-click: options. Drag: reorder."], 0.6, 0.6, 0.6 }
			W.ItemTooltip(self, d, lines)
		end
	end)
	row.hover:SetScript("OnLeave", function() GameTooltip:Hide() end)
	-- drag the line to move it in the list; its shadow follows the cursor
	row.hover:RegisterForDrag("LeftButton")
	row.hover:SetScript("OnDragStart", function(self)
		local r = self:GetParent()
		if not r.index then return end
		GameTooltip:Hide()
		ConfigUI.itemDrag = r.index
		r:SetAlpha(0.4)
		local g = ConfigUI.DragGhost()
		g.icon:SetTexture(r.icon:GetTexture())
		g.text:SetText(r.name:GetText())
		g:Show()
	end)
	row.hover:SetScript("OnDragStop", function(self)
		local from = ConfigUI.itemDrag
		ConfigUI.itemDrag = nil
		self:GetParent():SetAlpha(1)
		ConfigUI.DragGhost():Hide()
		ConfigUI.frame.itemDropLine:Hide()
		local target = ConfigUI.ItemRowUnderMouse()
		local p = Selected()
		if p and from and target and target.index and target.index ~= from then
			ns.Presets.MoveItem(p, from, target.index)
		end
	end)
	row.hover:SetScript("OnReceiveDrag", function() ConfigUI.DropCursorItem() end)
	row.hover:SetScript("OnMouseDown", function() ConfigUI.DropCursorItem() end)
	row.hover:SetScript("OnMouseUp", function(self, button)
		local r = self:GetParent()
		if not r.index then return end
		if button == "RightButton" then
			GameTooltip:Hide()
			W.OpenMenu(r, ItemMenu)
		elseif button == "LeftButton" and IsModifiedClick and IsModifiedClick() then
			-- the game's modified clicks on an item: Shift links it in chat,
			-- Ctrl shows it in the dressing room
			ConfigUI.ModifiedItemClick(r.id)
		end
	end)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(24, 24)
	row.icon:SetPoint("LEFT", 2, 0)
	row.name = W.Text(row, "GameFontHighlight")
	row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 6, 0)
	row.name:SetPoint("RIGHT", row, "RIGHT", -NAME_RIGHT, 0)
	row.name:SetJustifyH("LEFT")
	if row.name.SetWordWrap then row.name:SetWordWrap(false) end
	row.lightPill = CreatePill(row, "light", L["Light"], ns.Presets.LIGHT_RGB, L["Light"],
		L["Part of the light mode: for the trash or the first tries, the tracker's header, a key or /prep light limits the rebuff button to the consumables marked Light."],
		L["Click: mark it Light"])
	row.lightPill:SetPoint("RIGHT", row, "RIGHT", -NAME_RIGHT, 0)
	row.manualPill = CreatePill(row, "manual", L["Manual"], ns.Presets.MANUAL_RGB, L["Manual"], ns.Presets.MANUAL_TEXT,
		L["Click: mark it Manual"])
	row.manualPill:SetPoint("RIGHT", row.lightPill, "LEFT", -PILL_GAP, 0)
	row.info = W.Text(row, "GameFontDisableSmall")
	row.info:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -1)
	row.info:SetPoint("RIGHT", row, "RIGHT", -NAME_RIGHT, 0)
	row.info:SetJustifyH("LEFT")
	if row.info.SetWordWrap then row.info:SetWordWrap(false) end
	row.remove = ns.Skin.Track("close", CreateFrame("Button", nil, row, "UIPanelCloseButton"))
	row.remove:SetSize(22, 22)
	row.remove:SetPoint("RIGHT", row, "RIGHT", 0, 0)
	row.remove:SetScript("OnClick", function(self)
		local p, index = Selected(), self:GetParent().index
		if p and index then ns.Presets.RemoveItem(p, index) end
	end)
	row.plus = StepButton(row, "+", 1)
	row.plus:SetPoint("RIGHT", row, "RIGHT", -28, 0)
	row.want = ns.Skin.Track("editbox", CreateFrame("EditBox", nil, row, "InputBoxTemplate"))
	row.want:SetSize(30, 20)
	row.want:SetPoint("RIGHT", row, "RIGHT", -56, 0)
	row.want:SetJustifyH("CENTER")
	row.want:SetAutoFocus(false)
	row.want:SetNumeric(true)
	row.want:SetMaxLetters(3)
	row.want:SetScript("OnEnterPressed", SaveWant)
	row.want:SetScript("OnEditFocusLost", SaveWant)
	row.want:SetScript("OnEscapePressed", function(self) self:ClearFocus(); ConfigUI.Refresh() end)
	row.want:SetScript("OnEnter", WantTooltip)
	row.want:SetScript("OnLeave", function() GameTooltip:Hide() end)
	row.minus = StepButton(row, "-", -1)
	row.minus:SetPoint("RIGHT", row, "RIGHT", -94, 0)
	return row
end

-------------------------------------------------------------------------------
-- Window
-------------------------------------------------------------------------------
local function ParseItem(text)
	if not text then return nil end
	return tonumber(text:match("item:(%d+)")) or tonumber(text:match("^%s*(%d+)%s*$"))
end

local function AddItemId(id)
	local p = Selected()
	if not (p and id) then return false end
	ns.Catalog.AddCustom(id)
	ns.Presets.AddItem(p, id)
	return true
end

-- An item held on the cursor (picked up from the bags) is added and put back.
local function DropCursorItem()
	if not GetCursorInfo then return false end
	local kind, id = GetCursorInfo()
	if kind ~= "item" or not tonumber(id) then return false end
	ClearCursor()
	return AddItemId(tonumber(id))
end
ConfigUI.DropCursorItem = DropCursorItem

-- Shows the drop zone while an item is on the cursor (a preset selected).
function ConfigUI.UpdateDropZone()
	local f = ConfigUI.frame
	local zone = f and f.dropZone
	if not zone then return end
	local kind, id
	if GetCursorInfo then kind, id = GetCursorInfo() end
	local want = kind == "item" and tonumber(id) ~= nil and Selected() ~= nil
	if want and zone.id ~= id then
		zone.id = id
		local name = ns.Catalog.GameName(id)
		zone.text:SetText(L["Drop to add %s"]:format(name or L["this item"]))
	end
	if want and not zone:IsShown() then zone:Show() elseif not want and zone:IsShown() then zone:Hide(); zone.id = nil end
end

-- The search under the box: a line per consumable found as one types
-- (icon, name, what it would add), the ones already in the preset greyed.
-- It stays while something is typed, the box left (to play meanwhile): it
-- closes with Escape in the box, its cross, an item added, the text cleared,
-- another tab.
local SEARCH_ROWS, SEARCH_ROW_H, SEARCH_W = 10, 22, 320

local function HideSearch()
	local s = ConfigUI.frame and ConfigUI.frame.search
	if s then s:Hide() end
end

local function SearchPick(id)
	local f = ConfigUI.frame
	AddItemId(id)
	f.itemBox:SetText("")
	f.itemBox:ClearFocus()
	HideSearch()
end

local function ClearSearch()
	local f = ConfigUI.frame
	f.itemBox:SetText("")
	f.itemBox:ClearFocus()
	HideSearch()
end

local function SearchFrame(f)
	if f.search then return f.search end
	-- on the Presets tab: gone with it
	local s = CreateFrame("Frame", nil, f.itemBox:GetParent(), "BackdropTemplate")
	f.search = s
	s:SetFrameStrata("DIALOG")
	s:SetWidth(SEARCH_W)
	s:SetPoint("TOPRIGHT", f.itemAdd, "BOTTOMRIGHT", 0, -2)
	if s.SetBackdrop then
		s:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
		s:SetBackdropColor(0.05, 0.05, 0.05, 0.95)
		s:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
	end
	-- its cross: closes it, the text cleared
	s.close = ns.Skin.Track("close", CreateFrame("Button", nil, s, "UIPanelCloseButton"))
	s.close:SetSize(20, 20)
	s.close:SetPoint("TOPRIGHT", s, "TOPRIGHT", 0, 0)
	s.close:SetScript("OnClick", ClearSearch)
	s.rows = {}
	for i = 1, SEARCH_ROWS do
		local row = CreateFrame("Button", nil, s)
		row:SetHeight(SEARCH_ROW_H)
		row:SetPoint("TOPLEFT", s, "TOPLEFT", 5, -5 - (i - 1) * SEARCH_ROW_H)
		row:SetPoint("RIGHT", s, "RIGHT", i == 1 and -22 or -5, 0)
		row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
		row.icon = row:CreateTexture(nil, "ARTWORK")
		row.icon:SetSize(18, 18)
		row.icon:SetPoint("LEFT", 2, 0)
		row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		row.text = W.Text(row, "GameFontHighlight", "")
		row.text:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
		row.text:SetPoint("RIGHT", row, "RIGHT", -2, 0)
		row.text:SetJustifyH("LEFT")
		if row.text.SetWordWrap then row.text:SetWordWrap(false) end
		row:SetScript("OnClick", function(self) if self.id and not self.inPreset then SearchPick(self.id) end end)
		row:SetScript("OnEnter", function(self)
			if not self.id then return end
			W.TipOpen(self)
			if GameTooltip.SetItemByID then GameTooltip:SetItemByID(self.id) end
			W.TipShow()
		end)
		row:SetScript("OnLeave", function() GameTooltip:Hide() end)
		s.rows[i] = row
	end
	ns.Skin.Track("frame", s)
	s:Hide()
	return s
end

-- What is typed: a number is an item ID (Enter adds it); words search.
function ConfigUI.UpdateSearch()
	local f = ConfigUI.frame
	local p = Selected()
	local text = f.itemBox:GetText() or ""
	if not p or tonumber(text) or not f.itemBox:IsVisible() then return HideSearch() end
	local found = ns.Catalog.Search(text, SEARCH_ROWS)
	f.searchFound = found
	if #found == 0 then return HideSearch() end
	local s = SearchFrame(f)
	local ids, raid = ns.Stacking.PresetIds(p), ns.Stacking.GroupRaid()
	for i, row in ipairs(s.rows) do
		local c = found[i]
		if c then
			local inPreset = InPreset(p, c.id) ~= nil
			local extra = inPreset and W.Color(GREY, L["in this preset"]) or ConfigUI.GainText(ids, c.id, raid)
			row.id, row.inPreset = c.id, inPreset
			row.icon:SetTexture(ns.Catalog.Icon(c.id))
			row.icon:SetDesaturated(inPreset)
			local name = ns.Catalog.Name(c.id)
			row.text:SetText((inPreset and W.Color(GREY, name) or name) .. (extra ~= "" and ("  " .. extra) or ""))
			row:Show()
		else
			row.id = nil
			row:Hide()
		end
	end
	s:SetHeight(10 + math.min(#found, SEARCH_ROWS) * SEARCH_ROW_H)
	s:Show()
end

local function AddTyped()
	local f = ConfigUI.frame
	if DropCursorItem() then return end
	local text = f.itemBox:GetText() or ""
	local id = ParseItem(text)
	-- words: the first one found not already in the preset
	if not tonumber(text) and not text:find("item:", 1, true) then
		local p = Selected()
		for _, c in ipairs(f.searchFound or {}) do
			if p and not InPreset(p, c.id) then return SearchPick(c.id) end
		end
		if #(f.searchFound or {}) > 0 then return end
	end
	if not id then return ns.Print(L["type a name or an item ID, or drag an item from your bags onto the window"]) end
	AddItemId(id)
	f.itemBox:SetText("")
	f.itemBox:ClearFocus()
	HideSearch()
end

-- Header band under the title bar, with a line under it: the window's
-- title area for the current tab.
local function CreateHeader(f)
	if f.TopTileStreaks then f.TopTileStreaks:Hide() end
	local h = CreateFrame("Frame", nil, f)
	h:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -22)
	h:SetPoint("TOPRIGHT", f, "TOPRIGHT", -4, -22)
	h:SetHeight(HEADER_H)
	h.bg = h:CreateTexture(nil, "BACKGROUND", nil, 1)
	h.bg:SetAllPoints()
	h.bg:SetColorTexture(0, 0, 0, 0.35)
	h.line = h:CreateTexture(nil, "ARTWORK")
	h.line:SetHeight(1)
	h.line:SetPoint("BOTTOMLEFT")
	h.line:SetPoint("BOTTOMRIGHT")
	h.line:SetColorTexture(1, 0.82, 0, 0.35)
	return ns.Skin.Track("band", h)
end

-- Footer band at the bottom of a page, with a line above it.
local function CreateFooter(page)
	local foot = CreateFrame("Frame", nil, page)
	foot:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 4, 4)
	foot:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -4, 4)
	foot:SetHeight(FOOTER_H)
	foot.bg = foot:CreateTexture(nil, "BACKGROUND", nil, 1)
	foot.bg:SetAllPoints()
	foot.bg:SetColorTexture(0, 0, 0, 0.35)
	foot.line = foot:CreateTexture(nil, "ARTWORK")
	foot.line:SetHeight(1)
	foot.line:SetPoint("TOPLEFT")
	foot.line:SetPoint("TOPRIGHT")
	foot.line:SetColorTexture(1, 0.82, 0, 0.35)
	return ns.Skin.Track("band", foot)
end

local BODY_TOP = -(22 + HEADER_H + 8)
local BODY_BOTTOM = 4 + FOOTER_H + 6
ConfigUI.BODY_TOP = BODY_TOP

function ConfigUI.Create()
	if ConfigUI.frame then return ConfigUI.frame end
	local f = W.TipWindow(CreateFrame("Frame", "ShConsumsConfig", UIParent, "ButtonFrameTemplate"), "near")
	ConfigUI.frame = f
	if ButtonFrameTemplate_HidePortrait then ButtonFrameTemplate_HidePortrait(f) end
	if ButtonFrameTemplate_HideButtonBar then ButtonFrameTemplate_HideButtonBar(f) end
	if f.Inset then f.Inset:Hide() end
	f:SetSize(WIDTH, ns.settings.configHeight or HEIGHT)
	f:SetPoint("CENTER")
	-- the same layer as the game's windows: clicking one of them brings it
	-- above, clicking this one brings it back (SetToplevel); higher over the
	-- tracker beside the auction house (TrackerUI.SyncStrata)
	f:SetFrameStrata("MEDIUM")
	f:SetToplevel(true)
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	-- the previews' drawer widens as far as the screen lets it: from where it is dropped
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		ConfigUI.RefreshPreviews()
		if ConfigUI.DrawRaidPreview then ConfigUI.DrawRaidPreview() end
	end)
	if f.SetTitle then f:SetTitle(ns.DISPLAY_NAME) end
	-- the title bar, on the left: the addon's icon, its name, its version
	-- (on a frame raised over the classic look's title bar, RaiseSlider)
	local titleText = (f.TitleContainer and f.TitleContainer.TitleText) or f.TitleText
	f.titleBar = CreateFrame("Frame", nil, f)
	f.titleBar:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	f.titleBar:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", 0, -22)
	f.titleBar:EnableMouse(false)
	f.titleIcon = f.titleBar:CreateTexture(nil, "OVERLAY")
	f.titleIcon:SetSize(16, 16)
	f.titleIcon:SetTexture(ns.ICON)
	f.titleIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	f.titleIcon:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -3)
	if titleText then
		titleText:ClearAllPoints()
		titleText:SetPoint("LEFT", f.titleIcon, "RIGHT", 5, 0)
		if titleText.SetWidth then titleText:SetWidth(0) end
		titleText:SetJustifyH("LEFT")
	end
	-- testers say which one they have
	f.version = W.Text(f.titleBar, "GameFontDisableSmall", "v" .. ns.VERSION)
	f.version:SetPoint("LEFT", titleText or f.titleIcon, "RIGHT", 6, 0)
	-- a click on the title (icon, name, version): the version panel; lit
	-- under the mouse and while open
	local vb = CreateFrame("Button", nil, f.titleBar)
	f.versionBtn = vb
	vb:SetPoint("TOPLEFT", f.titleIcon, "TOPLEFT", -3, 2)
	vb:SetPoint("BOTTOMRIGHT", f.version, "BOTTOMRIGHT", 3, -4)
	function vb:Light()
		local lit = (self.over or (f.about and f.about:IsShown())) and true or false
		if lit == self.lit then return end
		self.lit = lit
		if lit then
			-- the name's own color (the skin's may differ), for after
			if titleText then self.titleColor = { titleText:GetTextColor() }; titleText:SetTextColor(1, 1, 1) end
			f.version:SetTextColor(1, 1, 1)
		else
			if titleText and self.titleColor then titleText:SetTextColor(unpack(self.titleColor)) end
			f.version:SetTextColor(0.5, 0.5, 0.5)
		end
	end
	vb:Light()
	-- it takes the mouse: the window still drags from there
	vb:RegisterForDrag("LeftButton")
	vb:SetScript("OnDragStart", function() f:StartMoving() end)
	vb:SetScript("OnDragStop", function() f:StopMovingOrSizing() end)
	vb:SetScript("OnEnter", function(self)
		self.over = true
		self:Light()
	end)
	vb:SetScript("OnLeave", function(self)
		self.over = nil
		self:Light()
	end)
	vb:SetScript("OnClick", function() ConfigUI.ToggleAbout() end)
	-- the window's size, for tired eyes: in the title bar, left of the close
	-- button, within narrow bounds (the window must still fit the screen)
	f:SetScale(ns.settings.configScale or 1)
	local function ApplyScale(v)
		if math.abs(v - 1) < 0.001 then ns.settings.configScale = nil else ns.settings.configScale = v end
		f:SetScale(v)
		-- measured at once, and again once drawn at that scale
		local function Fit() W.FitBorders(); ConfigUI.FitFooter(f); ns.OrderUI.Layout() end
		Fit()
		if C_Timer and C_Timer.After then C_Timer.After(0, Fit) end
	end
	-- dragged: the window resized on release only (resized under the cursor,
	-- it would move the slider, which would move the window...); the
	-- buttons at once
	local dragging, pending
	f.sizeSlider = W.Slider(f, 180, 0.8, 1.3, 0.05, function() return ns.settings.configScale or 1 end, function(v)
		if dragging then pending = v else ApplyScale(v) end
	end, function(v) return string.format("%d%%", math.floor(v * 100 + 0.5)) end)
	f.sizeSlider.slider:HookScript("OnMouseDown", function() dragging, pending = true, nil end)
	f.sizeSlider.slider:HookScript("OnMouseUp", function()
		dragging = false
		if pending then ApplyScale(pending); pending = nil end
	end)
	if f.CloseButton then f.sizeSlider:SetPoint("RIGHT", f.CloseButton, "LEFT", -8, 0)
	else f.sizeSlider:SetPoint("TOPRIGHT", f, "TOPRIGHT", -28, -2) end
	f.sizeSlider:Refresh()
	f.sizeSlider.slider:SetScript("OnEnter", function(self)
		W.TipOpen(self)
		GameTooltip:SetText(L["Window scale"])
		GameTooltip:AddLine(L["This window only; the tracker has its own scale (Settings)."], 1, 1, 1, true)
		W.TipShow()
	end)
	f.sizeSlider.slider:SetScript("OnLeave", function() GameTooltip:Hide() end)
	table.insert(UISpecialFrames, "ShConsumsConfig")
	-- the close button hides the window itself: the game's way (its panel
	-- manager) is refused to an addon in combat, and the window stayed open
	-- (BugSack does the same)
	if f.CloseButton then
		if f.CloseButton.UnregisterAllEvents then f.CloseButton:UnregisterAllEvents() end
		f.CloseButton:SetScript("OnClick", function() f:Hide() end)
	end
	f:Hide()
	-- the classic look's border and title bar are frames drawn high: the
	-- slider above them (and above the skin's, which may change them)
	local function RaiseSlider()
		local level = tonumber(f:GetFrameLevel()) or 1
		for _, part in ipairs({ f.NineSlice, f.TitleContainer, f.CloseButton, f.Bg, f.TopTileStreaks }) do
			if type(part) == "table" and part.GetFrameLevel then level = math.max(level, tonumber(part:GetFrameLevel()) or 0) end
		end
		f.titleBar:SetFrameLevel(level + 1)
		f.versionBtn:SetFrameLevel(level + 2)
		local holder = f.sizeSlider
		holder:SetFrameLevel(level + 2)
		for _, child in ipairs({ holder.slider, holder.minus, holder.plus }) do child:SetFrameLevel(level + 3) end
	end
	RaiseSlider()
	f:SetScript("OnShow", function() RaiseSlider(); ConfigUI.Refresh(); ConfigUI.SettingsShownChanged(); ConfigUI.MaybeBeta(); ConfigUI.MaybeTips(); ConfigUI.ManualTipSoon(); ns.TrackerUI.SyncStrata() end)
	f:SetScript("OnHide", function() ConfigUI.HideAbout(); ConfigUI.SettingsShownChanged(); ns.TrackerUI.SyncStrata() end)
	f.header = CreateHeader(f)

	-- pages, switched by the tabs under the window
	local page = CreateFrame("Frame", nil, f)
	page:SetAllPoints(f)
	f.presetsPage = page
	f.raidPage = ConfigUI.CreateRaidPage(f)
	f.settingsPage = ConfigUI.CreateSettingsPage(f)
	f.pages = { f.presetsPage, f.raidPage, f.settingsPage }
	f.tabs = {}
	for i, label in ipairs({ L["Presets"], L["Raid buffs"], L["Settings"] }) do
		local ok, tab = pcall(CreateFrame, "Button", "ShConsumsConfigTab" .. i, f, "PanelTabButtonTemplate")
		if not ok then tab = CreateFrame("Button", "ShConsumsConfigTab" .. i, f, "UIPanelButtonTemplate"); tab:SetSize(100, 24) end
		tab:SetText(label)
		tab:SetID(i)
		if i == 1 then tab:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 12, 2)
		else tab:SetPoint("LEFT", f.tabs[i - 1], "RIGHT", -14, 0) end
		if PanelTemplates_TabResize then pcall(PanelTemplates_TabResize, tab, 0) end
		tab:SetScript("OnClick", function() ConfigUI.SelectPage(i) end)
		f.tabs[i] = tab
	end
	f.Tabs = f.tabs
	if PanelTemplates_SetNumTabs then pcall(PanelTemplates_SetNumTabs, f, #f.tabs) end

	-- header: a card of the selected preset. Its icon (click: choose), its
	-- name (click: the presets menu), how it activates (Auto / Off /
	-- Forced), its state and its activation conditions (click: edit).
	f.presetIcon = CreateFrame("Button", nil, page, "BackdropTemplate")
	f.presetIcon:SetSize(40, 40)
	f.presetIcon:SetPoint("LEFT", f.header, "LEFT", 9, 0)
	W.PixelBorder(f.presetIcon, 0, 0, 0, 1)
	f.presetIcon.icon = f.presetIcon:CreateTexture(nil, "ARTWORK")
	f.presetIcon.icon:SetPoint("TOPLEFT", 1, -1)
	f.presetIcon.icon:SetPoint("BOTTOMRIGHT", -1, 1)
	f.presetIcon.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	f.presetIcon:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	f.presetIcon:SetScript("OnClick", function(self) W.OpenMenu(self, IconMenu) end)
	f.presetIcon:SetScript("OnEnter", function(self)
		W.TipOpen(self)
		GameTooltip:SetText(L["Click: choose the icon"])
		W.TipShow()
	end)
	f.presetIcon:SetScript("OnLeave", function() GameTooltip:Hide() end)
	-- no preset: the class's icon in its place
	f.classIcon = page:CreateTexture(nil, "ARTWORK")
	f.classIcon:SetSize(40, 40)
	f.classIcon:SetPoint("CENTER", f.presetIcon, "CENTER")

	-- how it activates: one control for the automatic flag and the forcing
	f.mode = W.Segmented(page, {
		{ key = "auto", label = L["Auto"], color = { 0.4, 0.87, 0.4 },
			tooltip = { L["Auto"], L["Activates by itself where its conditions match."] } },
		{ key = "off", label = L["Never"], color = { 1, 1, 1 },
			tooltip = { L["Never"], L["Never activates by itself. It can still be forced by hand: Always, or /prep force."] } },
		{ key = "forced", label = L["Always"], color = { 1, 0.6, 0.2 },
			tooltip = { L["Always"], L["Used everywhere, whatever the conditions, until you pick Auto or Never."] } },
	}, 174, 22, function(key) ConfigUI.SetMode(key) end)

	-- row 1: the presets (dropdown), its state, the link button; row 2: its
	-- activation (dropdown), the modes beside it
	-- the preset in the chat: a link others with the addon import (Link.lua)
	f.linkBtn = CreateFrame("Button", nil, page)
	f.linkBtn:SetSize(22, 22)
	f.linkBtn:SetPoint("TOPRIGHT", f.header, "TOPRIGHT", -10, -6)
	f.mode:SetPoint("TOPRIGHT", f.linkBtn, "BOTTOMRIGHT", 0, -3)
	f.linkBtn:SetNormalTexture("Interface\\Buttons\\UI-LinkProfession-Up")
	f.linkBtn:SetPushedTexture("Interface\\Buttons\\UI-LinkProfession-Down")
	f.linkBtn:SetHighlightTexture("Interface\\Buttons\\UI-LinkProfession-Highlight", "ADD")
	-- the icon drawn larger than the button (its file has a wide margin):
	-- the button keeps its size in the row
	for _, t in ipairs({ f.linkBtn:GetNormalTexture(), f.linkBtn:GetPushedTexture(), f.linkBtn:GetHighlightTexture() }) do
		if t then
			t:ClearAllPoints()
			t:SetPoint("TOPLEFT", f.linkBtn, "TOPLEFT", -6, 6)
			t:SetPoint("BOTTOMRIGHT", f.linkBtn, "BOTTOMRIGHT", 6, -6)
		end
	end
	f.linkBtn:SetScript("OnClick", function() local p = Selected(); if p then ns.Link.Insert(p) end end)
	f.linkBtn:SetScript("OnEnter", function(self)
		ns.Link.RememberFocus() -- the chat box being typed in, before the click takes its focus
		W.TipOpen(self)
		GameTooltip:SetText(L["Link in chat"])
		GameTooltip:AddLine(L["Those with the addon click it to import the preset, while you are online."], 1, 1, 1, true)
		W.TipShow()
	end)
	f.linkBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
	f.presetBtn = W.DropButton(page, 200, PresetsMenu)
	f.presetBtn:SetHeight(22)
	f.presetBtn:SetPoint("TOPLEFT", f.presetIcon, "TOPRIGHT", 8, 3)
	if f.presetBtn.label.SetFontObject then f.presetBtn.label:SetFontObject("GameFontNormalLarge") end
	f.hTitle = f.presetBtn.label
	-- its state on the right, its conditions (click: edit) under the name
	f.statePill = CreateFrame("Frame", nil, page, "BackdropTemplate")
	f.statePill:SetHeight(18)
	f.statePill:SetPoint("RIGHT", f.linkBtn, "LEFT", -6, 0)
	f.presetBtn:SetPoint("RIGHT", f.statePill, "LEFT", -6, 0)
	if f.statePill.SetBackdrop then f.statePill:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" }) end
	f.statePill.text = W.Text(f.statePill, "GameFontHighlightSmall")
	f.statePill.text:SetPoint("CENTER")
	f.activation = W.DropButton(page, 200, ActivationMenu)
	f.activation:SetHeight(22)
	f.activation:SetPoint("TOPLEFT", f.presetBtn, "BOTTOMLEFT", 0, -3)
	f.activation:SetPoint("RIGHT", f.mode, "LEFT", -8, 0)
	-- not set yet (a new preset): its border pulses until a choice
	f.activation:HookScript("OnUpdate", function(self)
		if not self.pulse or not self.SetBackdropBorderColor then return end
		local a = 0.55 + 0.45 * math.sin(GetTime() * 4)
		self:SetBackdropBorderColor(1, 0.6, 0.2, a)
	end)
	f.activation:HookScript("OnEnter", function(self)
		W.TipOpen(self)
		GameTooltip:SetText(L["Activation"])
		GameTooltip:AddLine(L["Where it activates by itself, with Auto: group, instance, raid size, places. The first preset in the list that matches wins."], 1, 1, 1, true)
		W.TipShow()
	end)
	f.activation:HookScript("OnLeave", function() GameTooltip:Hide() end)
	-- no preset while other characters have some: their presets, from
	-- the header in two clicks
	f.prepFor = W.Button(page, PREPARE_ICON .. L["Prepare for"], 124, 22)
	f.prepFor:SetPoint("TOPRIGHT", f.header, "TOPRIGHT", -10, -6)
	f.prepFor:SetScript("OnClick", function(self)
		W.OpenMenu(self, function(_, root) ConfigUI.PrepareForMenu(root, true) end)
	end)
	f.prepFor:SetScript("OnEnter", function(self)
		W.TipOpen(self)
		GameTooltip:SetText(L["Prepare for another character"])
		GameTooltip:AddLine(L["One of their presets: the tracker lists what they need and where to find it, this character's bags included."], 1, 1, 1, true)
		W.TipShow()
	end)
	f.prepFor:SetScript("OnLeave", function() GameTooltip:Hide() end)
	f.noneSub = W.Text(page, "GameFontDisableSmall")
	f.noneSub:SetPoint("TOPLEFT", f.presetBtn, "BOTTOMLEFT", 2, -6)

	-- no preset yet for the class (a new install): a welcome, and a start
	-- from what WoWSims sets up for the class in one click
	ConfigUI.CreateWelcome(f, page)

	-- body: the consumables in a panel, the title a little inside its edge
	local x, labelX, controlX = 12, 18, 124
	f.itemsTitle = W.Text(page, "GameFontNormal", L["Consumables"])
	f.itemsTitle:SetPoint("TOPLEFT", page, "TOPLEFT", labelX, BODY_TOP - 4)
	-- the preset's effective stats (WoWSims' stacking rules)
	local okInfo, info = pcall(CreateFrame, "Button", nil, page, "UIPanelInfoButton")
	if not okInfo or not info then
		info = CreateFrame("Button", nil, page)
		info:SetSize(16, 16)
		W.Text(info, "GameFontNormalSmall", "(?)"):SetPoint("CENTER")
	end
	f.statsInfo = info
	info:SetPoint("LEFT", f.itemsTitle, "RIGHT", 3, 0)
	info:SetScript("OnEnter", function(self) ConfigUI.StatsTooltip(self) end)
	info:SetScript("OnLeave", function() GameTooltip:Hide() end)
	f.add = W.Button(page, L["Add consumable"], 120)
	f.add:SetPoint("LEFT", f.itemsTitle, "LEFT", controlX - labelX, 0) -- clear of the info button
	f.add:SetScript("OnClick", function(self) W.OpenMenu(self, PickerMenu) end)
	f.itemBox = ns.Skin.Track("editbox", CreateFrame("EditBox", nil, page, "InputBoxTemplate"))
	f.itemBox:SetSize(150, 20)
	-- on the right of the line, Add against the list's right edge (set
	-- once the list exists)
	f.itemBox:SetAutoFocus(false)
	f.itemBox:SetScript("OnEnterPressed", AddTyped)
	f.itemBox:SetScript("OnEscapePressed", ClearSearch)
	f.itemBox:SetScript("OnEnter", function(self)
		if f.search and f.search:IsShown() then return end
		W.TipOpen(self)
		GameTooltip:SetText(L["Search"])
		GameTooltip:AddLine(L["Enter: add the first one found. An item dragged from your bags onto the window is added too."], 1, 1, 1, true)
		W.TipShow()
	end)
	f.itemBox:SetScript("OnLeave", function() GameTooltip:Hide() end)
	-- "Item ID" inside while empty
	f.itemHint = W.Text(f.itemBox, "GameFontDisableSmall", L["Search or item ID"])
	f.itemHint:SetPoint("LEFT", f.itemBox, "LEFT", 2, 0)
	local function hint(self) f.itemHint:SetShown(self:GetText() == "" and not self:HasFocus()) end
	f.itemBox:SetScript("OnTextChanged", function(self) hint(self); ConfigUI.UpdateSearch() end)
	f.itemBox:SetScript("OnEditFocusGained", function(self) hint(self); ConfigUI.UpdateSearch() end)
	-- the list stays: the box left to play meanwhile
	f.itemBox:SetScript("OnEditFocusLost", function(self) hint(self) end)
	f.itemBox:SetScript("OnReceiveDrag", DropCursorItem)
	f.itemBox:SetScript("OnMouseDown", DropCursorItem)
	f.itemAdd = W.Button(page, L["Add"], 44)
	f.itemBox:SetPoint("RIGHT", f.itemAdd, "LEFT", -4, 0)
	f.itemAdd:SetScript("OnClick", AddTyped)

	f.itemsPanel = W.Panel(page)
	f.itemsPanel:SetPoint("TOPLEFT", page, "TOPLEFT", x, BODY_TOP - 26)
	-- a new preset that does not turn on here: where it does, over the list
	-- (which goes down by its height while it shows)
	f.hereNote = W.Text(page, "GameFontNormalSmall")
	f.hereNote:SetPoint("TOPLEFT", page, "TOPLEFT", labelX, BODY_TOP - 26)
	f.hereNote:SetPoint("RIGHT", page, "RIGHT", -labelX, 0)
	f.hereNote:SetJustifyH("LEFT")
	f.hereNote:SetTextColor(1, 0.6, 0.2)
	f.hereNote:Hide()
	f.itemsPanel:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -12, BODY_BOTTOM)
	-- level with Add consumable (centred on the title, 16 above the list)
	f.itemAdd:SetPoint("RIGHT", f.itemsPanel, "TOPRIGHT", 0, 16)
	f.scroll = ns.Skin.Track("scroll", CreateFrame("ScrollFrame", nil, f.itemsPanel, "UIPanelScrollFrameTemplate"))
	f.scroll:SetPoint("TOPLEFT", f.itemsPanel, "TOPLEFT", 6, -6)
	f.scroll:SetPoint("BOTTOMRIGHT", f.itemsPanel, "BOTTOMRIGHT", -28, 6)
	W.SmoothScroll(f.scroll, ITEM_ROW_H * 1.5)
	W.ScrollTrack(f.scroll)
	f.content = CreateFrame("Frame", nil, f.scroll)
	f.content:SetSize(WIDTH - x - 12 - 36, ITEM_ROW_H)
	f.scroll:SetScrollChild(f.content)
	-- the line under the mouse is highlighted, whichever of its parts the
	-- mouse is on (checkbox, name, count, buttons)
	f.content:SetScript("OnUpdate", function() ConfigUI.HighlightRows() end)
	f.itemDropLine = f.content:CreateTexture(nil, "OVERLAY")
	f.itemDropLine:SetHeight(2)
	f.itemDropLine:SetColorTexture(1, 0.82, 0, 1)
	f.itemDropLine:Hide()
	-- dropping an item from the bags anywhere on the list adds it
	f.drop = CreateFrame("Button", nil, f.itemsPanel)
	f.drop:SetAllPoints(f.scroll)
	f.drop:SetFrameLevel(math.max(0, (tonumber(f.scroll:GetFrameLevel()) or 1) - 1))
	f.drop:SetScript("OnReceiveDrag", DropCursorItem)
	f.drop:SetScript("OnClick", DropCursorItem)
	f.empty = W.Text(f.content, "GameFontDisable", L["No consumable yet: Add consumable, or drop an item here."])
	f.empty:SetPoint("TOPLEFT", 4, -6)

	-- an item on the cursor: the whole consumables area becomes a drop zone,
	-- the way to add any item (a trinket...) without a hint taking room
	local zone = CreateFrame("Button", nil, page)
	zone:SetPoint("TOPLEFT", f.itemsTitle, "TOPLEFT", -(labelX - x), 8)
	zone:SetPoint("BOTTOMRIGHT", f.itemsPanel, "BOTTOMRIGHT", 0, 0)
	zone:SetFrameLevel((tonumber(page:GetFrameLevel()) or 1) + 60)
	local fill = zone:CreateTexture(nil, "BACKGROUND")
	fill:SetAllPoints()
	fill:SetColorTexture(0.05, 0.05, 0.05, 0.82)
	local edge = zone:CreateTexture(nil, "BORDER")
	edge:SetPoint("TOPLEFT", 2, -2)
	edge:SetPoint("BOTTOMRIGHT", -2, 2)
	edge:SetColorTexture(1, 0.82, 0, 0.10)
	zone.text = W.Text(zone, "GameFontNormalLarge", "")
	zone.text:SetPoint("CENTER")
	zone:SetScript("OnReceiveDrag", DropCursorItem)
	zone:SetScript("OnMouseDown", DropCursorItem)
	zone:Hide()
	f.dropZone = zone
	local watch = CreateFrame("Frame", nil, page)
	watch:SetScript("OnUpdate", function() ConfigUI.UpdateDropZone() end)

	-- footer: what the selected preset costs (the shopping itself: Prepare,
	-- in the tracker)
	f.footer = CreateFooter(page)
	f.cost = CreateFrame("Frame", nil, f.footer)
	f.cost:SetHeight(20)
	f.cost:SetPoint("LEFT", f.footer, "LEFT", 10, 0)
	f.cost:EnableMouse(true)
	-- no title: per buff, per death, per hour with coins says it is a cost
	f.cost.text = FooterFont(W.Text(f.cost, "GameFontHighlightSmall", ""))
	f.cost.text:SetPoint("LEFT")
	if f.cost.text.SetJustifyH then f.cost.text:SetJustifyH("LEFT") end
	if f.cost.text.SetWordWrap then f.cost.text:SetWordWrap(false) end
	f.cost:SetScript("OnEnter", function(self) ConfigUI.CostTooltip(self) end)
	f.cost:SetScript("OnLeave", function() GameTooltip:Hide() end)
	-- after the costs: the bag room taking all of them asks (its own tooltip)
	f.bags = CreateFrame("Frame", nil, f.footer)
	f.bags:SetHeight(20)
	f.bags:SetPoint("LEFT", f.cost.text, "RIGHT", 18, 0)
	f.bags:SetFrameLevel(f.cost:GetFrameLevel() + 2)
	f.bags:EnableMouse(true)
	f.bags.text = FooterFont(W.Text(f.bags, "GameFontHighlightSmall", ""))
	f.bags.text:SetPoint("LEFT")
	f.bags:SetScript("OnEnter", function(self) ConfigUI.BagsTooltip(self) end)
	f.bags:SetScript("OnLeave", function() GameTooltip:Hide() end)
	-- the bank not seen yet on this character: its stock is not counted
	f.bankSeen = W.Text(f.footer, "GameFontDisableSmall")
	f.footHint = W.Text(f.footer, "GameFontDisableSmall", L["Open this window any time with /prep, or a click on the tracker's title."])
	f.footHint:SetPoint("LEFT", f.footer, "LEFT", 10, 0)
	-- Prepare: the tracker lists what to get for this preset (a bag beside
	-- the word)
	f.shopOpen = W.Button(f.footer, PREPARE_ICON .. L["Prepare"], 132, 22)
	f.shopOpen:SetPoint("RIGHT", f.footer, "RIGHT", -24, 0) -- clear of the resize grip
	f.bankSeen:SetPoint("RIGHT", f.shopOpen, "LEFT", -10, 0)
	f.cost:SetPoint("RIGHT", f.bankSeen, "LEFT", -10, 0)
	f.shopOpen:SetScript("OnEnter", function(self)
		if ns.char.preparing == ConfigUI.selected and not ns.Presets.PreparingFor() then return end -- Stop preparing
		W.TipOpen(self)
		GameTooltip:SetText(L["Prepare"])
		GameTooltip:AddLine(L["The tracker lists this preset's consumables with what is missing and where to find it: bank, mail, your other characters, or to get. Until you stop or enter an instance."], 1, 1, 1, true)
		W.TipShow()
	end)
	f.shopOpen:SetScript("OnLeave", function() GameTooltip:Hide() end)
	f.shopOpen:SetScript("OnClick", function()
		local id = ConfigUI.selected
		if not id then return end
		local mine = ns.char.preparing == id and not ns.Presets.PreparingFor()
		ns.Presets.SetPreparing(not mine and id or nil)
		ConfigUI.Refresh()
	end)

	-- the order of the rebuff button, in a drawer over the list: its button
	f.order = ns.OrderUI.CreateTab(f)

	ConfigUI.CreateResizeGrip(f)
	ns.Skin.Track("shell", f)
	for _, tab in ipairs(f.tabs) do ns.Skin.Track("tab", tab) end
	ConfigUI.SelectPage(1)
	return f
end

-- Vertical resizing from the bottom right corner (the width stays); a
-- right-click on the grip goes back to the default height.
-- The height follows the pointer by hand, not with the game's sizing: that
-- one jumped at the button's press (grew or shrank, more each time) on a
-- window not at 100% (the title bar's size), its pointer read in the
-- screen's scale, the window in its own. Here the pointer is read in the
-- window's scale: no jump, whatever its size.
local MIN_HEIGHT = 440
function ConfigUI.CreateResizeGrip(f)
	local function Scale() return (f.GetEffectiveScale and tonumber(f:GetEffectiveScale())) or 1 end
	local function CursorY()
		local _, y = GetCursorPosition()
		return (tonumber(y) or 0) / Scale()
	end
	-- the screen's height in the window's scale, less a margin; and the
	-- bottom kept on the screen
	local function MaxHeight(top)
		local screen = (tonumber(UIParent:GetHeight()) or 1200) * ((UIParent.GetEffectiveScale and tonumber(UIParent:GetEffectiveScale())) or 1) / Scale()
		local max = screen - 40
		if top then max = math.min(max, top - 4) end
		return math.max(MIN_HEIGHT, max)
	end
	local grip = CreateFrame("Button", nil, f)
	f.grip = grip
	grip:SetSize(16, 16)
	grip:SetPoint("BOTTOMRIGHT", -4, 4)
	grip:SetFrameLevel((tonumber(f:GetFrameLevel()) or 1) + 10)
	grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
	grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
	grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
	grip:RegisterForClicks("RightButtonUp")
	local start -- { y = the pointer, h = the height, top = the top } at the press
	local function Follow()
		if not start then return end
		local h = start.h + (start.y - CursorY())
		h = math.max(MIN_HEIGHT, math.min(MaxHeight(start.top), h))
		if math.abs(h - (tonumber(f:GetHeight()) or 0)) >= 0.5 then f:SetHeight(h) end
	end
	-- held by its top left corner where it is (it was anchored by its centre:
	-- it would grow both ways)
	grip:SetScript("OnMouseDown", function(_, button)
		if button ~= "LeftButton" then return end
		local left, top = f:GetLeft(), f:GetTop()
		if left and top then
			f:ClearAllPoints()
			f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
		end
		start = { y = CursorY(), h = tonumber(f:GetHeight()) or HEIGHT, top = tonumber(top) }
		f.isSizing = true
		grip:SetScript("OnUpdate", Follow)
	end)
	grip:SetScript("OnMouseUp", function()
		if not f.isSizing then return end
		Follow()
		grip:SetScript("OnUpdate", nil)
		start, f.isSizing = nil, false
		f:SetWidth(WIDTH)
		ns.settings.configHeight = math.floor((tonumber(f:GetHeight()) or HEIGHT) + 0.5)
		if ConfigUI.options and ConfigUI.options.drawer then ConfigUI.FitDrawer(ConfigUI.options.drawer) end
		if ConfigUI.raidOptions and ConfigUI.raidOptions.drawer then ConfigUI.FitDrawer(ConfigUI.raidOptions.drawer) end
	end)
	-- hidden while sizing (Escape): stopped where it is
	f:HookScript("OnHide", function()
		if f.isSizing then grip:GetScript("OnMouseUp")(grip, "LeftButton") end
	end)
	grip:SetScript("OnClick", function()
		ns.settings.configHeight = nil
		f:SetHeight(HEIGHT)
		ConfigUI.Refresh()
	end)
	grip:SetScript("OnEnter", function(self)
		W.TipOpen(self)
		GameTooltip:SetText(L["Right-click: default height"])
		W.TipShow()
	end)
	grip:SetScript("OnLeave", function() GameTooltip:Hide() end)
	-- the previews' drawers follow the window's height (or keep theirs)
	f:HookScript("OnSizeChanged", function()
		if ConfigUI.options and ConfigUI.options.drawer then ConfigUI.FitDrawer(ConfigUI.options.drawer) end
		if ConfigUI.raidOptions and ConfigUI.raidOptions.drawer then ConfigUI.FitDrawer(ConfigUI.raidOptions.drawer) end
	end)
end

-- While the Settings tab is open, the tracker and the rebuff button show
-- even when they would hide, so their place and look can be seen.
function ConfigUI.SettingsOpen()
	local f = ConfigUI.frame
	return f and f:IsShown() and ConfigUI.page == PAGE_SETTINGS or false
end

-- The preset shown on the Presets tab, while the window is open (nil else).
function ConfigUI.EditedPreset()
	local f = ConfigUI.frame
	if not (f and f:IsShown() and ConfigUI.page == 1) then return nil end
	return Selected() or nil
end

function ConfigUI.SettingsShownChanged()
	if ConfigUI.settingsWasOpen == ConfigUI.SettingsOpen() then return end
	ConfigUI.settingsWasOpen = ConfigUI.SettingsOpen()
	if ns.TrackerUI then ns.TrackerUI.Refresh() end
	if ns.Rebuff then ns.Rebuff.Place(); ns.Rebuff.Refresh() end
end

function ConfigUI.SelectPage(i)
	local f = ConfigUI.frame
	ConfigUI.page = i
	for j, page in ipairs(f.pages) do page:SetShown(i == j) end
	for j, tab in ipairs(f.tabs) do
		if j == i then
			if PanelTemplates_SelectTab then pcall(PanelTemplates_SelectTab, tab) end
		elseif PanelTemplates_DeselectTab then pcall(PanelTemplates_DeselectTab, tab) end
		-- EllesmereUI look: the selected tab drawn as selected
		local S = ns.Skin.On() and ns.Skin.Handle()
		if S and S.SetTabSelection and tab.skinned then pcall(S.SetTabSelection, tab, j == i) end
	end
	-- kept on screen with the previews' drawer (Settings and Raid buffs tabs)
	local d = (i == PAGE_SETTINGS and ConfigUI.options or i == PAGE_RAID and ConfigUI.raidOptions or {}).drawer
	if f.SetClampRectInsets then f:SetClampRectInsets(0, (i == PAGE_SETTINGS or i == PAGE_RAID) and ConfigUI.DrawerWidth(d) or 0, 0, 0) end
	ConfigUI.Refresh()
	ConfigUI.FitEscape()
	ConfigUI.SettingsShownChanged()
	ConfigUI.ManualTipSoon()
end

-- What the preset costs, at a glance: "Buff 12 30   Death 8 15   Hour 6 2"
-- (to the silver; the consumables without a price in its tooltip). In light
-- mode, what it counts alone, the amounts in the mode's color.
function ConfigUI.CostText(p)
	local cost = ns.Auction.PresetCost(p)
	if #cost.lines == 0 then
		return W.Color(GREY, #cost.unknown > 0 and L["prices unknown"] or L["nothing to buy"])
	end
	local light = ns.Presets.LightMode(p)
	local function m(copper)
		local text = ns.Auction.ShortMoney(copper, FOOTER_ICON)
		return light and W.Color(ns.Presets.LIGHT_COLOR, text) or text
	end
	-- named parts, wide apart: "Buff 33 79   Death 3 49   Hour 20 6"
	local function part(label, copper) return W.Color(GOLD, label) .. " " .. m(copper) end
	return table.concat({ part(L["Buff"], cost.buff), part(L["Death"], cost.death), part(L["Hour"], cost.hour) }, "     ")
end

-- The bag room, after the costs: "Bags +4" (red: 4 slots short), "Bags
-- just fits" (gold), "Bags 3 free" (green: free after taking all).
local BAG_ICON = "|TInterface\\Icons\\INV_Misc_Bag_08:" .. FOOTER_ICON .. ":" .. FOOTER_ICON .. ":0:0:64:64:5:59:5:59|t"
function ConfigUI.BagsText(p)
	local room = ns.Stock.BagRoom(p)
	if not room.free then return "" end
	local left = room.free - room.extra
	local value
	if left < 0 then value = W.Color(RED, "+" .. -left)
	elseif left == 0 then value = W.Color(GOLD, L["just fits"])
	else value = W.Color(GREEN, L["%d free"]:format(left)) end
	return BAG_ICON .. " " .. W.Color(GOLD, L["Bags"]) .. " " .. value
end

function ConfigUI.BagsTooltip(owner)
	local p = Selected()
	if not p then return end
	local room = ns.Stock.BagRoom(p)
	W.TipOpen(owner)
	GameTooltip:SetText(L["Bag room"])
	if room.free then
		local left = room.free - room.extra
		if left < 0 then
			GameTooltip:AddLine(L["%d slots short to carry every consumable in your bags."]:format(-left), 1, 0.3, 0.3, true)
		elseif left == 0 then
			GameTooltip:AddLine(L["Every consumable fits in your bags, with no slot left."], 1, 0.82, 0, true)
		else
			GameTooltip:AddLine(L["Every consumable fits in your bags, with %d slots left."]:format(left), 0.4, 0.87, 0.4, true)
		end
	end
	GameTooltip:AddLine(L["The bank and the mail are not counted."], 0.7, 0.7, 0.7, true)
	if #room.unknown > 0 then
		local names = {}
		for _, id in ipairs(room.unknown) do names[#names + 1] = ns.Catalog.Name(id) end
		GameTooltip:AddLine(L["Not counted yet (stack size not loaded): %s"]:format(table.concat(names, ", ")), 0.6, 0.6, 0.6, true)
	end
	W.TipShow()
end

-- Some names of a list, then how many more.
local NAMES = 5 -- at most, the last one for the rest
local function Names(ids)
	local names = {}
	local shown = W.TipCount(#ids, NAMES)
	for i = 1, shown do names[i] = ns.Catalog.Name(ids[i]) end
	if shown < #ids then names[#names + 1] = W.TipMore(#ids - shown) end
	return table.concat(names, ", ")
end

-- A full buff's consumables, the dearest first (the totals are in the footer).
local COST_LINES = 7 -- at most; the end of a longer list on the last one
function ConfigUI.CostTooltip(owner)
	local p = Selected()
	if not p then return end
	local cost = ns.Auction.PresetCost(p)
	W.TipOpen(owner)
	local title = L["What this preset costs"]
	GameTooltip:SetText(ns.Presets.LightMode(p) and W.Color(ns.Presets.LIGHT_COLOR, title) or title)
	local m = ns.Auction.Money
	if #cost.lines > 0 then
		GameTooltip:AddLine(L["At buying price"], 0.6, 0.6, 0.6)
		-- the dearest first
		local lines = {}
		for i, line in ipairs(cost.lines) do lines[i] = line end
		table.sort(lines, function(a, b)
			if a.price ~= b.price then return a.price > b.price end
			return a.id < b.id
		end)
		local shown = W.TipCount(#lines, COST_LINES)
		for i = 1, shown do
			local line = lines[i]
			GameTooltip:AddDoubleLine(W.IconName(line.id) .. (line.n > 1 and " x" .. line.n or ""), m(line.price), 1, 1, 1, 1, 1, 1)
		end
		if shown < #lines then
			local rest = 0
			for i = shown + 1, #lines do rest = rest + lines[i].price end
			GameTooltip:AddDoubleLine(W.TipMore(#lines - shown), m(rest), 0.6, 0.6, 0.6, 1, 1, 1)
		end
	end
	if #cost.unknown > 0 then
		GameTooltip:AddLine(L["No price yet (not counted): %s"]:format(Names(cost.unknown)), 1, 0.6, 0.2, true)
		GameTooltip:AddLine(L["Prices come from Auctionator's last scan, or from the vendor once you open its window."], 0.7, 0.7, 0.7, true)
	end
	if #cost.untradable > 0 then
		GameTooltip:AddLine(L["Not bought (farmed or conjured): %s"]:format(Names(cost.untradable)), 0.6, 0.6, 0.6, true)
	end
	W.TipShow()
end

-- "Raid group · Raid instance", "Anywhere", "Manual only"
local function ActivationText(p)
	local noDual = NoDualSpec(p)
	noDual = noDual and "  " .. noDual or ""
	if ns.Context.IsAny(p.cond) then return L["Anywhere"] .. noDual end
	return (ns.Context.DescribeCond(p.cond):gsub(", ", " · ")) .. noDual
end

function ConfigUI.Refresh()
	local f = ConfigUI.frame
	if not f or not f:IsShown() then return end
	if ConfigUI.page == PAGE_SETTINGS then return ConfigUI.RefreshSettings() end
	if ConfigUI.page == PAGE_RAID then return ConfigUI.RefreshRaid() end
	local mine = ns.Presets.Mine()
	if not Selected() or not ns.Presets.Visible(Selected()) then
		local active = ns.Presets.Active()
		ConfigUI.selected = active and active.id or (mine[1] and mine[1].id) or nil
	end
	local active, how = ns.Presets.Active()

	local p = Selected()
	local hasPreset = p ~= nil
	-- the search's list kept up to date (another preset: other greyed lines)
	if f.search and f.search:IsShown() then ConfigUI.UpdateSearch() end
	for _, w in ipairs({ f.presetIcon, f.linkBtn, f.mode, f.statePill, f.activation, f.itemsTitle, f.statsInfo, f.add, f.cost, f.bags, f.order,
		f.itemBox, f.itemAdd, f.itemsPanel, f.bankSeen, f.shopOpen }) do
		w:SetShown(hasPreset)
	end
	for _, w in ipairs({ f.none, f.new, f.classIcon, f.noneSub, f.footHint }) do w:SetShown(not hasPreset) end
	f.prepFor:SetShown(not hasPreset and #ConfigUI.OthersPresets() > 0)
	-- the presets dropdown up to what sits on its right: the state and the
	-- link with a preset, Prepare for (or nothing) without
	if hasPreset then f.presetBtn:SetPoint("RIGHT", f.statePill, "LEFT", -6, 0)
	elseif f.prepFor:IsShown() then f.presetBtn:SetPoint("RIGHT", f.prepFor, "LEFT", -6, 0)
	else f.presetBtn:SetPoint("RIGHT", f.header, "RIGHT", -10, 0) end
	ns.OrderUI.Refresh(p)
	local preparingThis = p and ns.char.preparing == p.id and not ns.Presets.PreparingFor()
	ConfigUI.PlaceHereNote(p, p ~= nil and p ~= active and not preparingThis)
	if not p then return ConfigUI.RefreshNoPreset() end
	f.shopOpen:SetText(PREPARE_ICON .. (preparingThis and L["Stop preparing"] or L["Prepare"]))
	f.presetBtn:SetText(p.name)
	f.presetIcon.icon:SetTexture(ConfigUI.PresetIcon(p))
	f.mode:SetValue(ns.char.forced == p.id and "forced" or (p.auto and "auto" or "off"))
	-- state: active (or forced), matching but behind another preset, not here, off
	local label, color
	if preparingThis then
		label, color = L["Preparing"], { 1, 0.82, 0 }
	elseif p == active then
		label, color = how == "forced" and L["Always"] or L["Active"], how == "forced" and { 1, 0.6, 0.2 } or { 0.4, 0.87, 0.4 }
	elseif not p.auto then
		label, color = L["Never"], { 0.6, 0.6, 0.6 }
	elseif ns.Context.Matches(p.cond) then
		label, color = L["Behind another preset"], { 0.85, 0.85, 0.5 }
	else
		label, color = L["Not here"], { 0.6, 0.6, 0.6 }
	end
	f.statePill.text:SetText(label)
	f.statePill.text:SetTextColor(color[1], color[2], color[3])
	if f.statePill.SetBackdropColor then f.statePill:SetBackdropColor(color[1], color[2], color[3], 0.2) end
	f.statePill:SetWidth((tonumber(f.statePill.text:GetStringWidth()) or 40) + 14)
	-- the activation in its dropdown, labelled; a new preset: where to click
	local unset = p.unset and not p.auto and ns.char.forced ~= p.id
	local asked = unset and ConfigUI.AskedCond(p)
	if asked then
		-- the question open: its ticked answer, still pulsing until OK
		local text = ns.Context.IsAny(asked) and L["Anywhere"] or (ns.Context.DescribeCond(asked):gsub(", ", " · "))
		f.activation:SetText(W.Color(ORANGE, L["Activation: %s"]:format(text)))
	elseif unset then
		f.activation:SetText(W.Color(ORANGE, L["Activation: choose where it turns on"]))
	else
		local text = L["Activation: %s"]:format(ActivationText(p))
		f.activation:SetText(p.auto and text or W.Color(GREY, text))
	end
	f.activation.pulse = unset or nil
	if not unset and f.activation.SetBackdropBorderColor then f.activation:SetBackdropBorderColor(0.4, 0.4, 0.4, 1) end

	local conflicts = ns.Presets.Conflicts(p)
	-- what each consumable really adds (WoWSims' stacking rules), with the
	-- raid buffs the group gives
	local raid = ns.Stacking.GroupRaid()
	local stacking = ns.Stacking.Evaluate(ns.Stacking.PresetIds(p), raid)
	local beaten = {} -- group winner id -> names of the ones it blocks
	for id, r in pairs(stacking) do
		if r.blockedBy then
			beaten[r.blockedBy] = beaten[r.blockedBy] or {}
			table.insert(beaten[r.blockedBy], ns.Stacking.ShortName(id))
		end
	end
	for i, e in ipairs(p.items) do
		local row = ConfigUI.itemRows[i] or CreateItemRow(f.content, i)
		ConfigUI.itemRows[i] = row
		row.index, row.id = i, e.id
		local c = ns.Catalog.Get(e.id)
		row.icon:SetTexture(ns.Catalog.Icon(e.id))
		if row.icon.SetDesaturated then row.icon:SetDesaturated(e.off and true or false) end
		row.icon:SetAlpha(e.off and 0.5 or 1)
		row.name:SetText(e.off and W.Color(GREY, ns.Catalog.Name(e.id)) or ns.Catalog.Name(e.id))
		local info, lines = ConfigUI.StackingInfo(c, e, stacking[e.id], beaten[e.id], conflicts[i], raid)
		row.stackLines = lines
		-- weapon stones and oils: the hand, set from the right-click menu
		if c and ns.Catalog.WEAPON_KINDS[c.k] then
			info = W.Color(GOLD, e.slot == "auto" and L["Auto"] or e.slot == "oh" and L["Off hand"] or L["Main hand"]) .. "  " .. info
		end
		if e.off then info = W.Color(GREY, L["disabled (right-click to enable)"])
		elseif not ns.Presets.ForMyClass(e.id) then info = W.Color(GREY, L["not for your class: left out here"]) end
		row.info:SetText(info)
		row.light, row.manual, row.off = e.light, e.manual, e.off
		ConfigUI.DrawPills(row)
		if not row.want:HasFocus() then row.want:SetText(tostring(e.want or 0)) end
		-- a unique item: its count fixed (one may carry no more)
		local unique = ns.Catalog.UniqueCount(e.id)
		row.plus:SetShown(not unique)
		row.minus:SetShown(not unique)
		if row.want.SetEnabled then row.want:SetEnabled(not unique) end
		if row.want.SetTextColor then
			if unique then row.want:SetTextColor(0.6, 0.6, 0.6) else row.want:SetTextColor(1, 1, 1) end
		end
		row:Show()
	end
	for i = #p.items + 1, #ConfigUI.itemRows do ConfigUI.itemRows[i]:Hide(); ConfigUI.itemRows[i].index = nil end
	ConfigUI.FitContent()
	f.empty:SetShown(#p.items == 0)

	f.cost.text:SetText(ConfigUI.CostText(p))
	-- its tooltip open (the light mode's key, the mouse on it): drawn again
	if GameTooltip:IsShown() and GameTooltip:IsOwned(f.cost) == true then ConfigUI.CostTooltip(f.cost) end
	f.bags.text:SetText(ConfigUI.BagsText(p))
	f.bankSeen:SetText(ns.char.bankSeen and "" or W.Color(ORANGE, L["open your bank once to count it"]))
	ConfigUI.FitFooter(f)
end

-- The list as tall as its lines, and as what the Order drawer covers: the
-- last lines scroll above it.
function ConfigUI.FitContent()
	local f, p = ConfigUI.frame, Selected()
	if not (f and p) then return end
	f.content:SetHeight(math.max(ITEM_ROW_H, #p.items * ITEM_ROW_H) + ns.OrderUI.Covered())
end

-- The costs and the bag room before the Prepare button, whatever the
-- window's size: the game draws a font at a size of its own at each scale
-- (105% wider than 110%), so the text is measured, and a point smaller, then
-- the gap narrower, until it fits.
local FOOTER_FITS = { { FOOTER_SIZE, 18 }, { FOOTER_SIZE - 1, 14 }, { FOOTER_SIZE - 2, 10 }, { FOOTER_SIZE - 3, 8 } }
function ConfigUI.FitFooter(f)
	f = f or ConfigUI.frame
	if not (f and f.cost and f.bags) then return end
	local seen = f.bankSeen and (tonumber(f.bankSeen:GetStringWidth()) or 0) or 0
	local room = (tonumber(f.footer:GetWidth()) or WIDTH) - 10 - 24 - (tonumber(f.shopOpen:GetWidth()) or 132) - 10
		- (seen > 0 and seen + 10 or 0)
	for i, fit in ipairs(FOOTER_FITS) do
		FooterFont(f.cost.text, fit[1]); FooterFont(f.bags.text, fit[1])
		f.bags:ClearAllPoints()
		f.bags:SetPoint("LEFT", f.cost.text, "RIGHT", fit[2], 0)
		local used = (tonumber(f.cost.text:GetStringWidth()) or 0) + fit[2] + (tonumber(f.bags.text:GetStringWidth()) or 0)
		if used <= room or i == #FOOTER_FITS then break end
	end
	-- a frame without a width has no rect, and WoW draws none of its text
	f.bags:SetWidth(math.max(1, tonumber(f.bags.text:GetStringWidth()) or 0))
end

-------------------------------------------------------------------------------
-- Options page (second tab): three sections in panels
-------------------------------------------------------------------------------
local function RolesMenu(owner, root)
	root:CreateRadio(L["My talents (%s)"]:format((function()
		local names = {}
		for _, r in ipairs(ns.Catalog.ROLES) do if ns.Catalog.SpecRoles()[r.key] then names[#names + 1] = r.label end end
		return table.concat(names, ", ")
	end)()), function() return ns.char.roles == nil end, function() ns.char.roles = nil; ConfigUI.RefreshSettings() end)
	root:CreateDivider()
	root:CreateTitle(L["Or these roles"])
	for _, r in ipairs(ns.Catalog.ROLES) do
		root:CreateCheckbox(r.label, function() return ns.char.roles ~= nil and ns.char.roles[r.key] or false end, function()
			-- from "My talents": a choice by hand starts with the role clicked
			local set = {}
			if ns.char.roles then for k, v in pairs(ns.char.roles) do set[k] = v end end
			set[r.key] = not set[r.key] or nil
			ns.char.roles = set
			ConfigUI.RefreshSettings()
		end)
	end
end

function ConfigUI.RebuffPlacementMenu(_, root)
	W.ExplainEntry(W.DockRadios(root, function() return ns.settings.rebuffPlacement == "tracker" end, function(docked)
		ns.settings.rebuffPlacement = docked and "tracker" or "free"
		ns.Rebuff.Place(); ns.Rebuff.Refresh(); ConfigUI.RefreshSettings()
	end, L["To the tracker, shown with it."]), L["Floating"], L["Drag its header, or right-drag the button without it."])
end

-- Share of a buff's duration under which it is due again.
local SHARES = {
	{ 20, L["1/20 of its duration (3 min of 1 h)"] },
	{ 12, L["1/12 of its duration (5 min of 1 h)"] },
	{ 6, L["1/6 of its duration (10 min of 1 h)"] },
	{ 4, L["1/4 of its duration (15 min of 1 h)"] },
}
local SHARE_LABEL = { [20] = L["1/20 of its duration"], [12] = L["1/12 of its duration"], [6] = L["1/6 of its duration"],
	[4] = L["1/4 of its duration"] }

local MINIMUMS = { { 0, L["no minimum"] }, { 60, L["1 min"] }, { 120, L["2 min"] }, { 180, L["3 min"] }, { 300, L["5 min"] } }

local function WarnMenu(_, root)
	root:CreateTitle(L["Rebuff when under (orange, rebuff button)"])
	for _, m in ipairs(SHARES) do
		root:CreateRadio(m[2], function() return (ns.settings.refreshShare or 12) == m[1] end, function()
			ns.settings.refreshShare = m[1]; ns.TrackerUI.Refresh(); ns.Rebuff.Refresh(); ConfigUI.RefreshSettings()
		end)
	end
	root:CreateDivider()
	root:CreateTitle(L["and at least"])
	for _, m in ipairs(MINIMUMS) do
		root:CreateRadio(m[2], function() return (ns.settings.refreshMin or 120) == m[1] end, function()
			ns.settings.refreshMin = m[1]; ns.TrackerUI.Refresh(); ns.Rebuff.Refresh(); ConfigUI.RefreshSettings()
		end)
	end
end

-------------------------------------------------------------------------------
-- Settings page (second tab): one scrolling page, a section per element
-- (item picker, tracker, rebuff button), every setting of an element in its
-- section.
-------------------------------------------------------------------------------
local function LookChanged()
	ns.TrackerUI.KeepPlace()
	ns.TrackerUI.Place()
	ns.TrackerUI.ApplyLook()
	ns.Rebuff.ApplyLook()
	if ns.RowClicks then ns.RowClicks.Update() end
	ConfigUI.RefreshSettings()
end
ConfigUI.LookChanged = LookChanged -- the tracker's cog too

local function ChoiceMenu(field, choices)
	return function(_, root)
		for _, c in ipairs(choices) do
			root:CreateRadio(c[2], function() return ns.Look()[field] == c[1] end,
				function() ns.Look()[field] = c[1]; LookChanged() end)
		end
	end
end

-- What shows the consumable the rebuff key uses next, on this character
-- (ns.ShowNext): the Settings tab, the rebuff button's cog, the minimap
-- button's menu. back: where the button is gone with its menu, how to get it back.
-- stay: in a submenu, which W.StaysOpen does not reach: the menu stays open.
local SHOW_NEXT = { { "button", L["Button"] }, { "tracker", L["Tracker highlight"] }, { "both", L["Both"] } }
local OUTLINE_TEXT = L["Outlines what the rebuff key uses next. A pale outline means it has to wait (eating, moving...): hover it to see why."]
ConfigUI.UPCOMING_TEXT = L["A small icon of the one that follows the next consumable."]
ConfigUI.HEADER_TEXT = L["A bar above the button: drag it to move the button, its cross closes it."]
function ConfigUI.ShowNextMenu(root, back, stay)
	for _, c in ipairs(SHOW_NEXT) do
		local entry = root:CreateRadio(c[2], function() return ns.ShowNext() == c[1] end,
			function()
				if not ns.InCombat() then ns.SetShowNext(c[1]) end
				return stay and MenuResponse and MenuResponse.Refresh or nil
			end)
		if c[1] ~= "button" then
			W.ExplainEntry(entry, c[2], OUTLINE_TEXT .. (c[1] == "tracker" and "\n" .. L["Nothing shows while the tracker is hidden."] .. (back and "\n" .. back or "") or ""))
		end
	end
end

local LOOK_CHOICES = {
	rebuffAnchor = { { "below", L["Below the tracker"] }, { "above", L["Above the tracker"] },
		{ "left", L["Left of the tracker"] }, { "right", L["Right of the tracker"] } },
	prepLines = { { 10, "10" }, { 15, "15" }, { 20, "20" }, { 0, L["All"] } },
	compactDir = { { "rightdown", L["Right, then Down"] }, { "rightup", L["Right, then Up"] },
		{ "leftdown", L["Left, then Down"] }, { "leftup", L["Left, then Up"] },
		{ "centerdown", L["Centered Horizontal, then Down"] }, { "centerup", L["Centered Horizontal, then Up"] },
		{ "downright", L["Down, then Right"] }, { "downleft", L["Down, then Left"] },
		{ "upright", L["Up, then Right"] }, { "upleft", L["Up, then Left"] } },
	compactTime = { { "in", L["On the icon"] }, { "under", L["Under the icon"] } },
}

ConfigUI.ChoiceMenu, ConfigUI.LOOK_CHOICES = ChoiceMenu, LOOK_CHOICES -- the rebuff button's cog too

local function ChoiceText(field)
	for _, c in ipairs(LOOK_CHOICES[field]) do if ns.Look()[field] == c[1] then return c[2] end end
	return tostring(ns.Look()[field])
end

-- Where the docked rebuff button sits along its side of the tracker, in the
-- words of that side (Rebuff.Align): the Settings tab, the button's cog.
local ALIGN_ACROSS = { { "auto", L["Auto"] }, { "start", L["Left"] }, { "center", L["Center"] }, { "end", L["Right"] } }
local ALIGN_BESIDE = { { "auto", L["Auto"] }, { "start", L["Top"] }, { "center", L["Center"] }, { "end", L["Bottom"] } }
local function AlignChoices()
	local side = ns.Look().rebuffAnchor
	return (side == "left" or side == "right") and ALIGN_BESIDE or ALIGN_ACROSS
end
function ConfigUI.AlignMenu(_, root)
	for _, c in ipairs(AlignChoices()) do
		local entry = root:CreateRadio(c[2], function() return ns.Look().rebuffAlign == c[1] end,
			function() ns.Look().rebuffAlign = c[1]; LookChanged() end)
		if c[1] == "auto" then
			W.ExplainEntry(entry, c[2], L["Above or below the tracker: the side its icons start from. Beside it: its top."])
		end
	end
end
local function AlignText()
	for _, c in ipairs(AlignChoices()) do if ns.Look().rebuffAlign == c[1] then return c[2] end end
	return L["Auto"]
end

-- Builds a section: a heading, then a panel whose rows are stacked by
-- Row/Check/Add; Done sizes the panel and returns the y under it.
-- labels on the left, controls from 190 to 390
local ROW_H, CONTROL_X, DROP_W = 26, 190, 200

-- A slider for a look number (scale, width, size), applied as it moves.
local function LookSlider(parent, field, min, max, step, fmt)
	return W.Slider(parent, DROP_W, min, max, step, function() return ns.Look()[field] end,
		function(v) ns.Look()[field] = v; LookChanged() end, fmt)
end
-- Reset by section of the Settings tab: its look and position, or all of
-- it. The key binding and the raid buffs (their tab) are left alone.
local RESETS = {
	tracker = {
		look = { "bg", "prepBg", "border", "borderShown", "scale", "width", "grow", "showTitle", "compact", "prepLines",
			"compactSize", "compactGapX", "compactGapY", "compactPerLine", "compactDir",
			"compactTime", "compactSweep", "compactStock" },
		options = { look = { "onlyDue", "clickThrough", "hideInCombat", "shopCapitalOnly" },
			settings = { "refreshShare", "refreshMin", "trackerLocked", "compactLocked", "hideNoPreset" } },
		pos = "compactPos",
	},
	rebuff = {
		look = { "rebuffSize", "rebuffAnchor", "rebuffAlign", "rebuffOffsetX", "rebuffOffsetY", "rebuffHeader", "rebuffPreview" },
		options = { settings = { "rebuffPlacement", "rebuffLocked", "rebuffConfirmWorld", "flaskAfterMeal" } },
		pos = "rebuffPos",
	},
	-- its size and place only: nothing else to reset
	craft = { look = {}, settings = { "craftScale" }, options = {}, pos = "craftPos" },
	transfer = { look = {}, settings = { "transferScale", "transferLines", "transferMin" }, options = {}, pos = "transferPos" },
}
local RESET_ORDER = { "tracker", "rebuff", "craft", "transfer" }
-- nil: back to the default (Core: read, never written)
function ConfigUI.ResetSection(which, all)
	local r = RESETS[which]
	local look, settings = ns.Look(), ns.settings
	for _, k in ipairs(r.look) do look[k] = nil end
	for _, k in ipairs(r.settings or {}) do settings[k] = nil end
	settings[r.pos] = nil
	-- the tracker's other places: the list's and beside the auction house
	if which == "tracker" then settings.dockOffsets, settings.listPos = nil, nil end
	if all then
		for _, k in ipairs(r.options.look or {}) do look[k] = nil end
		for _, k in ipairs(r.options.settings or {}) do settings[k] = nil end
		-- shown again on this character
		if which == "tracker" then ns.char.trackerHidden = nil
		elseif which == "rebuff" then ns.char.showNext, ns.char.showNextLast, ns.char.showNextBefore = nil, nil, nil end
	end
	if which == "craft" and ns.CraftUI then ns.CraftUI.Place() end
	if which == "transfer" then ns.TransferUI.Update() end
	LookChanged()
	ns.TrackerUI.Refresh()
	ns.Rebuff.Place()
	ns.Rebuff.Refresh()
end
-- All the sections at once (the General section, the bank alt, the rebuff key
-- and the raid buffs kept). Everything: the beta note too, at the next opening.
function ConfigUI.ResetAll(all)
	for _, which in ipairs(RESET_ORDER) do ConfigUI.ResetSection(which, all) end
	if all then ns.settings.betaSeen = nil end
end
local function ResetAllMenu(_, root)
	root:CreateTitle(L["Reset all settings"])
	local kept = "\n" .. L["Kept: the General section (appearance, minimap button, consumables offered), the bank alt, the rebuff key and the raid buffs."]
	root:CreateButton(L["Appearance and position"], function()
		W.Confirm(L["Back to the default appearance and position of the tracker, the rebuff button, the Craft or buy and the Bank / Mail windows?"] .. kept,
			function() ConfigUI.ResetAll(false) end)
	end)
	root:CreateButton(L["Everything"], function()
		W.Confirm(L["Back to the defaults for everything about the tracker, the rebuff button, the Craft or buy and the Bank / Mail windows?"] .. kept,
			function() ConfigUI.ResetAll(true) end)
	end)
end
-- allText nil: a section with its look and position only
local function ResetMenu(which, name, lookText, allText)
	return function(_, root)
		root:CreateTitle(L["Reset the %s"]:format(name))
		root:CreateButton(L["Appearance and position"], function()
			W.Confirm(L["Back to the default appearance and position of the %s?"]:format(name) .. "\n" .. lookText,
				function() ConfigUI.ResetSection(which, false) end)
		end)
		if not allText then return end
		root:CreateButton(L["Everything in this section"], function()
			W.Confirm(L["Back to the defaults for everything in %s?"]:format(name) .. "\n" .. allText,
				function() ConfigUI.ResetSection(which, true) end)
		end)
	end
end

local PANEL_TOP = 26 -- from a section's top to its panel's
local function Section(content, title, y, width)
	local s = { y = 10 }
	s.heading = W.Heading(content, title)
	s.heading:SetPoint("TOPLEFT", content, "TOPLEFT", 10, -y)
	s.heading.line:SetWidth(width - 4)
	-- an "i" beside the heading: what the element is for, in a tooltip
	function s:Help(first, ...)
		local lines = { ... }
		-- the game's round "i" (UIPanelInfoButton), "(?)" if it is missing
		local ok, b = pcall(CreateFrame, "Button", nil, content, "UIPanelInfoButton")
		if not ok or not b then
			b = CreateFrame("Button", nil, content)
			b:SetSize(18, 18)
			local text = W.Text(b, "GameFontNormal", "(?)")
			text:SetPoint("CENTER")
		end
		b:SetPoint("LEFT", self.heading, "RIGHT", 6, 0)
		b:SetAlpha(0.8)
		b:SetScript("OnEnter", function(btn)
			btn:SetAlpha(1)
			W.TipOpen(btn)
			GameTooltip:SetText(title)
			GameTooltip:AddLine(first, 1, 1, 1, true)
			for _, line in ipairs(lines) do GameTooltip:AddLine(line, 0.75, 0.75, 0.75, true) end
			W.TipShow()
		end)
		b:SetScript("OnLeave", function(btn) btn:SetAlpha(0.8); GameTooltip:Hide() end)
		b.lines = { first, ... }
		return b
	end
	s.top = y
	s.panel = W.Panel(content)
	s.panel:SetPoint("TOPLEFT", s.heading, "BOTTOMLEFT", -2, -8)
	s.panel:SetWidth(width)
	-- a small "Reset" at the right of the heading: its menu (what to reset)
	function s:Reset(menu)
		local b = W.Button(content, L["Reset"], 64, 18)
		b:SetPoint("BOTTOMRIGHT", self.panel, "TOPRIGHT", 0, 6)
		b:SetScript("OnClick", function(btn) W.OpenMenu(btn, menu) end)
		self.reset = b
		return b
	end
	function s:Row(label, control, x)
		local text = W.Text(self.panel, "GameFontHighlightSmall", label)
		text:SetPoint("TOPLEFT", self.panel, "TOPLEFT", 12, -self.y - 4)
		control:SetPoint("TOPLEFT", self.panel, "TOPLEFT", x or CONTROL_X, -self.y)
		control.rowLabel = text -- greyed with the control when disabled
		self.y = self.y + ROW_H
		return text
	end
	function s:Check(control, indent)
		control:SetPoint("TOPLEFT", self.panel, "TOPLEFT", 8 + (indent or 0), -self.y + 2)
		self.y = self.y + ROW_H - 2
		return control
	end
	function s:Add(control, height, x)
		control:SetPoint("TOPLEFT", self.panel, "TOPLEFT", x or 12, -self.y)
		self.y = self.y + (height or ROW_H)
		return control
	end
	-- a thin line between groups of a section, with the group's name
	function s:Sep(label)
		self.y = self.y + 4
		local text = W.Text(self.panel, "GameFontDisableSmall", label)
		text:SetPoint("TOPLEFT", self.panel, "TOPLEFT", 12, -self.y)
		local line = self.panel:CreateTexture(nil, "ARTWORK")
		line:SetHeight(1)
		line:SetColorTexture(1, 1, 1, 0.08)
		line:SetPoint("LEFT", text, "RIGHT", 6, 0)
		line:SetPoint("RIGHT", self.panel, "RIGHT", -10, 0)
		self.y = self.y + 18
		return text
	end
	-- rows of their own, in a frame shown or hidden as one (its height: box.y)
	function s:Sub()
		local box = CreateFrame("Frame", nil, self.panel)
		box:SetPoint("TOPLEFT", self.panel, "TOPLEFT", 0, -self.y)
		box:SetSize(width, 1)
		return setmetatable({ panel = box, y = 0 }, { __index = self })
	end
	function s:Done()
		self.panel:SetHeight(self.y + 6)
		return y + PANEL_TOP + self.y + 6 + 16
	end
	return s
end

ConfigUI.Section = Section

local function Look(parent, label, field)
	return W.Check(parent, label, function(checked) ns.Look()[field] = checked; LookChanged() end)
end

-- A button that binds a key to a command: click, then press the key (with
-- its modifiers) or a mouse button 3 to 5; Escape cancels, right-click
-- unbinds. Saved in the character's or the account's binding set, as the
-- game's Key Bindings window does. Out of combat only (the game forbids it).
local REBUFF_COMMAND, LIGHT_COMMAND = "CLICK ShConsumsRebuffButton:LeftButton", "SHCONSUMS_LIGHT"
local MODIFIER_KEYS = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true,
	LMETA = true, RMETA = true, UNKNOWN = true }
local MOUSE_KEYS = { MiddleButton = "BUTTON3", Button4 = "BUTTON4", Button5 = "BUTTON5" }

local function KeyText(key)
	if not key then return nil end
	return (GetBindingText and GetBindingText(key, "KEY_")) or key
end

local function SaveKeys()
	if SaveBindings and GetCurrentBindingSet then SaveBindings(GetCurrentBindingSet()) end
end

function ConfigUI.BindKey(command, key)
	if ns.InCombat() then ns.Print(L["key bindings cannot change in combat"]); return false end
	-- the command's keys go; the new key leaves its previous action
	local previous = key and GetBindingAction and GetBindingAction(key)
	for _, old in ipairs({ GetBindingKey(command) }) do SetBinding(old) end
	if key then
		SetBinding(key, command)
		if previous and previous ~= "" and previous ~= command then
			ns.Print(command == LIGHT_COMMAND and L["%s was bound to %s, now to light mode"]
				or L["%s was bound to %s, now to the rebuff button"], KeyText(key), (GetBindingName and GetBindingName(previous)) or previous)
		end
	end
	SaveKeys()
	return true
end

-- title, about: its tooltip's, what the key does
local function KeyBinder(parent, command, width, title, about)
	local b = W.Button(parent, "", width, 22)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	local function Stop(self)
		self.capturing = false
		self:EnableKeyboard(false)
		self:SetScript("OnKeyDown", nil)
		ConfigUI.RefreshSettings()
	end
	local function Bind(self, key)
		ConfigUI.BindKey(command, key)
		Stop(self)
	end
	b:SetScript("OnClick", function(self, button)
		if self.capturing then
			-- a mouse button while capturing: right or left cancel
			return Stop(self)
		end
		if button == "RightButton" then return Bind(self, nil) end
		if ns.InCombat() then return ns.Print(L["key bindings cannot change in combat"]) end
		self.capturing = true
		self:SetText(W.Color("ffd100", L["Press a key..."]))
		self:EnableKeyboard(true)
		if self.SetPropagateKeyboardInput then self:SetPropagateKeyboardInput(false) end
		self:SetScript("OnKeyDown", function(_, key)
			if key == "ESCAPE" then return Stop(self) end
			if MODIFIER_KEYS[key] then return end
			local mods = (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "")
				.. (IsShiftKeyDown() and "SHIFT-" or "")
			Bind(self, mods .. key)
		end)
	end)
	b:SetScript("OnMouseDown", function(self, button)
		local key = self.capturing and MOUSE_KEYS[button]
		if key then
			local mods = (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "")
				.. (IsShiftKeyDown() and "SHIFT-" or "")
			Bind(self, mods .. key)
		end
	end)
	b:SetScript("OnHide", function(self) if self.capturing then Stop(self) end end)
	b:SetScript("OnEnter", function(self)
		W.TipOpen(self)
		GameTooltip:SetText(title)
		if about then GameTooltip:AddLine(about, 1, 1, 1, true) end
		GameTooltip:AddLine(L["Click, then press a key (with Shift, Ctrl or Alt if you like) or a side mouse button."], 1, 1, 1, true)
		GameTooltip:AddLine(L["Escape: cancel. Right-click: unbind."], 0.7, 0.7, 0.7, true)
		W.TipShow()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	function b:Refresh()
		if self.capturing then return end
		local key = GetBindingKey and GetBindingKey(command)
		self:SetText(key and KeyText(key) or W.Color(GREY, L["Not bound"]))
	end
	return b
end

-- The bank alt's choices (here, and the Mail window's cog).
function ConfigUI.BankAltText()
	return ns.Stock.BankAltName() or L["None"]
end
function ConfigUI.BankAltMenu(root)
	if root.SetScrollMode then root:SetScrollMode(300) end -- many characters
	local S = ns.Stock
	local function Set(key, name)
		S.SetBankAlt(key, name)
		ConfigUI.RefreshSettings()
	end
	local function Choice(text, key, name)
		return root:CreateRadio(text, function()
			if name then return not S.BankAlt() and S.BankAltName() == name end
			return S.BankAlt() == key and (key ~= nil or S.BankAltName() == nil)
		end, function() Set(key, name) end)
	end
	W.ExplainEntry(Choice(L["None"], nil), L["None"], L["You type the recipient yourself."])
	for _, c in ipairs(ns.Stock.OtherChars()) do Choice(ConfigUI.CharName(c, true), c.key) end
	-- the characters of another account
	for _, name in ipairs(S.Favorites()) do Choice(name, nil, name) end
	ns.SendUI.FavoriteTools(root, function(name) Set(nil, name) end)
end

function ConfigUI.CreateSettingsPage(f)
	local page = CreateFrame("Frame", nil, f)
	page:SetAllPoints(f)
	page:Hide()
	local o = {}
	ConfigUI.options, ConfigUI.look = o, o -- one page (the names kept for older code)

	o.title = W.Text(page, "GameFontNormalLarge", L["Settings"])
	o.title:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -28)
	o.sub = W.Text(page, "GameFontHighlightSmall", L["General, tracker, rebuff button, Craft or buy, bank and mail"])
	o.sub:SetPoint("TOPLEFT", o.title, "BOTTOMLEFT", 0, -3)
	-- every section at once, as each section's Reset: look and position, or everything
	o.resetAll = W.Button(page, L["Reset all"], 96, 20)
	o.resetAll:SetPoint("TOPRIGHT", f, "TOPRIGHT", -38, -30)
	o.resetAll:SetScript("OnClick", function(btn) W.OpenMenu(btn, ResetAllMenu) end)

	local scroll = ns.Skin.Track("scroll", CreateFrame("ScrollFrame", nil, page, "UIPanelScrollFrameTemplate"))
	o.scroll = scroll
	scroll:SetPoint("TOPLEFT", page, "TOPLEFT", 8, BODY_TOP + 4)
	scroll:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -30, 10)
	W.SmoothScroll(scroll, 70)
	W.ScrollTrack(scroll)
	local content = CreateFrame("Frame", nil, scroll)
	-- the sections as wide as the scroll frame, its bar just beside them
	local width = WIDTH - 38
	content:SetSize(width, 100)
	scroll:SetScrollChild(content)
	local sw = width - 12
	local y = 4

	-- general: the style (classic, or EllesmereUI's look for its users) and
	-- what the item picker offers
	local s = Section(content, L["General"], y, sw)
	o.style = W.DropButton(s.panel, DROP_W, function(_, root)
		root:CreateRadio(L["Classic"], function() return not ns.Skin.Wanted() end, function()
			o.needReload = ns.Skin.SetStyle("classic") or nil
			ConfigUI.RefreshSettings()
		end)
		local eui = root:CreateRadio(L["EllesmereUI"], function() return ns.Skin.Wanted() end, function()
			o.needReload = nil
			ns.Skin.SetStyle("ellesmere")
			ConfigUI.RefreshSettings()
		end)
		if ns.Skin.Unavailable() and eui and eui.SetEnabled then eui:SetEnabled(false) end
	end)
	s:Row(L["Appearance"], o.style)
	o.reload = W.Button(s.panel, L["Reload UI"], 100, 22)
	o.reload:SetPoint("LEFT", o.style, "RIGHT", 6, 0)
	o.reload:SetScript("OnClick", function() ReloadUI() end)
	o.styleHint = s:Add(W.Text(s.panel, "GameFontDisableSmall"), 30)
	o.styleHint:SetWidth(sw - 24) -- no preview in this section: the full width
	o.styleHint:SetJustifyH("LEFT")
	o.minimap = s:Check(W.Check(s.panel, L["Show minimap button"], function(checked)
		ns.Minimap.SetShown(checked)
	end))
	s:Sep(L["Consumables offered"])
	o.roles = W.DropButton(s.panel, DROP_W, RolesMenu)
	s:Row(L["Roles"], o.roles)
	o.showAll = s:Check(W.Check(s.panel, L["Show all consumables (no filter)"], function(checked)
		ns.char.showAll = checked or nil
		ConfigUI.RefreshSettings()
	end))
	o.lower = s:Check(W.Check(s.panel, L["Show lower ranks"], function(checked)
		ns.char.allLevels = checked or nil
		ConfigUI.RefreshSettings()
	end))
	o.generalHelp = s:Help(L["Appearance: the classic one, or EllesmereUI's for its users."],
		L["Consumables offered: the list behind Add consumable in the Presets tab. It offers what suits your roles (from your talents, or chosen here) and the best ranks for your level; Show all consumables lifts every filter."],
		L["Minimap button: also in button bags and broker bars (Titan Panel, ChocolateBar...)."])
	y = s:Done()

	-- tracker: where, when, and how it looks
	s = Section(content, L["Tracker"], y, sw)
	o.sections = { tracker = s } -- those OpenSettings goes to
	-- shown or not (also in the minimap button's menu)
	o.trackerShown = s:Check(W.Check(s.panel, L["Show tracker on this character"], function(checked)
		ns.SetHidden(not checked)
	end))
	o.hideNoPreset = s:Check(W.Check(s.panel, L["Hide tracker and rebuff button without an active preset"], function(checked)
		ns.settings.hideNoPreset = checked -- on by default: off saved as false
		ns.TrackerUI.Refresh()
		ns.Rebuff.Refresh()
		ConfigUI.RefreshSettings()
	end))
	o.hideInCombat = s:Check(Look(s.panel, L["Hide in combat"], "hideInCombat"))
	o.hideInCombat:HookScript("OnEnter", function(self)
		W.TipOpen(self)
		GameTooltip:SetText(L["Hide in combat"])
		GameTooltip:AddLine(L["Consumables used in combat would not appear in the tracker until the fight ends. Still shown while preparing."], 1, 1, 1, true)
		W.TipShow()
	end)
	o.hideInCombat:HookScript("OnLeave", function() GameTooltip:Hide() end)
	-- where: always floating (growth, lock)
	s:Sep(L["Position"])
	o.grow = W.DropButton(s.panel, DROP_W, function(_, root)
		for _, c in ipairs({ { "down", L["Down"] }, { "up", L["Up"] } }) do
			root:CreateRadio(c[2], function() return ns.Look().grow == c[1] end, function()
				ns.Look().grow = c[1]
				ns.TrackerUI.SavePosition() -- same place on screen, held by the other edge
				ConfigUI.RefreshSettings()
			end)
		end
	end)
	s:Row(L["Growth direction"], o.grow)
	o.lock = s:Check(W.LockBox(s.panel, L["Lock tracker"], function(checked) ns.TrackerUI.SetLocked(checked, "trackerLocked") end, ns.TrackerUI.LockGreyed))
	o.clickThrough = s:Check(W.ExplainBox(W.Check(s.panel, L["Click through tracker"], function(checked) ns.TrackerUI.SetClickThrough(checked) end),
		L["Click through tracker"], ns.TrackerUI.CLICK_THROUGH_TEXT))
	-- what it lists
	s:Sep(L["Content"])
	o.onlyDue = s:Check(W.ExplainBox(Look(s.panel, L["Only show missing buffs"], "onlyDue"),
		L["Only show missing buffs"], L["Also those about to fade. Hidden when everything is up."]))
	o.warn = W.DropButton(s.panel, DROP_W, WarnMenu)
	s:Row(L["Rebuff threshold"], o.warn)
	o.showTitle = s:Check(Look(s.panel, L["Show title (preset name, settings button)"], "showTitle"))
	o.showTitle:HookScript("OnEnter", function(self)
		W.TipOpen(self)
		GameTooltip:SetText(L["Show title (preset name, settings button)"])
		GameTooltip:AddLine(L["Always shown while preparing."], 1, 1, 1, true)
		W.TipShow()
	end)
	o.showTitle:HookScript("OnLeave", function() GameTooltip:Hide() end)
	-- the setting stays "in capital cities only" (on by default); the box
	-- says what ticking it adds, the line outside them
	o.shopCapital = s:Check(W.Check(s.panel, L["Show Prepare button outside capitals"], function(checked)
		ns.Look().shopCapitalOnly = not checked
		LookChanged()
	end))
	-- preparing: lines shown at most, the rest scrolled
	o.prepLines = W.DropButton(s.panel, DROP_W, ChoiceMenu("prepLines", LOOK_CHOICES.prepLines))
	s:Row(L["Lines while preparing"], o.prepLines)
	o.lightKey = KeyBinder(s.panel, LIGHT_COMMAND, DROP_W, L["Light mode key"],
		L["Switches the active preset between normal and light mode, once it has consumables marked Light."])
	s:Row(L["Light mode key"], o.lightKey)
	-- how it looks
	s:Sep(L["Appearance"])
	o.scale = LookSlider(s.panel, "scale", 0.5, 2, 0.05, function(v) return string.format("%d%%", math.floor(v * 100 + 0.5)) end)
	s:Row(L["Scale"], o.scale)
	o.width = LookSlider(s.panel, "width", 150, 360, 2, function(v) return string.format("%d px", math.floor(v + 0.5)) end)
	s:Row(L["Width"], o.width)
	o.bg = W.Swatch(s.panel, function() return ns.Look().bg end, function(c) ns.Look().bg = c; ns.TrackerUI.ApplyLook() end)
	s:Row(L["Background color"], o.bg)
	-- while preparing: its own; until set, TrackerUI.Background
	o.prepBg = W.Swatch(s.panel, function() return ns.TrackerUI.Background(ns.Look(), true) end, function(c) ns.Look().prepBg = c; ns.TrackerUI.ApplyLook() end)
	s:Row(L["Background while preparing"], o.prepBg)
	o.border = W.Swatch(s.panel, function() return ns.Look().border end, function(c) ns.Look().border = c; ns.TrackerUI.ApplyLook() end)
	o.borderShown = Look(s.panel, L["Show"], "borderShown")
	o.borderShown:SetPoint("LEFT", o.border, "RIGHT", 10, 0)
	s:Row(L["Border color"], o.border)
	-- compact: its own settings under its box, only when it is ticked (FitCompact)
	o.sections.compact = { top = s.top + PANEL_TOP + s.y, heading = s:Sep(L["Compact layout"]) }
	o.compact = s:Check(W.ExplainBox(Look(s.panel, L["Compact layout"], "compact"),
		L["Compact layout"], L["Icons only, without frame or names. A list while preparing."]))
	-- the icons' own lock, beside it (the list keeps its own): unlocked, their
	-- overlay takes the clicks
	o.compactLock = W.LockBox(s.panel, L["Lock icons"], function(checked) ns.TrackerUI.SetLocked(checked, "compactLocked") end, ns.TrackerUI.LockGreyed)
	o.compactLock:SetPoint("LEFT", o.compact, "LEFT", CONTROL_X - 8, 0)
	local sub = s:Sub()
	local function Pixels(v) return string.format("%d px", v) end
	local function Number(v) return string.format("%d", v) end
	for _, e in ipairs({ { "compactSize", L["Icon size"], 16, 64, Pixels }, { "compactGapX", L["Horizontal spacing"], 0, 30, Pixels },
		{ "compactGapY", L["Vertical spacing"], 0, 30, Pixels }, { "compactPerLine", L["Icons per row"], 1, 20, Number } }) do
		o[e[1]] = LookSlider(sub.panel, e[1], e[3], e[4], 1, e[5])
		sub:Row(e[2], o[e[1]])
	end
	-- as wide as its longest choice, inside the panel
	local measure, longest = W.Text(sub.panel, "GameFontHighlightSmall"), 0
	measure:Hide()
	for _, c in ipairs(LOOK_CHOICES.compactDir) do
		measure:SetText(c[2])
		longest = math.max(longest, W.TextWidth(measure))
	end
	o.compactDir = W.DropButton(sub.panel, math.max(DROP_W, math.min(sw - CONTROL_X - 10, longest + 34)), ChoiceMenu("compactDir", LOOK_CHOICES.compactDir))
	sub:Row(L["Grid direction"], o.compactDir)
	o.compactTime = W.DropButton(sub.panel, DROP_W, ChoiceMenu("compactTime", LOOK_CHOICES.compactTime))
	sub:Row(L["Time left"], o.compactTime)
	o.compactSweep = sub:Check(Look(sub.panel, L["Show time left sweep"], "compactSweep"))
	o.compactStock = sub:Check(Look(sub.panel, L["Show count in bags"], "compactStock"))
	-- discreet: as small as the sections' Reset
	local function Center(text, vertical)
		local b = W.Button(sub.panel, text, 96, 18)
		b:SetScript("OnClick", function() ns.TrackerUI.Center(vertical) end)
		return W.GreyBox(b, L["Center on screen"], ns.TrackerUI.CenterGreyed)
	end
	o.centerH, o.centerV = Center(L["Horizontal"], false), Center(L["Vertical"], true)
	sub:Row(L["Center on screen"], o.centerH)
	o.centerV:SetPoint("LEFT", o.centerH, "RIGHT", 8, 0)
	-- greyed as a fight or preparing begins, back after it
	ns.On("PLAYER_REGEN_DISABLED", function() ConfigUI.SyncCenter(true) end)
	ns.On("PLAYER_REGEN_ENABLED", function() ConfigUI.SyncCenter() end)
	ns.Presets.Listen(function() ConfigUI.SyncCenter() end)
	sub.panel:SetHeight(sub.y)
	o.compactBox, o.trackerPanel = sub.panel, s.panel
	o.trackerReset = s:Reset(ResetMenu("tracker", L["tracker"],
		L["Colors, border, scale, width, growth, title, compact layout, position."],
		L["Its appearance and position, and lock, click through, rebuff threshold, only missing buffs, hiding in combat or without a preset, shopping line. The raid buffs keep their tab's choices."]))
	o.trackerHelp = s:Help(L["The active preset's consumables with their time left, and the raid buffs in a group."],
		L["Anywhere on screen: unlock it to drag it. A missing consumable stays greyed with the count in your bags; click a line to use it out of combat."],
		L["A buff turns orange when it is about to fade (Rebuff threshold)."])
	y = s:Done()
	o.trackerH = s.y + 6 -- without those of the compact layout
	o.below = {} -- the sections under it, as placed then

	-- rebuff button
	s = Section(content, L["Rebuff button"], y, sw)
	o.sections.rebuff = s
	o.below[#o.below + 1] = s
	-- a long name in some languages: the list then starts further, as far on the right
	local nextLabel = W.Text(s.panel, "GameFontHighlightSmall", L["Show next consumable"])
	nextLabel:Hide()
	local nextX = math.max(CONTROL_X, 12 + W.TextWidth(nextLabel) + 8)
	o.showNext = W.ExplainBox(W.DropButton(s.panel, CONTROL_X + DROP_W - nextX, function(_, root) ConfigUI.ShowNextMenu(root) end),
		L["Show next consumable"], OUTLINE_TEXT)
	s:Row(L["Show next consumable"], o.showNext, nextX)
	o.bindKey = KeyBinder(s.panel, REBUFF_COMMAND, DROP_W, L["Rebuff key binding"])
	s:Row(L["Key"], o.bindKey)
	o.rebuffConfirm = s:Check(W.ExplainBox(W.Check(s.panel, L["Confirm first use outside instances"], function(checked)
		ns.settings.rebuffConfirmWorld = checked
	end), L["Confirm first use outside instances"], L["The button, its key and a click on a line of the tracker: the first press only asks."]))
	o.flaskAfter = s:Check(W.Check(s.panel, L["Flask after the meal (else while eating)"], function(checked)
		ns.settings.flaskAfterMeal = checked
		ns.Rebuff.Refresh()
	end))
	s:Sep(L["Position"])
	o.rebuffPlace = W.DropButton(s.panel, DROP_W, ConfigUI.RebuffPlacementMenu)
	s:Row(L["Placement"], o.rebuffPlace)
	o.anchor = W.DropButton(s.panel, DROP_W, ChoiceMenu("rebuffAnchor", LOOK_CHOICES.rebuffAnchor))
	s:Row(L["Side of the tracker"], o.anchor)
	o.align = W.DropButton(s.panel, DROP_W, ConfigUI.AlignMenu)
	s:Row(L["Alignment"], o.align)
	o.offsetX = LookSlider(s.panel, "rebuffOffsetX", -200, 200, 1, function(v) return string.format("%d px", v) end)
	s:Row(L["Horizontal offset"], o.offsetX)
	o.offsetY = LookSlider(s.panel, "rebuffOffsetY", -200, 200, 1, function(v) return string.format("%d px", v) end)
	s:Row(L["Vertical offset"], o.offsetY)
	o.rebuffLock = s:Check(W.LockBox(s.panel, L["Lock rebuff button"], function(checked)
		ns.settings.rebuffLocked = checked
		ConfigUI.RefreshSettings()
	end, function() return ns.Rebuff.LockGreyed() or ns.ButtonHidden() and L["Rebuff button hidden"] or nil end))
	o.rebuffResetPos = W.Button(s.panel, L["Reset position"], 120, 22)
	o.rebuffResetPos:SetPoint("LEFT", o.rebuffLock, "LEFT", CONTROL_X + DROP_W - 120 - 8, 0)
	o.rebuffResetPos:SetScript("OnClick", function() ns.Rebuff.ResetPosition() end)
	s:Sep(L["Appearance"])
	o.size = LookSlider(s.panel, "rebuffSize", 24, 80, 2, function(v) return string.format("%d px", math.floor(v + 0.5)) end)
	s:Row(L["Size"], o.size)
	o.header = s:Check(W.ExplainBox(Look(s.panel, L["Show header"], "rebuffHeader"), L["Show header"], ConfigUI.HEADER_TEXT))
	o.preview = s:Check(W.ExplainBox(Look(s.panel, L["Show upcoming"], "rebuffPreview"), L["Show upcoming"], ConfigUI.UPCOMING_TEXT))
	o.rebuffReset = s:Reset(ResetMenu("rebuff", L["rebuff button"],
		L["Size, side of the tracker, alignment, offsets, header, upcoming consumable icon, floating position."],
		L["Its appearance and position, and what shows the next consumable, asking outside instances, placement and lock. The key stays bound."]))
	o.rebuffHelp = s:Help(L["One button, or its key, for all the rebuffs: each press uses the next consumable to rebuff, out of combat."],
		L["The order of a preset: the arrow at the bottom of the Presets tab."],
		L["Without the header, a right-drag moves the button, and its settings are only here."])
	y = s:Done()

	-- Craft or buy: its size and where it sits (its cog has the same)
	s = Section(content, L["Craft or buy"], y, sw)
	o.sections.craft = s
	o.below[#o.below + 1] = s
	o.craftPlace = W.DropButton(s.panel, DROP_W, function(_, root) ns.CraftUI.PlacementMenu(_, root) end)
	s:Row(L["Placement"], o.craftPlace)
	o.craftScale = W.Slider(s.panel, DROP_W, 0.5, 2, 0.05, function() return ns.CraftUI.GetScale() end,
		function(v) ns.CraftUI.SetScale(v) end,
		function(v) return string.format("%d%%", math.floor(v * 100 + 0.5)) end)
	s:Row(L["Scale"], o.craftScale)
	o.craftReset = s:Reset(ResetMenu("craft", L["Craft or buy"], L["Size and placement (under the tracker)."]))
	o.craftHelp = s:Help(L["Buy a consumable or craft it: what each costs, what you can make, the reagents to buy."],
		L["Opened by a click on a line of the tracker while preparing at the auction house, or from a consumable's menu in the Presets tab."],
		L["Under the tracker, it takes its width; dragged, it stays where you put it."])
	y = s:Done()

	-- the window beside the bank and the mailbox
	s = Section(content, L["Bank and mail"], y, sw)
	o.sections.transfer = s
	o.below[#o.below + 1] = s
	s:Sep(L["Placement"])
	o.bankPlace = W.DropButton(s.panel, DROP_W, function(_, root) ns.TransferUI.PlacementMenu(root, "bank") end)
	s:Row(L["Bank window"], o.bankPlace)
	o.mailPlace = W.DropButton(s.panel, DROP_W, function(_, root) ns.TransferUI.PlacementMenu(root, "mail") end)
	s:Row(L["Mail window"], o.mailPlace)
	s:Sep(L["Mail"])
	o.bankAlt = W.DropButton(s.panel, DROP_W, function(_, root) ConfigUI.BankAltMenu(root) end)
	s:Row(L["Bank alt"], o.bankAlt)
	s:Sep(L["Appearance"])
	o.transferLines = W.DropButton(s.panel, DROP_W, function(_, root) ns.TransferUI.LinesMenu(_, root) end)
	s:Row(L["Lines"], o.transferLines)
	o.transferScale = W.Slider(s.panel, DROP_W, 0.5, 2, 0.05, function() return ns.TransferUI.GetScale() end,
		function(v) ns.TransferUI.SetScale(v) end,
		function(v) return string.format("%d%%", math.floor(v * 100 + 0.5)) end)
	s:Row(L["Scale"], o.transferScale)
	o.transferReset = s:Reset(ResetMenu("transfer", L["Bank and mail"], L["Size, lines and placement (beside its window)."]))
	o.transferHelp = s:Help(L["Beside the bank or the mailbox: what a preset lacks to take, what is past its counts to put away."],
		L["Bank alt: the default recipient of the mails, for this character. Without one, you type it yourself."],
		L["It shows with the bank or the mailbox, on the preset with something to do here; its dash minimizes it."])
	y = s:Done()

	o.content, o.contentH = content, y - 6 -- no empty space under the last section
	content:SetHeight(o.contentH)
	ConfigUI.CreateDrawer(f, page, o)
	return page
end

-- The two buttons that center the compact tracker. fight: one begins (the game
-- tells it just before it counts as one).
function ConfigUI.SyncCenter(fight)
	local o = ConfigUI.options
	local on = not fight and not ns.TrackerUI.CenterGreyed()
	o.centerH:SetEnabled(on)
	o.centerV:SetEnabled(on)
	local shade = on and 1 or 0.5
	o.centerH.rowLabel:SetTextColor(shade, shade, shade)
end

-- The compact layout's settings shown or hidden: the tracker's section as tall
-- as needed, those under it moved along.
function ConfigUI.FitCompact()
	local o, on = ConfigUI.options, ns.Look().compact and true or false
	if o.compactFit == on then return end
	o.compactFit = on
	local more = on and o.compactBox:GetHeight() or 0
	o.compactBox:SetShown(on)
	o.trackerPanel:SetHeight(o.trackerH + more)
	for _, s in ipairs(o.below) do s.heading:SetPoint("TOPLEFT", o.content, "TOPLEFT", 10, -s.top - more) end
	o.content:SetHeight(o.contentH + more)
end

-- The previews, in a drawer beside the window's right edge (shown with the
-- Settings tab, it is a child of the page): the tracker with sample lines,
-- then the rebuff button. They do not scroll with the settings.
function ConfigUI.CreateDrawer(f, page, o)
	local d = W.TipWindow(CreateFrame("Frame", nil, page, "BackdropTemplate"))
	o.drawer = d
	d:SetPoint("TOPLEFT", f, "TOPRIGHT", -2, -24)
	d:SetHeight((tonumber(f:GetHeight()) or HEIGHT) - 30)
	d:SetWidth(DRAWER_W)
	d:EnableMouse(true)
	if d.SetBackdrop then
		d:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
		d:SetBackdropColor(0.05, 0.05, 0.05, 0.92)
		d:SetBackdropBorderColor(0.5, 0.5, 0.5, 0.9)
	end
	ns.Skin.Track("frame", d)
	local room = DRAWER_W - 24
	d.lines = {}
	-- an unscaled holder for each preview: the anchor offsets of a scaled
	-- frame are scaled too
	local function Holder(anchor, rel, x, y)
		local h = CreateFrame("Frame", nil, d)
		h:SetSize(1, 1)
		h:SetPoint("TOPLEFT", anchor, rel, x, y)
		return h
	end
	o.trackerCaption = W.Heading(d, L["Tracker"])
	o.trackerCaption:SetPoint("TOPLEFT", d, "TOPLEFT", 12, -12)
	o.trackerCaption.line:SetWidth(room)
	d.lines[#d.lines + 1] = o.trackerCaption.line
	o.trackerScale = W.Text(d, "GameFontDisableSmall")
	o.trackerScale:SetPoint("LEFT", o.trackerCaption, "RIGHT", 8, 0)
	o.trackerPreview = ns.TrackerUI.CreatePreview(d)
	o.trackerPreview:SetPoint("TOPLEFT", Holder(o.trackerCaption, "BOTTOMLEFT", 0, -10), "TOPLEFT", 0, 0)
	o.rebuffCaption = W.Heading(d, L["Rebuff button"])
	o.rebuffCaption:SetPoint("TOPLEFT", o.trackerPreview, "BOTTOMLEFT", 0, -18)
	o.rebuffCaption.line:SetWidth(room)
	d.lines[#d.lines + 1] = o.rebuffCaption.line
	o.rebuffPreview = ns.Rebuff.CreatePreview(d)
	o.rebuffPreview:SetPoint("TOPLEFT", Holder(o.rebuffCaption, "BOTTOMLEFT", 0, -10), "TOPLEFT", 0, 0)
	return d
end

function ConfigUI.RefreshSettings()
	local o = ConfigUI.options
	if not o then return end
	local s, look = ns.settings, ns.Look()
	-- item picker
	local names = {}
	local roles = ns.Catalog.ActiveRoles()
	for _, r in ipairs(ns.Catalog.ROLES) do if roles[r.key] then names[#names + 1] = r.label end end
	o.roles:SetText(ns.char.roles == nil and L["My talents"] or (#names > 0 and table.concat(names, ", ") or L["nothing"]))
	o.showAll:SetChecked(ns.char.showAll)
	o.minimap:SetChecked(not (ns.settings.minimap and ns.settings.minimap.hide))
	o.bankAlt:SetText(ConfigUI.BankAltText())
	o.lower:SetChecked(ns.char.allLevels)
	o.lower:SetEnabled(not ns.char.showAll) -- "Show all" includes the lower ranks
	-- tracker
	o.trackerShown:SetChecked(not ns.TrackerHidden())
	for lock, key in pairs({ [o.lock] = "trackerLocked", [o.compactLock] = "compactLocked" }) do
		lock:SetChecked(s[key])
		lock:SetEnabled(not ns.TrackerUI.LockGreyed())
	end
	o.clickThrough:SetChecked(look.clickThrough)
	o.compactLock:SetShown(look.compact and true or false)
	o.hideInCombat:SetChecked(look.hideInCombat)
	o.grow:SetText(look.grow == "up" and L["Up"] or L["Down"])
	-- compact: its own direction, no title, no bottom line
	o.grow:SetEnabled(not look.compact)
	o.showTitle:SetEnabled(not look.compact)
	o.shopCapital:SetEnabled(not look.compact)
	o.hideNoPreset:SetChecked(s.hideNoPreset)
	local minimum = s.refreshMin or 120
	o.warn:SetText((SHARE_LABEL[s.refreshShare or 12] or ("1/" .. (s.refreshShare or 12)))
		.. (minimum > 0 and L[", min %d min"]:format(math.floor(minimum / 60)) or ""))
	o.bg:Refresh()
	o.prepBg:Refresh()
	o.border:Refresh()
	o.borderShown:SetChecked(look.borderShown)
	-- EllesmereUI look: the tracker's panel comes from its theme
	local skinned = ns.Skin.On()
	o.bg:SetEnabled(not skinned)
	o.prepBg:SetEnabled(not skinned)
	o.border:SetEnabled(not skinned)
	o.borderShown:SetEnabled(not skinned)
	o.scale:Refresh()
	o.width:Refresh()
	o.showTitle:SetChecked(look.showTitle)
	o.onlyDue:SetChecked(look.onlyDue)
	o.compact:SetChecked(look.compact)
	ConfigUI.FitCompact()
	ConfigUI.SyncCenter()
	for _, k in ipairs({ "compactSize", "compactGapX", "compactGapY", "compactPerLine" }) do o[k]:Refresh() end
	o.compactPerLine.rowLabel:SetText(ns.TrackerUI.ByColumn(look) and L["Icons per column"] or L["Icons per row"])
	for _, k in ipairs({ "compactDir", "compactTime" }) do o[k]:SetText(ChoiceText(k)) end
	for _, k in ipairs({ "compactSweep", "compactStock" }) do o[k]:SetChecked(look[k]) end
	o.prepLines:SetText(ChoiceText("prepLines"))
	o.shopCapital:SetChecked(not look.shopCapitalOnly)
	-- rebuff button
	local tracker = s.rebuffPlacement == "tracker"
	for _, c in ipairs(SHOW_NEXT) do if c[1] == ns.ShowNext() then o.showNext:SetText(c[2]) end end
	o.rebuffPlace:SetText(W.DockedText(tracker))
	o.anchor:SetText(ChoiceText("rebuffAnchor"))
	o.align:SetText(AlignText())
	o.offsetX:Refresh()
	o.offsetY:Refresh()
	for _, k in ipairs({ "anchor", "align", "offsetX", "offsetY" }) do o[k]:SetEnabled(tracker) end
	o.rebuffConfirm:SetChecked(s.rebuffConfirmWorld ~= false)
	o.flaskAfter:SetChecked(s.flaskAfterMeal ~= false)
	o.rebuffLock:SetChecked(s.rebuffLocked)
	o.rebuffLock:SetEnabled(not ns.ButtonHidden() and not tracker)
	o.rebuffResetPos:SetEnabled(not tracker)
	o.size:Refresh()
	o.header:SetChecked(look.rebuffHeader)
	o.preview:SetChecked(look.rebuffPreview)
	o.bindKey:Refresh()
	o.lightKey:Refresh()
	-- craft or buy
	o.craftPlace:SetText(W.DockedText(s.craftPos == nil, true))
	o.bankPlace:SetText(W.DockedText(ns.TransferUI.Docked("bank"), true))
	o.mailPlace:SetText(W.DockedText(ns.TransferUI.Docked("mail"), true))
	o.craftScale:Refresh()
	o.transferLines:SetText(ns.TransferUI.LinesText())
	o.transferScale:Refresh()
	-- style
	local why = ns.Skin.Unavailable()
	o.style:SetText(ns.Skin.Wanted() and "EllesmereUI" or L["Classic"])
	o.style:SetEnabled(why == nil or ns.Skin.Wanted())
	o.reload:SetShown(o.needReload and true or false)
	-- the button shares the dropdown's room (beside it, it went past the
	-- panel, under the scroll bar)
	o.style:SetWidth(o.needReload and DROP_W - 106 or DROP_W)
	if o.needReload then
		o.styleHint:SetText(L["Back to the classic look after a reload (EllesmereUI's painting cannot be undone in place)."])
	elseif why then
		o.styleHint:SetText(why .. (ns.Skin.Wanted() and L[": the classic look is used meanwhile."] or "."))
	elseif ns.Skin.Wanted() then
		o.styleHint:SetText(L["Windows, tracker and rebuff button follow your EllesmereUI theme, live color changes included. The tracker's background and border come from it."])
	else
		o.styleHint:SetText(L["EllesmereUI is installed: its look can dress this addon's windows, tracker and rebuff button."])
	end
	ConfigUI.RefreshPreviews()
end

-- The previews beside the settings: the
-- tracker with sample lines, the rebuff button.
-- A previews' drawer is as tall as the window, or taller when its previews
-- need it (a short window): need = the height of its content.
function ConfigUI.FitDrawer(d, need)
	local f = ConfigUI.frame
	if not (f and d) then return end
	if need then d.need = need end
	local room = (tonumber(f:GetHeight()) or HEIGHT) - 30
	local h = math.max(room, d.need or 0)
	d:ClearAllPoints()
	d:SetPoint("TOPLEFT", f, "TOPRIGHT", -2, -24)
	d:SetHeight(h)
	-- kept on screen, the part under the window included
	if d:IsVisible() and f.SetClampRectInsets and not f.isSizing then f:SetClampRectInsets(0, ConfigUI.DrawerWidth(d), 0, -(h - room)) end
end

function ConfigUI.DrawerWidth(d)
	return d and tonumber(d:GetWidth()) or DRAWER_W
end

-- A previews' drawer as wide as the tracker's preview at its scale when that
-- is above 100% (DRAWER_W else), up to DRAWER_MAX and the screen's right
-- edge. Its lines and notes (d.lines) follow. Returns the room for the
-- previews.
function ConfigUI.WidenDrawer(d, previewW)
	local f = ConfigUI.frame
	local scale = ns.Look().scale or 1
	local w = DRAWER_W
	if scale > 1 then
		w = math.min(DRAWER_MAX, (tonumber(previewW) or 0) * scale + 24)
		local right, screen = f and tonumber(f:GetRight()), tonumber(UIParent:GetRight())
		if right and screen then w = math.min(w, screen - right + 2) end
		w = math.floor(math.max(DRAWER_W, w) + 0.5)
	end
	if w ~= tonumber(d:GetWidth()) then
		d:SetWidth(w)
		for _, line in ipairs(d.lines or {}) do line:SetWidth(w - 24) end
	end
	-- the window's clamp insets follow in FitDrawer, called after
	return w - 24
end

local HEADING_H = 14
function ConfigUI.RefreshPreviews()
	local o = ConfigUI.options
	if not o or not ConfigUI.frame or not ConfigUI.frame:IsShown() or ConfigUI.page ~= PAGE_SETTINGS then return end
	-- tracker and rebuff button
	ns.TrackerUI.DrawPreview(o.trackerPreview, DRAWER_W - 24)
	local room = ConfigUI.WidenDrawer(o.drawer, o.trackerPreview:GetWidth())
	local scale = ns.TrackerUI.FitPreview(o.trackerPreview, room)
	local real = ns.Look().scale or 1
	o.trackerScale:SetText(scale < real - 0.01 and L["(shown at %d%%)"]:format(math.floor(scale * 100 + 0.5)) or "")
	local rebuffH = ns.Rebuff.DrawPreview(o.rebuffPreview, room) or 0
	local trackerH = (tonumber(o.trackerPreview:GetHeight()) or 0) * scale
	ConfigUI.FitDrawer(o.drawer, 12 + HEADING_H + 10 + trackerH + 18 + HEADING_H + 10 + rebuffH + 16)
end

-------------------------------------------------------------------------------
-- The version panel: a click on the title or its version (or /prep
-- about) opens it under the bar. What the addon is, and the contacts to copy
-- (the game opens no browser). Closed by a click elsewhere, Escape, or the
-- title again.
-------------------------------------------------------------------------------
local ABOUT_W, ABOUT_PAD, ABOUT_ICON = 340, 14, 18

-- A text in a box, read-only: a click selects it all, what is typed is undone.
local function ReadOnlyBox(parent, value)
	local box = ns.Skin.Track("editbox", CreateFrame("EditBox", nil, parent, "InputBoxTemplate"))
	box:SetHeight(20)
	box:SetAutoFocus(false)
	box:SetText(value)
	box:SetCursorPosition(0)
	local function SelectAll(self) self:HighlightText() end
	box:SetScript("OnEditFocusGained", SelectAll)
	box:SetScript("OnMouseUp", SelectAll) -- the click's own cursor unselected it
	box:SetScript("OnEditFocusLost", function(self) self:HighlightText(0, 0) end)
	box:SetScript("OnTextChanged", function(self)
		if self:GetText() ~= value then self:SetText(value); SelectAll(self) end
	end)
	box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	box:SetScript("OnEscapePressed", function() ConfigUI.HideAbout() end)
	return box
end

-- Escape closes what is on top alone: the version panel, then the Order
-- drawer, then the window. One of them at a time in the game's list (no
-- keyboard capture, which combat restricts).
local ESCAPE = { PreparedAbout = true, PreparedOrder = true, ShConsumsConfig = true }
function ConfigUI.FitEscape()
	local f = ConfigUI.frame
	if not f then return end
	local top = (f.about and f.about:IsVisible() and "PreparedAbout") or (ns.OrderUI.Shown() and "PreparedOrder") or "ShConsumsConfig"
	for i, name in ipairs(UISpecialFrames) do
		if ESCAPE[name] then UISpecialFrames[i] = top; return end
	end
end

local function CreateAbout(f)
	local a = CreateFrame("Frame", "PreparedAbout", f, "BackdropTemplate")
	f.about = a
	a:Hide()
	a:SetFrameStrata("DIALOG")
	a:SetWidth(ABOUT_W)
	a:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -24)
	a:EnableMouse(true)
	if a.SetBackdrop then
		a:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
		a:SetBackdropColor(0.05, 0.05, 0.05, 0.97)
		a:SetBackdropBorderColor(1, 0.82, 0, 0.9)
	end
	ns.Skin.Track("frame", a)

	a.icon = a:CreateTexture(nil, "ARTWORK")
	a.icon:SetSize(36, 36)
	a.icon:SetPoint("TOPLEFT", a, "TOPLEFT", ABOUT_PAD, -ABOUT_PAD)
	a.icon:SetTexture(ns.ICON)
	a.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	a.title = W.Text(a, "GameFontNormalLarge", ns.DISPLAY_NAME .. " " .. W.Color("ffffff", "v" .. ns.VERSION))
	a.title:SetPoint("TOPLEFT", a.icon, "TOPRIGHT", 10, -2)
	a.author = W.Text(a, "GameFontDisableSmall", L["Author: %s"]:format(ns.AUTHOR))
	a.author:SetPoint("TOPLEFT", a.title, "BOTTOMLEFT", 0, -3)

	local function Line(template, text, above, gap)
		local fs = W.Text(a, template, text)
		fs:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -gap)
		fs:SetWidth(ABOUT_W - 2 * ABOUT_PAD)
		fs:SetJustifyH("LEFT")
		return fs
	end
	-- a contact on one line: its logo (named by its tooltip), its box
	local function Contact(name, logo, value, above, gap)
		local icon = CreateFrame("Frame", nil, a)
		icon:SetSize(ABOUT_ICON, ABOUT_ICON)
		icon:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -gap)
		icon:EnableMouse(true)
		icon.texture = icon:CreateTexture(nil, "ARTWORK")
		icon.texture:SetAllPoints()
		icon.texture:SetTexture("Interface\\AddOns\\Prepared\\Media\\" .. logo)
		icon:SetScript("OnEnter", function(self)
			W.TipOpen(self)
			GameTooltip:SetText(name)
			W.TipShow()
		end)
		icon:SetScript("OnLeave", function() GameTooltip:Hide() end)
		local box = ReadOnlyBox(a, value)
		box:SetPoint("LEFT", icon, "RIGHT", 12, 0) -- the box's art sticks out on its left
		box:SetWidth(ABOUT_W - 2 * ABOUT_PAD - ABOUT_ICON - 12)
		box.icon = icon
		return box
	end
	a.desc = Line("GameFontHighlight", L["Consumables checklist & one-button rebuff"], a.icon, 10)
	a.discord = Contact("Discord", "discord.tga", ns.DISCORD, a.desc, 12)
	a.github = Contact("GitHub", "github.tga", ns.GITHUB, a.discord.icon, 8)
	a.copyHint = Line("GameFontDisableSmall", L["Click a box to select its text, then Ctrl+C to copy."], a.github.icon, 10)
	a.feedback = Line("GameFontNormalSmall", L["Bugs, ideas: Discord or GitHub issues"], a.copyHint, 8)

	-- as tall as its texts, measured again once drawn
	local function TextHeight(fs, default) return tonumber(fs:GetStringHeight()) or default end
	function a:Fit()
		self:SetHeight(ABOUT_PAD + 36 + 10 + TextHeight(self.desc, 14) + 12 + ABOUT_ICON + 8 + ABOUT_ICON
			+ 10 + TextHeight(self.copyHint, 12) + 8 + TextHeight(self.feedback, 12) + ABOUT_PAD)
	end
	a:SetScript("OnShow", function(self)
		ConfigUI.FitEscape()
		self:RegisterEvent("GLOBAL_MOUSE_DOWN")
		self:Fit()
		C_Timer.After(0, function() self:Fit() end)
		f.versionBtn:Light()
	end)
	a:SetScript("OnHide", function(self)
		self:UnregisterEvent("GLOBAL_MOUSE_DOWN")
		ConfigUI.FitEscape()
		self.discord:ClearFocus()
		self.github:ClearFocus()
		f.versionBtn:Light()
	end)
	-- a click elsewhere, which still does what it does there; on the
	-- title, its own click closes
	a:SetScript("OnEvent", function(self)
		if not self:IsMouseOver() and not f.versionBtn:IsMouseOver() then self:Hide() end
	end)
	return a
end

function ConfigUI.HideAbout()
	local a = ConfigUI.frame and ConfigUI.frame.about
	if a then a:Hide() end
end

function ConfigUI.ShowAbout()
	local f = ConfigUI.Create()
	f:Show()
	GameTooltip:Hide()
	local a = f.about or CreateAbout(f)
	a:Show()
end

function ConfigUI.ToggleAbout()
	local a = ConfigUI.frame and ConfigUI.frame.about
	if a and a:IsShown() then a:Hide() else ConfigUI.ShowAbout() end
end

function ConfigUI.Show() ConfigUI.Create():Show() end
-- The Presets tab, from the tracker's title (closed when already shown).
-- id: the preset to show selected (the tracker's, from its title); a
-- second click on the same one closes the window.
function ConfigUI.OpenPresets(id)
	local f = ConfigUI.Create()
	if f:IsShown() and ConfigUI.page == 1 and (not id or id == ConfigUI.selected) then return f:Hide() end
	if id then ConfigUI.selected = id end
	f:Show()
	ConfigUI.SelectPage(1)
end
-- The Settings tab, from a window's cog (Settings).
-- A heading lit for a moment: the last sections cannot come up to the top.
-- right: the band goes as far as its right edge (a box and its label), held
-- longer (an option looked for).
local function Light(o, heading, right)
	local glow = o.glow
	if not glow then
		glow = CreateFrame("Frame", nil, o.content)
		o.glow = glow
		glow:SetFrameLevel((tonumber(o.content:GetFrameLevel()) or 1) + 10)
		local band = glow:CreateTexture(nil, "OVERLAY")
		band:SetAllPoints()
		band:SetColorTexture(1, 0.82, 0, 0.35)
		glow.fade = glow:CreateAnimationGroup()
		local alpha = glow.fade:CreateAnimation("Alpha")
		alpha:SetFromAlpha(1); alpha:SetToAlpha(0)
		alpha:SetDuration(1.2)
		glow.alpha = alpha
		glow.fade:SetScript("OnFinished", function() glow:Hide() end)
	end
	glow.alpha:SetStartDelay(right and 1.5 or 0.4)
	glow:ClearAllPoints()
	glow:SetPoint("TOPLEFT", heading, "TOPLEFT", -4, 3)
	if right then
		glow:SetPoint("BOTTOM", heading, "BOTTOM", 0, -3)
		glow:SetPoint("RIGHT", right, "RIGHT", 4, 0)
	else
		glow:SetPoint("BOTTOMRIGHT", heading, "BOTTOMRIGHT", 4, -3)
	end
	glow:Show()
	glow.fade:Stop()
	glow.fade:Play()
end

-- The Settings tab, scrolled to a section ("tracker", "compact", "rebuff",
-- "craft", "transfer"), or to its top. option: a box of that section (a key of
-- ConfigUI.options), lit with its label instead of the heading.
function ConfigUI.OpenSettings(section, option)
	ConfigUI.Create():Show()
	ConfigUI.SelectPage(PAGE_SETTINGS)
	local o = ConfigUI.options
	local s, at = o.sections[section], 0
	if s then
		at = s.top
		-- those under the compact layout's settings, moved along (FitCompact)
		for _, below in ipairs(o.below) do
			if below == s and o.compactBox:IsShown() then at = at + o.compactBox:GetHeight() end
		end
		at = math.max(0, math.min(at - 4, o.content:GetHeight() - (tonumber(o.scroll:GetHeight()) or 0)))
	end
	local function Set() o.scroll.scrollTarget = at; o.scroll:SetVerticalScroll(at) end
	-- the first time, the page is measured by the game at the next frame
	if o.scroll.UpdateScrollChildRect then o.scroll:UpdateScrollChildRect() end
	Set()
	C_Timer.After(0, Set)
	local box = option and o[option]
	if box then Light(o, box, box.label or box)
	elseif s then Light(o, s.heading) elseif o.glow then o.glow:Hide() end
end
function ConfigUI.Toggle()
	local f = ConfigUI.Create()
	if f:IsShown() then f:Hide() else f:Show() end
end

local refreshSoon = ns.Debounce(0.1, function() ConfigUI.Refresh() end, "config window refresh")
function ConfigUI.OnLogin()
	ns.Presets.Listen(refreshSoon)
	ns.Stock.Listen(refreshSoon)
	ns.Context.Listen(refreshSoon)
	ns.Tracker.OnHands(refreshSoon) -- the costs: a stone for each hand it goes on
	ns.On("GET_ITEM_INFO_RECEIVED", refreshSoon)
	ns.On("PLAYER_TALENT_UPDATE", refreshSoon) -- the trees named in the activation
	ns.On("UPDATE_BINDINGS", refreshSoon) -- changed in the game's window too
end
ns.RegisterModule(ConfigUI)
