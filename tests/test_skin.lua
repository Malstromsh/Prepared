-- Optional EllesmereUI look through its public skinning API (faked here).
local CALLS = {}
local function Record(name) return function(obj) CALLS[name] = (CALLS[name] or 0) + 1; return obj end end

function SETUP()
	EllesmereUI = {}
	function EllesmereUI.RegisterSkin(name, fn) EllesmereUI.registered = { name = name, fn = fn } end
end

local function Handle(enabled)
	local S = { apiVersion = 4, IsEnabled = function() return enabled end }
	for _, k in ipairs({ "Shell", "Panel", "Inset", "Button", "StateButtonLabel", "Checkbox", "Font", "Tab",
		"CloseButton", "ScrollBar", "EditBox", "SquareIcon", "SetTabSelection" }) do S[k] = Record(k) end
	S.GetAccentColor = function() return 0.05, 0.82, 0.62 end
	S.OnLooksChanged = function(fn) S.looksChanged = fn end
	return S
end

function RUN()
	login()
	local ns = ShConsums
	eq(EllesmereUI.registered.name, "ShConsums", "registered with EllesmereUI")
	ns.ConfigUI.Show()
	local f = ShConsumsConfig
	f.tabs[2]:Click()
	local o = ns.ConfigUI.options

	-- before EllesmereUI hands its handle: classic, nothing painted
	check(not ns.Skin.Wanted() and o.style.text == "Classic", "classic by default")
	EllesmereUI.registered.fn(Handle(true))
	check(next(CALLS) == nil, "handle received, classic kept: nothing painted")

	-- chosen in the settings: everything made so far is painted
	o.style:Click()
	WOW.MenuClick("EllesmereUI")
	eq(ns.settings.style, "ellesmere", "style saved")
	check(CALLS.Shell == 1 and CALLS.Tab == 2, "editor window and tabs")
	check((CALLS.Button or 0) > 3 and (CALLS.Checkbox or 0) > 10 and (CALLS.Font or 0) > 20, "widgets")
	check(ShConsumsTracker.skinBg ~= nil and ShConsumsTracker.backdropColor[4] == 0, "tracker: panel behind, own backdrop clear")
	check((CALLS.SquareIcon or 0) >= 1 and (CALLS.ScrollBar or 0) == 2, "rebuff icon and scroll bars")
	check(not o.bg.enabled and o.style.text == "EllesmereUI", "tracker colors greyed: from the theme")
	check(o.styleHint.text:find("follow your EllesmereUI theme"), "hint")
	-- a widget made later is painted at once
	local before = CALLS.Button
	ns.Widgets.Button(UIParent, "x")
	eq(CALLS.Button, before + 1, "new widgets painted")
	-- back to classic: needs a reload
	o.style:Click()
	WOW.MenuClick("Classic")
	check(ns.settings.style == nil and o.reload:IsShown() and o.styleHint.text:find("reload"), "classic again after a reload")
	before = CALLS.Button
	ns.Widgets.Button(UIParent, "y")
	eq(CALLS.Button, before, "classic: new widgets left alone")

	-- turned off for this addon in EllesmereUI's options
	ns.Skin.S = Handle(false)
	o.needReload = nil
	ns.ConfigUI.RefreshSettings()
	check(o.styleHint.text:find("Third%-Party"), "explains where it is turned off")
end
