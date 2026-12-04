-- A preset linked in the chat, imported with a click (Link.lua).
function RUN()
	login()
	local ns = ShConsums
	local p = ns.Presets.New("Raid [MC]")
	ns.Presets.AddItem(p, 13452)
	ns.Presets.AddItem(p, 13510)

	-- the sender links it: the button beside its name opens the chat box
	ns.ConfigUI.Show()
	ns.ConfigUI.selected = p.id
	ns.ConfigUI.Refresh()
	check(ShConsumsConfig.linkBtn:IsShown(), "link button on the card")
	ShConsumsConfig.linkBtn:Click()
	eq(WOW.chatBox, "[Consumables: Chat-Bite - Raid MC]", "plain text in the chat box")

	-- typing a whisper, then the button: the same box, still a whisper
	local box = CreateFrame("EditBox")
	box:SetAttribute("chatType", "WHISPER")
	box:SetAttribute("tellTarget", "Friend")
	box:SetText("look ")
	WOW.focus = box
	ShConsumsConfig.linkBtn.scripts.OnEnter(ShConsumsConfig.linkBtn)
	WOW.focus = nil
	box:SetAttribute("chatType", "SAY") -- the box closed by the click: back to its last channel
	WOW.chatBox = nil
	ShConsumsConfig.linkBtn:Click()
	check(box:GetAttribute("chatType") == "WHISPER" and box:GetAttribute("tellTarget") == "Friend", "the whisper kept")
	eq(box:GetText(), "look [Consumables: Chat-Bite - Raid MC]", "the link after what was typed")
	check(WOW.chatBox == nil, "no new chat box")
	ns.Link.RememberChat(box)
	WOW.Advance(6)
	ShConsumsConfig.linkBtn:Click()
	check(WOW.chatBox ~= nil, "long after: a new chat box")
	WOW.chatBox = "[Consumables: Chat-Bite - Raid MC]"

	-- a receiver with the addon sees a link of the addon
	local filter = WOW.chatFilters.CHAT_MSG_PARTY
	local hide, msg, sender = filter(nil, "CHAT_MSG_PARTY", "need these " .. WOW.chatBox .. " pls", "Chat-Bite-Forever")
	check(hide == false and sender == "Chat-Bite-Forever", "the message kept, its sender too")
	check(msg:find("|Haddon:ShConsums:", 1, true) and msg:find("need these", 1, true) and msg:find(" pls", 1, true), "turned into a link: " .. msg)
	check(select(2, filter(nil, "CHAT_MSG_PARTY", "hello", "X")) == nil, "other messages untouched")

	-- the click asks the sender
	local link = msg:match("|H(addon:ShConsums:[^|]+)|h")
	local cb = WOW.itemRefCallbacks[1]
	cb.fn(cb.owner, link, "", "LeftButton")
	local ask = table.remove(WOW.addonSent, 1)
	check(ask and ask.text == "?Raid MC" and ask.target == "Chat-Bite-Forever" and ask.channel == "WHISPER", "asked by whisper")

	-- the sender answers in parts
	ns.Link.OnMessage("CHAT_MSG_ADDON", "ShConsums", ask.text, "WHISPER", "Chat-Bite-Forever")
	check(#WOW.addonSent >= 1 and WOW.addonSent[1].text:match("^!1/%d+:SHC1;"), "the answer: the exported line")
	for _, m in ipairs(WOW.addonSent) do check(#m.text <= 255, "each part fits an addon message") end

	-- the receiver gets it: the import confirmation
	local n = #ns.Presets.Mine()
	local parts = WOW.addonSent
	WOW.addonSent = {}
	for _, m in ipairs(parts) do ns.Link.OnMessage("CHAT_MSG_ADDON", "ShConsums", m.text, "WHISPER", "Chat-Bite-Forever") end
	local w = ShConsumsImport
	check(w and w:IsShown() and w.name.text == "Raid [MC]", "the import window names it")
	check(w.from.text:find("from Chat%-Bite"), "and who sent it: " .. tostring(w.from.text))
	w.import:Click()
	eq(#ns.Presets.Mine(), n + 1, "imported")

	-- a preset no longer there (a second later: one answer a second)
	WOW.Advance(2)
	ns.Link.Request("Chat-Bite-Forever", "Gone")
	local q = table.remove(WOW.addonSent, 1)
	ns.Link.OnMessage("CHAT_MSG_ADDON", "ShConsums", q.text, "WHISPER", "Chat-Bite-Forever")
	check(WOW.addonSent[1].text == "-Gone", "no such preset: said so")
	ns.Link.OnMessage("CHAT_MSG_ADDON", "ShConsums", "-Gone", "WHISPER", "Chat-Bite-Forever")
	check(ns.Link.pending["Chat-Bite-Forever"] == nil, "the request closed")
end
