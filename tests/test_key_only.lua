-- Show next consumable: Key only (the button hidden, the tracker's outline)
-- needs a key. Only in Settings, under the key's line; greyed without a key;
-- the key gone, back to Both, said in the chat with a link to the key's line;
-- the first time on the account, a help bubble on the setting.
local MONGOOSE = 13452
local CMD = "CLICK ShConsumsRebuffButton:LeftButton"
local LINK = "|Haddon:ShConsums:open:rebuff:bindKey|h"

function SETUP()
	WOW.state.bags[MONGOOSE] = 5
	-- Key only left on a character that has no key (never bound there)
	ShConsumsDB = { chars = { ["Chat-Bite-Bite"] = { name = "Chat-Bite", realm = "Bite", showNext = "tracker" } } }
end

function RUN()
	WOW.chat = {}
	login()
	local ns = ShConsums
	local function Chat() return table.concat(WOW.chat, "\n") end
	eq(ns.ShowNext(), "both", "at login, no key: back to Both")
	local said = Chat()
	check(said:find("no rebuff key on this character: the rebuff button is shown again.", 1, true), "said at login: " .. said)
	check(said:find(LINK, 1, true) and said:find("|cff70d6ff[Bind a key]|r", 1, true), "with a link to the key, in the links' color")

	local p = ns.Presets.New("Raid")
	ns.Presets.AddItem(p, MONGOOSE)
	ns.Presets.Force(p.id)
	ns.ConfigUI.Show()
	ns.ConfigUI.SelectPage(ns.ConfigUI.PAGE_SETTINGS)
	local o = ns.ConfigUI.options
	local function Entry(text)
		for _, e in ipairs(WOW.lastMenu.entries) do if e.text == text then return e end end
	end
	local function Tip(e)
		local lines = {}
		e.tooltip({ SetText = function(_, t) lines[#lines + 1] = t end, AddLine = function(_, t) lines[#lines + 1] = t end })
		return table.concat(lines, " / ")
	end

	-- the key's line first, the list under it
	check(o.bindKey.rowLabel.point[5] > o.showNext.rowLabel.point[5], "the key above Show next consumable")
	o.showNext:Click()
	local labels = {}
	for _, e in ipairs(WOW.lastMenu.entries) do if e.kind == "radio" then labels[#labels + 1] = e.text end end
	eq(table.concat(labels, ", "), "Button, Key only (tracker outline), Both", "its choices")
	local keyOnly = Entry("Key only (tracker outline)")
	check(keyOnly.disabled, "no key: Key only greyed")
	check(Tip(keyOnly):find("Bind a key first.", 1, true), "its tooltip says why: " .. Tip(keyOnly))

	-- /prep button without a key: refused, said
	WOW.chat = {}
	ns.Commands.Run("button")
	check(not ns.ButtonHidden(), "/prep button without a key: the button kept")
	said = Chat()
	check(said:find("the rebuff button stays shown: no rebuff key yet.", 1, true) and said:find(LINK, 1, true), "said, with the link: " .. said)

	-- the link: the Settings tab, the key's line lit from its label to the button
	ns.ConfigUI.frame:Hide()
	ns.Link.OnClick(nil, "addon:ShConsums:open:rebuff:bindKey")
	check(ns.ConfigUI.frame:IsShown() and ns.ConfigUI.page == ns.ConfigUI.PAGE_SETTINGS, "the link: the Settings tab")
	local pts = o.glow and o.glow.points or {}
	check(o.glow and o.glow:IsShown() and pts.TOPLEFT and pts.TOPLEFT[2] == o.bindKey.rowLabel and pts.RIGHT and pts.RIGHT[2] == o.bindKey,
		"the link: the key's line lit")
	-- a box's link still lights the box and its label
	ns.ConfigUI.OpenSettings("rebuff", "rebuffConfirm")
	pts = o.glow.points
	check(pts.TOPLEFT[2] == o.rebuffConfirm and pts.RIGHT[2] == o.rebuffConfirm.label, "a box: as before")

	-- with a key: Key only chosen, the bubble once
	SetBinding("F", CMD)
	o.showNext:Click()
	keyOnly = Entry("Key only (tracker outline)")
	check(not keyOnly.disabled, "a key: Key only offered")
	keyOnly.setSelected(keyOnly.data)
	check(ns.ButtonHidden() and not ShConsumsRebuff:IsShown(), "Key only: the button hidden")
	WOW.Advance(0.1)
	local box = ns.Tips.box
	check(box and box:IsShown() and box.veil:IsShown(), "the bubble, with its veil")
	check(box.text.text:find("press F to use it", 1, true) and box.text.text:find("pick Button in this menu", 1, true), "its text: " .. tostring(box.text.text))
	eq(ns.Tips.current.target, o.showNext, "on the setting")
	box.next:Click()
	check(not box:IsShown() and ns.settings.keyOnlyTipSeen, "closed: seen, for the account")
	ns.SetShowNext("button")
	o.showNext:Click()
	keyOnly = Entry("Key only (tracker outline)")
	keyOnly.setSelected(keyOnly.data)
	WOW.Advance(0.1)
	check(ns.ButtonHidden() and not box:IsShown(), "not twice")

	-- the key taken away: back to Both, said
	WOW.chat = {}
	o.bindKey:Click("RightButton")
	check(GetBindingKey(CMD) == nil and ns.ShowNext() == "both" and ShConsumsRebuff:IsShown(), "unbound in Settings: Both, the button back")
	check(Chat():find("no rebuff key on this character", 1, true) and Chat():find(LINK, 1, true), "said, with the link")
	-- unbound in the game's window
	SetBinding("F", CMD); ns.SetShowNext("tracker")
	SetBinding("F")
	WOW.chat = {}
	WOW.Fire("UPDATE_BINDINGS")
	check(ns.ShowNext() == "both" and Chat():find("no rebuff key", 1, true), "unbound elsewhere: Both, said")
	-- Both or the button, without a key: nothing said
	WOW.chat = {}
	WOW.Fire("UPDATE_BINDINGS")
	eq(Chat(), "", "nothing to say")

	-- /prep hide without a key: all hidden all the same, /prep show back
	ns.Commands.Run("hide")
	check(ns.TrackerHidden() and ns.ButtonHidden(), "/prep hide: all hidden")
	WOW.Fire("UPDATE_BINDINGS")
	check(ns.ButtonHidden(), "held by /prep hide, not undone")
	ns.Commands.Run("show")
	check(not ns.TrackerHidden() and ns.ShowNext() == "both", "/prep show: as before")
	-- Key only, then /prep hide, the key gone, /prep show: Both
	SetBinding("F", CMD); ns.SetShowNext("tracker")
	ns.Commands.Run("hide")
	SetBinding("F")
	WOW.chat = {}
	ns.Commands.Run("show")
	check(ns.ShowNext() == "both" and Chat():find("no rebuff key", 1, true), "/prep show to Key only without a key: Both, said")

	-- no longer in the quick menus
	local function Has(text)
		for _, e in ipairs(WOW.lastMenu.entries) do if (e.text or ""):find(text, 1, true) then return true end end
		return false
	end
	ShConsumsRebuffButton.scripts.PostClick(ShConsumsRebuffButton, "RightButton", false)
	check(not Has("Show next consumable"), "not in the rebuff button's menu")
	ShConsumsTracker.gear:Click()
	check(not Has("Show next consumable"), "not in the tracker's")
	ns.Minimap.OnClick(nil, "RightButton")
	check(not Has("Show next consumable"), "not in the minimap button's")
end
