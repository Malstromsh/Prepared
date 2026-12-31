-- Minimal fake WoW API to run ShConsums out of game (Lua 5.1).
-- WOW.* lets tests drive the game state.
WOW = {
	now = 1000, timers = {}, frames = {}, chat = {},
	state = {
		combat = false, raid = false, party = false,
		zone = "Searing Gorge", mapID = 1427, instance = nil, -- { id=, name=, type=, max= }
		bags = {},    -- [itemID] = count
		bank = {},    -- [itemID] = count
		bankCountsWhenClosed = false,
		auras = {},   -- [spellID] = { expirationTime=, icon=, name= }
		weapon = {},  -- mh/oh = { left = ms, id = enchantID }
		secretAuras = false,
		specs = 1, spec = 1, -- talent sets owned (2: dual spec bought), the active one
		specPoints = { { 0, 31, 0 }, { 0, 0, 0 } }, -- points per tree of each set
	},
	maps = {
		[947] = { "Azeroth", 1, 0 }, [1415] = { "Eastern Kingdoms", 2, 947 }, [1427] = { "Searing Gorge", 3, 1415 },
		[1445] = { "Dustwallow Marsh", 3, 1414 }, [1414] = { "Kalimdor", 2, 947 },
	},
	items = {},
	className = "Druid", class = "DRUID", classID = 11,
}
local S = WOW.state

function WOW.Fire(event, ...)
	for _, f in ipairs(WOW.frames) do
		local on = f.events[event] -- true, or the only unit it is registered for
		if on and (on == true or on == (...)) and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
	end
end
function WOW.Advance(seconds)
	local target = WOW.now + seconds
	while true do
		table.sort(WOW.timers, function(a, b) return a.at < b.at end)
		local t = WOW.timers[1]
		if not t or t.at > target then break end
		table.remove(WOW.timers, 1)
		WOW.now = t.at
		t.fn()
	end
	WOW.now = target
end
function WOW.GoTo(mapID, instance)
	S.mapID = mapID
	S.zone = WOW.maps[mapID] and WOW.maps[mapID][1] or "?"
	S.instance = instance
	WOW.Fire("ZONE_CHANGED_NEW_AREA")
	WOW.Advance(1)
end

local SECRET = setmetatable({}, { __tostring = function() error("secret value used as string") end })
WOW.SECRET = SECRET
function issecretvalue(v) return v == SECRET end

function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function GetTime() return WOW.now end
function time() return 1764212400 + math.floor(WOW.now) end
function date(fmt, t) return os.date(fmt, t or time()) end
function UnitName() return "Chat-Bite" end
function GetUnitSpeed() return WOW.state.speed or 0, 7, 7, 4.7 end
function GetRealmName() return "Bite" end
function UnitGUID() return WOW.state.guid or "Player-1-0000001" end
function UnitClass() return WOW.className, WOW.class, WOW.classID end
function IsPlayerSpell(id) return (S.spells or {})[id] or false end
function IsInRaid() return S.raid end
function IsInGroup() return S.party or S.raid end
function InCombatLockdown() return S.combat end
function UnitAffectingCombat() return S.combat end
function IsShiftKeyDown() return WOW.shift or false end
function IsAltKeyDown() return WOW.alt or false end
function IsControlKeyDown() return WOW.ctrl or false end
WOW.bindings, WOW.bindingsSaved = {}, 0
function SetBinding(key, command) WOW.bindings[key] = command end
function GetBindingAction(key) return WOW.bindings[key] or "" end
function GetBindingKey(command)
	local keys = {}
	for k, c in pairs(WOW.bindings) do if c == command then keys[#keys + 1] = k end end
	table.sort(keys)
	return unpack(keys)
end
function GetCurrentBindingSet() return 2 end
function SaveBindings() WOW.bindingsSaved = WOW.bindingsSaved + 1 end
function GetNumSpecGroups() return S.specs end
C_SpecializationInfo = {
	GetActiveSpecGroup = function() return S.spec end,
	GetCombatConfigIDForSpecGroup = function(spec) if S.specPoints[spec] then return 100 + spec end end,
}
-- one trait tree, the class's three trees as its node groups (not in order)
C_Traits = {
	GetConfigInfo = function(config) return { ID = config, treeIDs = { 7 } } end,
	GetGroupDisplayInfoByTreeID = function()
		return { { groupID = 73, orderIndex = 3, displayName = "Restoration" }, { groupID = 71, orderIndex = 1, displayName = "Balance" },
			{ groupID = 72, orderIndex = 2, displayName = "Feral Combat" } }
	end,
	GetGroupCurrencyInfo = function(config, ids)
		local out = {}
		for i, id in ipairs(ids) do
			out[i] = { traitNodeGroupID = id, currencyInfos = { { spent = S.specPoints[config - 100][id - 70] } } }
		end
		return out
	end,
}
-- no GetNumTalentTabs / GetTalentTabInfo: Forever has neither
-- the talent window's names of the two sets (Forever's GlobalStrings)
DUAL_SPEC_PRIMARY, DUAL_SPEC_SECONDARY = "Primary", "Secondary"
TALENT_SPEC_PRIMARY, TALENT_SPEC_SECONDARY = "Primary Talents", "Secondary Talents"
function GetRealZoneText(id) return nil end
function GetInstanceInfo()
	if S.instance then return S.instance.name, S.instance.type or "party", 1, "", S.instance.max or 5, 0, false, S.instance.id end
	return S.zone, "none", 0, "", 0, 0, false, 0
end
C_Map = {
	GetBestMapForUnit = function() if S.instance then return nil end return S.mapID end,
	GetMapInfo = function(id)
		local m = WOW.maps[id]
		if m then return { mapID = id, name = m[1], mapType = m[2], parentMapID = m[3] } end
	end,
}
C_Timer = { After = function(sec, fn) table.insert(WOW.timers, { at = WOW.now + sec, fn = fn }) end }
function hooksecurefunc(t, name, fn)
	if type(t) == "string" then t, name, fn = _G, t, name end
	local orig = t[name]
	t[name] = function(...) local r = { orig(...) }; fn(...); return unpack(r) end
end

C_Item = {
	GetItemNameByID = function(id) return WOW.items[id] and WOW.items[id].name end,
	GetItemIconByID = function(id) return 1000 + id end,
	RequestLoadItemDataByID = function() end,
	GetItemCount = function(id, includeBank)
		local n = S.bags[id] or 0
		if includeBank and (WOW.bankOpen or S.bankCountsWhenClosed) then n = n + (S.bank[id] or 0) end
		return n
	end,
	GetItemMaxStackSizeByID = function(id) return WOW.items[id] and WOW.items[id].stack end,
	GetItemSpell = function(id) local it = WOW.items[id]; if it then return it.spell, it.spellID end end,
	-- the game's item data: any id under 100000 exists here
	GetItemInfoInstant = function(id) if tonumber(id) and tonumber(id) < 100000 then return id end end,
}
function GetWeaponEnchantInfo()
	local mh, oh = S.weapon.mh, S.weapon.oh
	return mh ~= nil, mh and mh.left, 0, mh and mh.id, oh ~= nil, oh and oh.left, 0, oh and oh.id
end
C_UnitAuras = {
	GetPlayerAuraBySpellID = function(id)
		local a = S.auras[id]
		if not a then return nil end
		if S.secretAuras then return { expirationTime = SECRET } end
		return { spellId = id, expirationTime = a.expirationTime, duration = a.duration, icon = a.icon, name = a.name }
	end,
	GetAuraDataByIndex = function(_, i)
		local list = {}
		for id, a in pairs(S.auras) do list[#list + 1] = { spellId = id, expirationTime = a.expirationTime, duration = a.duration, icon = a.icon, name = a.name } end
		table.sort(list, function(x, y) return x.spellId < y.spellId end)
		return list[i]
	end,
}

-- Frames: explicit behaviour for what tests inspect, a permissive stub for
-- everything else.
local Stub
Stub = setmetatable({}, { __call = function() return Stub end, __index = function() return Stub end })
WOW.Stub = Stub
local FrameMT = { __index = function(t, k) if type(k) == "string" and k:match("^%u") then return Stub end end }
local function NewObject(kind, name, parent)
	local f = setmetatable({ kind = kind, events = {}, scripts = {}, shown = true, checked = false, enabled = true, parent = parent }, FrameMT)
	function f:RegisterEvent(e) self.events[e] = true end
	function f:RegisterUnitEvent(e, unit) self.events[e] = unit end
	function f:UnregisterEvent(e) self.events[e] = nil end
	function f:SetScript(k, fn) self.scripts[k] = fn end
	function f:GetScript(k) return self.scripts[k] end
	function f:HookScript(k, fn) local prev = self.scripts[k]; self.scripts[k] = function(...) if prev then prev(...) end fn(...) end end
	function f:Click(button) if self.scripts.OnClick then self.scripts.OnClick(self, button or "LeftButton") end end
	function f:Show() local was = self.shown; self.shown = true; if not was and self.scripts.OnShow then self.scripts.OnShow(self) end end
	function f:Hide() local was = self.shown; self.shown = false; if was and self.scripts.OnHide then self.scripts.OnHide(self) end end
	function f:IsShown() return self.shown end
	function f:IsVisible()
		local p = self
		while p do if p.shown == false then return false end p = p.parent end
		return true
	end
	function f:SetShown(v) if v then self:Show() else self:Hide() end end
	function f:SetParent(p) self.parent = p end
	function f:GetParent() return self.parent end
	function f:GetChildren()
		local out = {}
		for _, c in ipairs(WOW.frames) do if c.parent == self and c.kind ~= "Texture" and c.kind ~= "FontString" then out[#out + 1] = c end end
		return unpack(out)
	end
	function f:SetText(t) self.text = t end
	function f:Insert(t) self.text = (self.text or "") .. t end
	function f:GetText() return self.text end
	function f:SetChecked(v) self.checked = v and true or false end
	function f:GetChecked() return self.checked end
	function f:SetEnabled(v) self.enabled = v and true or false end
	function f:IsEnabled() return self.enabled ~= false end
	function f:SetTextColor(r, g, b, a) self.color = { r, g, b, a } end
	function f:SetBackdropColor(r, g, b, a) self.backdropColor = { r, g, b, a } end
	function f:SetVerticalScroll(v) self.vscroll = v end
	function f:GetVerticalScroll() return self.vscroll or 0 end
	function f:GetVerticalScrollRange() return self.vrange or 0 end
	function f:SetMinMaxValues(a, b) self.min, self.max = a, b end
	function f:GetMinMaxValues() return self.min, self.max end
	function f:SetValue(v)
		if self.min then v = math.max(self.min, math.min(self.max, v)) end
		local changed = self.value ~= v
		self.value = v
		if changed and self.scripts.OnValueChanged then self.scripts.OnValueChanged(self, v, self.userInput) end
	end
	function f:GetValue() return self.value or 0 end
	function f:HasFocus() return self.focus or false end
	function f:ClearFocus() self.focus = false end
	function f:SetFocus() self.focus = true end
	function f:GetFontString() return self end
	function f:GetStringWidth() return #((self.text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) * (WOW.charWidth or 6) end
	function f:SetSize(w, h)
		if type(w) ~= "number" or type(h) ~= "number" then error("Usage: self:SetSize(x, y)", 2) end
		self.width, self.height = w, h
	end
	function f:SetHeight(h) self.height = h end
	function f:SetWidth(w) self.width = w end
	function f:SetJustifyH(j) self.justifyH = j end
	function f:GetWidth() return self.width end
	function f:GetHeight() return self.height end
	function f:SetTexture(t) self.texture = t end
	function f:SetDesaturated(v) self.desaturated = v end
	function f:SetAlpha(v) self.alpha = v end
	function f:GetEffectiveAlpha()
		local p, a = self, 1
		while p do a, p = a * (p.alpha or 1), p.parent end
		return a
	end
	function f:SetColorTexture(r, g, b, a) self.colorTexture = { r, g, b, a } end
	function f:SetVertexColor(r, g, b, a) self.vertexColor = { r, g, b, a } end
	function f:GetPoint() return "CENTER", nil, "CENTER", 0, 0 end
	function f:SetFrameStrata(v) self.strata = v end
	function f:GetFrameStrata() return self.strata or "MEDIUM" end
	function f:SetToplevel(v) self.toplevel = v end
	function f:SetFrameLevel(v) self.level = v end
	function f:GetFrameLevel() return self.level or 1 end
	function f:SetPoint(...) self.point = { ... }; self.points = self.points or {}; self.points[(...)] = self.point end
	function f:SetAllPoints(other) self.allPoints = other or self.parent end
	function f:ClearAllPoints() self.point, self.points = nil, nil end
	function f:SetScale(v) self.scale = v end
	function f:GetScale() return self.scale or 1 end
	function f:SetCooldown(start, duration) self.cd = { start, duration } end
	function f:Clear() self.cd = nil end
	function f:SetAttribute(k, v) self.attrs = self.attrs or {}; self.attrs[k] = v end
	function f:GetAttribute(k) return self.attrs and self.attrs[k] end
	function f:CreateFontString() return NewObject("FontString", nil, self) end
	function f:CreateTexture() return NewObject("Texture", nil, self) end
	table.insert(WOW.frames, f)
	if name then _G[name] = f end
	return f
end
function CreateFrame(kind, name, parent) return NewObject(kind, name, parent) end
UISpecialFrames = {}
UIParent = CreateFrame("Frame", "UIParent")
CharacterFrame = CreateFrame("Frame", "CharacterFrame", UIParent)
CharacterFrame.shown = false
GameTooltip = CreateFrame("GameTooltip", "GameTooltip")
-- the game's checks: SetText(text, r, g, b, alpha, wrap), the alpha a number
local setText = GameTooltip.SetText
function GameTooltip:SetText(text, r, g, b, a, ...)
	for i, v in ipairs({ r or 0, g or 0, b or 0, a or 0 }) do
		if type(v) ~= "number" then error("bad argument #" .. (i + 1) .. " to 'SetText'", 2) end
	end
	return setText(self, text, r, g, b, a, ...)
end
DEFAULT_CHAT_FRAME = { AddMessage = function(_, msg) table.insert(WOW.chat, msg) end }
SlashCmdList = {}
function RegisterStateDriver(f, state, cond) f.stateDriver = cond end
C_Container = { GetItemCooldown = function(id)
	local c = WOW.cooldowns and WOW.cooldowns[id]
	if c then return c[1], c[2], 1 end
	return 0, 0, 1
end }
function UnregisterStateDriver(f) f.stateDriver = nil end
STATICPOPUP_NUMDIALOGS = 4
for i = 1, 4 do local p = CreateFrame("Frame", "StaticPopup" .. i); p.shown = false end
function GetCursorInfo() if WOW.cursorItem then return "item", WOW.cursorItem end end
function ClearCursor() WOW.cursorItem = nil end

-- Menu API: records the generated menu so tests can click its entries.
MenuUtil = { CreateContextMenu = function(owner, generator)
	local root = { entries = {}, owner = owner }
	local function Describe(target, parentText)
		local function add(kind, text, isSelected, setSelected, data)
			local e = { kind = kind, text = text, isSelected = isSelected, setSelected = setSelected, data = data, parent = parentText }
			table.insert(root.entries, e)
			local element = Describe(setmetatable({}, FrameMT), text)
			element.SetTooltip = function(_, fn) e.tooltip = fn end
			element.SetEnabled = function(_, on) e.disabled = not on end
			element.SetScrollMode = function() end
			element.entry = e
			element.AddInitializer = function(_, fn) element.initializers = element.initializers or {}; table.insert(element.initializers, fn) end
			target.children = target.children or {}
			table.insert(target.children, element)
			return element
		end
		target.HasElements = function() return target.children ~= nil end
		target.EnumerateElementDescriptions = function() return ipairs(target.children or {}) end
		target.CreateTitle = function(_, t) return add("title", t) end
		target.CreateDivider = function() return add("divider") end
		target.CreateButton = function(_, t, fn) return add("button", t, nil, fn) end
		target.CreateRadio = function(_, t, isSel, setSel, data) return add("radio", t, isSel, setSel, data) end
		target.CreateCheckbox = function(_, t, isSel, setSel, data) return add("checkbox", t, isSel, setSel, data) end
		return target
	end
	Describe(root, nil)
	generator(owner, root)
	WOW.lastMenu = root
	local frame = CreateFrame("Frame"); frame.shown = false
	return frame
end }
function WOW.MenuClick(text)
	for _, e in ipairs(WOW.lastMenu.entries) do
		if type(e.text) == "string" and e.text:find(text, 1, true) and e.setSelected then e.setSelected(e.data); return e end
	end
	error("menu entry not found: " .. text)
end
-- An entry of the last menu drawn as the game does (its text, then its
-- initializers): a W.ValueEntry's value is frame.value.
function WOW.DrawEntry(text)
	local function Find(list)
		for _, d in ipairs(list or {}) do
			if d.entry and d.entry.text == text then return d end
			local found = Find(d.children)
			if found then return found end
		end
	end
	local d = Find(WOW.lastMenu.children)
	if not d then return nil end
	local frame = CreateFrame("Button")
	frame.fontString = frame:CreateFontString()
	frame.fontString:SetPoint("LEFT", frame, "LEFT", 0, 0)
	frame.fontString:SetText(text)
	frame.AttachTexture = function(self) self.spacer = self:CreateTexture(); return self.spacer end
	frame.AttachFontString = function(self) self.value = self:CreateFontString(); return self.value end
	if d.children then frame.arrow = frame:CreateTexture(); frame.arrow:SetPoint("RIGHT", frame, "RIGHT", 0, 0) end
	for _, fn in ipairs(d.initializers or {}) do fn(frame, d, CreateFrame("Frame")) end
	return frame, d
end
-- The value a W.ValueEntry shows beside its label.
function WOW.MenuValue(label)
	local frame = WOW.DrawEntry(label)
	return frame and frame.value and frame.value.text
end
function WOW.MenuEntry(text)
	for _, e in ipairs(WOW.lastMenu.entries) do
		if type(e.text) == "string" and e.text:find(text, 1, true) then return e end
	end
end

-- LibStub with LibDataBroker-1.1 and LibDBIcon-1.0 stand-ins
WOW.libs = {
	["LibDataBroker-1.1"] = { objects = {}, NewDataObject = function(self, name, o) self.objects[name] = o; return o end },
	["LibDBIcon-1.0"] = { registered = {}, shown = {},
		Register = function(self, name, o, db) self.registered[name] = { object = o, db = db }; self.shown[name] = not db.hide
			self.registered[name].icon = CreateFrame("Frame"):CreateTexture() end,
		GetMinimapButton = function(self, name) return self.registered[name] end,
		Show = function(self, name) self.shown[name] = true end,
		Hide = function(self, name) self.shown[name] = false end },
}
function LibStub(name) return WOW.libs[name] end

-- chat: addon messages (kept to be delivered by the test), filters, links
WOW.addonSent = {}
C_ChatInfo = {
	RegisterAddonMessagePrefix = function() return true end,
	SendAddonMessage = function(prefix, text, channel, target)
		table.insert(WOW.addonSent, { prefix = prefix, text = text, channel = channel, target = target })
	end,
}
WOW.chatFilters = {}
function ChatFrame_AddMessageEventFilter(event, fn) WOW.chatFilters[event] = fn end
WOW.itemRefCallbacks = {}
EventRegistry = { RegisterCallback = function(self, event, fn, owner) table.insert(WOW.itemRefCallbacks, { fn = fn, owner = owner }) end }
WOW.chatBox = nil
function ChatEdit_InsertLink(text) if WOW.chatBox then WOW.chatBox = WOW.chatBox .. text; return true end return false end
function ChatFrame_OpenChat(text) WOW.chatBox = text end
function Ambiguate(name) return (name:gsub("%-[^%-]*$", "")) end

function GetCurrentKeyBoardFocus() return WOW.focus end

-- mail: WOW.inbox = { { [attachment] = { itemID, count } } }, WOW.sendMail = { [slot] = { itemID, count } }
WOW.inbox, WOW.sendMail = {}, {}
function GetInboxNumItems() return #WOW.inbox end
function GetInboxItem(i, a) local m = WOW.inbox[i]; local it = m and m[a]; if it then return "item", it[1], 1, it[2] end end
function GetSendMailItem(i) local it = WOW.sendMail[i]; if it then return "item", it[1], 1, it[2] end end
function UnitFactionGroup() return "Alliance", "Alliance" end
-- auction house: the message of a won auction
ERR_AUCTION_WON_S = "You won an auction for %s"
-- chat windows (lines written into them)
for i = 1, 2 do
	local cf = CreateFrame("Frame", "ChatFrame" .. i)
	_G["ChatFrame" .. i] = cf
	cf.lines = {}
	function cf:AddMessage(text) table.insert(self.lines, text) end
end
NUM_CHAT_WINDOWS = 2
-- free slots of the bags: WOW.freeSlots[bag] (ordinary bags)
C_Container.GetContainerNumFreeSlots = function(bag) return (WOW.freeSlots and WOW.freeSlots[bag]) or 0, 0 end
-- as many pixels as the interface has units: a border of 1 is 1
function GetPhysicalScreenSize() return 1366, WOW.screenHeight or 768 end
function GetCursorPosition() return WOW.cursorX or 0, WOW.cursorY or 0 end
function IsMouseButtonDown() return not WOW.mouseUp end

-- WOW.UseBags(sizes): bags, bank and mail slot by slot, for what moves items
-- (call it in SETUP). sizes = { [container] = slots }; WOW.slots[container][slot]
-- = { itemID, count, locked =, bound = }. A move lands after WOW.lag seconds, its
-- slots locked until then (WOW.lost: it never does). WOW.moves counts them.
-- WOW.bagLag: an attachment taken is in the bags that long after it left the mail.
function WOW.UseBags(sizes)
	WOW.slots, WOW.families, WOW.lag, WOW.moves, WOW.sent = {}, {}, 0.15, 0, {}
	for bag in pairs(sizes) do WOW.slots[bag] = {} end
	local function Slot(bag, slot) return WOW.slots[bag] and WOW.slots[bag][slot] end
	local function StackOf(id) return WOW.items[id] and WOW.items[id].stack or 20 end
	local function Changed() WOW.Fire("BAG_UPDATE_DELAYED") end
	C_Container.GetContainerNumSlots = function(bag) return sizes[bag] or 0 end
	C_Container.GetContainerItemID = function(bag, slot) local s = Slot(bag, slot); return s and s[1] end
	C_Container.GetContainerItemInfo = function(bag, slot)
		local s = Slot(bag, slot)
		if s then return { itemID = s[1], stackCount = s[2], isLocked = s.locked or false, isBound = s.bound or false } end
	end
	C_Container.GetContainerNumFreeSlots = function(bag)
		local n = 0
		for slot = 1, sizes[bag] or 0 do if not Slot(bag, slot) then n = n + 1 end end
		return n, WOW.families[bag] or 0
	end
	local function Put(bag, slot)
		local c, to = WOW.cursor, Slot(bag, slot)
		local from = Slot(c.bag, c.slot)
		if to and (to[1] ~= c.id or to.locked) then return end
		WOW.cursor, WOW.moves = nil, WOW.moves + 1
		if WOW.lost then return end
		from.locked = true
		C_Timer.After(WOW.lag, function()
			from.locked = nil
			local dest = Slot(bag, slot)
			local n = math.min(c.n, StackOf(c.id) - (dest and dest[2] or 0))
			if dest then dest[2] = dest[2] + n else WOW.slots[bag][slot] = { c.id, n } end
			from[2] = from[2] - n
			if from[2] <= 0 then WOW.slots[c.bag][c.slot] = nil end
			Changed()
		end)
	end
	C_Container.PickupContainerItem = function(bag, slot)
		if WOW.cursor then return Put(bag, slot) end
		local s = Slot(bag, slot)
		if s and not s.locked then WOW.cursor = { id = s[1], n = s[2], bag = bag, slot = slot } end
	end
	C_Container.SplitContainerItem = function(bag, slot, n)
		local s = Slot(bag, slot)
		if s and not s.locked and n < s[2] then WOW.cursor = { id = s[1], n = n, bag = bag, slot = slot, part = true } end
	end
	ClearCursor = function() WOW.cursor = nil end
	GetCursorInfo = function() if WOW.cursor then return "item", WOW.cursor.id end end
	local function IsBag(bag) return bag >= 0 and bag <= 4 end
	function WOW.Have(id, bank)
		local n = 0
		for bag, slots in pairs(WOW.slots) do
			for _, s in pairs(slots) do if s[1] == id and IsBag(bag) == not bank then n = n + s[2] end end
		end
		return n
	end
	C_Item.GetItemCount = function(id, includeBank)
		return WOW.Have(id) + (includeBank and WOW.bankOpen and WOW.Have(id, true) or 0)
	end
	function WOW.Bank(open) WOW.bankOpen = open; WOW.Fire(open and "BANKFRAME_OPENED" or "BANKFRAME_CLOSED"); WOW.Advance(1) end
	function WOW.Mail(open) WOW.Fire(open and "MAIL_SHOW" or "MAIL_CLOSED"); WOW.Advance(1) end
	-- the mail being written: an attached stack stays in its slot, locked
	function ClickSendMailItemButton(i)
		local c = WOW.cursor
		if not c or WOW.sendMail[i] then return end
		local s = Slot(c.bag, c.slot)
		s.locked = true -- the whole stack, even for a split on the cursor
		WOW.sendMail[i] = { s[1], s[2], bag = c.bag, slot = c.slot }
		WOW.cursor = nil
	end
	-- SendMail: only the player's click (WOW.Send) may lead to it
	function SendMail(name, subject) WOW.sent[#WOW.sent + 1] = { to = name, subject = subject, items = WOW.sendMail } end
	function WOW.Send(name)
		SendMail(name, "", "")
		for _, a in pairs(WOW.sendMail) do WOW.slots[a.bag][a.slot] = nil end
		WOW.sendMail = {}
		WOW.Fire("MAIL_SEND_SUCCESS"); Changed()
	end
	-- the inbox: WOW.inbox[i] = { { itemID, count }, ..., cod =, days =, sender = };
	-- a mail emptied goes, the next ones move up
	function GetInboxHeaderInfo(i)
		local m = WOW.inbox[i]
		if m then return nil, nil, m.sender or "Someone", "subject", 0, m.cod or 0, m.days or 30 end
	end
	function ReturnInboxItem(i)
		local m = WOW.inbox[i]
		C_Timer.After(WOW.lag, function()
			for k, o in ipairs(WOW.inbox) do if o == m then table.remove(WOW.inbox, k) break end end
			WOW.Fire("MAIL_INBOX_UPDATE")
		end)
	end
	WOW.taken = 0
	function TakeInboxItem(i, a)
		local m = WOW.inbox[i]
		local it = m and m[a]
		if not it then return end
		WOW.taken = WOW.taken + 1
		if WOW.lost then return end
		C_Timer.After(WOW.lag, function()
			if m[a] ~= it then return end
			-- in a free slot: the game completes no stack with it
			local bag, slot
			for b = 4, 0, -1 do for i = sizes[b] or 0, 1, -1 do if not Slot(b, i) then bag, slot = b, i end end end
			if not bag then return end
			local function Land() WOW.slots[bag][slot] = { it[1], it[2] }; Changed() end
			if WOW.bagLag then
				C_Timer.After(WOW.bagLag, function()
					bag = nil
					for b = 4, 0, -1 do for i = sizes[b] or 0, 1, -1 do if not Slot(b, i) then bag, slot = b, i end end end
					if bag then Land() else WOW.bagFull = true end
				end)
			else Land() end
			m[a] = nil
			local empty = true
			for k in pairs(m) do if type(k) == "number" then empty = false end end
			if empty then for k, o in ipairs(WOW.inbox) do if o == m then table.remove(WOW.inbox, k) break end end end
			WOW.Fire("MAIL_INBOX_UPDATE"); Changed()
		end)
	end
end
