-- ShConsums - Link
-- A preset linked in the chat, clickable by those who have the addon, as
-- WeakAuras (ForeverAuras) does on this client:
-- - the chat carries plain text, "[Consumables: Jaina - Raid]": the server
--   lets it through, and without the addon it stays text;
-- - with the addon, a chat filter turns it into a link of this addon
--   (|Haddon:ShConsums:...|h), shown locally only;
-- - a click asks the sender for the preset by an addon message (whisper);
--   the sender, still online, answers with its exported line (Share.lua)
--   in parts; the clicker gets the import confirmation.
local _, ns = ...
local L = ns.L -- the client's language (Locales.lua)

local Link = { name = "Link" }
ns.Link = Link

local PREFIX = "ShConsums"
local PART = 220 -- characters of the line per addon message (255 at most)
local TAG = ns.DISPLAY_NAME
local COLOR = "ffffd100"

local function Escape(s) return (s:gsub("[^%w]", function(c) return string.format("%%%02X", c:byte()) end)) end
local function Unescape(s) return (s:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end)) end

local function PlayerName() return (UnitName("player")) end

-- "[Prepared: Jaina - Raid]": the text sent in the chat. Brackets are
-- left out of the name, which would end the link.
function Link.Text(p)
	return "[" .. TAG .. ": " .. PlayerName() .. " - " .. p.name:gsub("[%[%]]", "") .. "]"
end

-- Clicking the link button takes the focus from the chat box being typed
-- in, which then closes and falls back to its last channel (/say after a
-- /w being typed): what it holds is read before, when the pointer comes
-- onto the button (the box still has the focus), and kept a few seconds
-- to open it again as it was.
Link.lastChat = nil

function Link.RememberChat(box)
	Link.lastChat = {
		box = box, time = GetTime(), text = box:GetText(),
		chatType = box:GetAttribute("chatType"), tellTarget = box:GetAttribute("tellTarget"),
		channelTarget = box:GetAttribute("channelTarget"),
	}
end

local function Reopen(last, text)
	local box = last.box
	if ChatEdit_ActivateChat then ChatEdit_ActivateChat(box) else box:Show(); box:SetFocus() end
	box:SetAttribute("chatType", last.chatType)
	box:SetAttribute("tellTarget", last.tellTarget)
	box:SetAttribute("channelTarget", last.channelTarget)
	if box.UpdateHeader then box:UpdateHeader() elseif ChatEdit_UpdateHeader then ChatEdit_UpdateHeader(box) end
	box:SetText(last.text or "")
	box:Insert(text)
end

-- The chat box being typed in, if any (the keyboard's focus).
function Link.RememberFocus()
	local box = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
	if box and box.GetAttribute and box:GetAttribute("chatType") then Link.RememberChat(box) else Link.lastChat = nil end
end

-- Into the chat box being typed in (the one just left by this click, as it
-- was: a whisper stays a whisper), or a new one.
function Link.Insert(p)
	local text = Link.Text(p)
	local last = Link.lastChat
	Link.lastChat = nil
	if last and GetTime() - last.time < 5 and last.box then return Reopen(last, text) end
	if ChatEdit_InsertLink and ChatEdit_InsertLink(text) then return end
	if ChatFrame_OpenChat then ChatFrame_OpenChat(text) end
end

-- The chat filter: the plain text becomes this addon's link, here only.
-- The sender's full name ("Name-Realm") is kept to ask it.
function Link.Filter(_, _, msg, sender, ...)
	if type(msg) ~= "string" or type(sender) ~= "string" then return false end
	if hasanysecretvalues and hasanysecretvalues(msg, sender) then return false end
	if not msg:find("[" .. TAG .. ": ", 1, true) then return false end
	local out = msg:gsub("%[" .. TAG .. ": (.-) %- (.-)%]", function(who, name)
		return "|Haddon:ShConsums:" .. Escape(sender) .. ":" .. Escape(name) .. "|h|c" .. COLOR
			.. "[" .. TAG .. ": " .. who .. " - " .. name .. "]|r|h"
	end)
	return false, out, sender, ...
end

-------------------------------------------------------------------------------
-- Asking and answering, by whisper addon messages:
--   "?" .. name                 the preset of that name, please
--   "!" .. i .. "/" .. n .. ":" .. part   part i of n of its line
--   "-" .. name                 no such preset (renamed, deleted)
-------------------------------------------------------------------------------
local function Send(text, target)
	if C_ChatInfo and C_ChatInfo.SendAddonMessage then C_ChatInfo.SendAddonMessage(PREFIX, text, "WHISPER", target) end
end

Link.pending = {} -- sender -> { name, parts = {}, n }

-- A click on a link: asks its sender.
function Link.Request(sender, name)
	Link.pending[sender] = { name = name, parts = {} }
	Send("?" .. name, sender)
	C_Timer.After(10, function()
		local p = Link.pending[sender]
		if p and p.name == name then
			Link.pending[sender] = nil
			ns.Print(L["no answer from %s: offline, or without the addon."], sender)
		end
	end)
end

local answered = {} -- sender -> last answer time (one per second)

function Link.OnMessage(_, prefix, text, _, sender)
	if prefix ~= PREFIX or type(text) ~= "string" or type(sender) ~= "string" then return end
	local kind, rest = text:sub(1, 1), text:sub(2)
	if kind == "?" then
		local now = GetTime()
		if answered[sender] and now - answered[sender] < 1 then return end
		answered[sender] = now
		local preset
		for _, q in ipairs(ns.Presets.Mine()) do
			if q.name:gsub("[%[%]]", "") == rest then preset = q; break end
		end
		if not preset then return Send("-" .. rest, sender) end
		local line = ns.Share.Encode(preset)
		local n = math.ceil(#line / PART)
		for i = 1, n do Send("!" .. i .. "/" .. n .. ":" .. line:sub((i - 1) * PART + 1, i * PART), sender) end
	elseif kind == "!" then
		local p = Link.pending[sender]
		local i, n, part = rest:match("^(%d+)/(%d+):(.*)$")
		i, n = tonumber(i), tonumber(n)
		if not (p and i and n) then return end
		p.parts[i], p.n = part, n
		for j = 1, n do if not p.parts[j] then return end end
		Link.pending[sender] = nil
		ns.ConfigUI.ImportPreset(table.concat(p.parts), sender)
	elseif kind == "-" then
		if Link.pending[sender] then
			Link.pending[sender] = nil
			ns.Print(L["%s no longer has the preset %s."], sender, rest)
		end
	end
end

-- A link in the chat to a setting, lit in the Settings tab
-- (ConfigUI.OpenSettings): "[text]", in the color of the addon's links.
function Link.Settings(text, section, option)
	return "|Haddon:ShConsums:open:" .. section .. ":" .. option .. "|h"
		.. ns.Widgets.Color(ns.Widgets.LINK_COLOR, "[" .. text .. "]") .. "|h"
end

-- A click on this addon's links (the game's addon links): a setting, or a
-- preset (two fields: its sender, its name).
function Link.OnClick(_, link)
	if type(link) ~= "string" then return end
	local section, option = link:match("^addon:ShConsums:open:(%w+):(%w+)$")
	if section then return ns.ConfigUI.OpenSettings(section, option) end
	local sender, name = link:match("^addon:ShConsums:([^:]+):([^:]+)$")
	if sender then Link.Request(Unescape(sender), Unescape(name)) end
end

local CHAT_EVENTS = { "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER", "CHAT_MSG_PARTY",
	"CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_INSTANCE_CHAT",
	"CHAT_MSG_INSTANCE_CHAT_LEADER", "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM", "CHAT_MSG_CHANNEL" }

function Link.OnLogin()
	if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then C_ChatInfo.RegisterAddonMessagePrefix(PREFIX) end
	ns.On("CHAT_MSG_ADDON", Link.OnMessage)
	if ChatFrame_AddMessageEventFilter then
		for _, event in ipairs(CHAT_EVENTS) do ChatFrame_AddMessageEventFilter(event, Link.Filter) end
	end
	if EventRegistry and EventRegistry.RegisterCallback then
		EventRegistry:RegisterCallback("SetItemRef", Link.OnClick, Link)
	end
end
ns.RegisterModule(Link)
