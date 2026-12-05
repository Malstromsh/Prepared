-- ShConsums - Skin
-- Optional EllesmereUI look (Settings tab, Style): when chosen, and when
-- EllesmereUI is installed with its third-party skinning on for this addon,
-- the windows, tracker and rebuff button are painted through EllesmereUI's
-- public skinning API (EllesmereUI.RegisterSkin, see its SKINNING_API.md).
-- The classic look is the default and stays untouched otherwise.
--
-- Every widget the factories make (Widgets.lua) and every frame the modules
-- hand over (Skin.Track) is recorded, so the look applies at once when
-- chosen, and to frames made later at their creation. EllesmereUI's art
-- removal cannot be undone in place: going back to classic takes a reload.
local _, ns = ...
local L = ns.L -- the client's language (Locales.lua)
local W = ns.Widgets

local Skin = { name = "Skin", tracked = {} }
ns.Skin = Skin

function Skin.Installed() return (EllesmereUI and EllesmereUI.RegisterSkin) and true or false end

-- The skinning handle EllesmereUI gave (nil when its third-party skinning
-- is off for this addon, or before login).
function Skin.Handle()
	local S = Skin.S
	if S and S.IsEnabled and not S.IsEnabled() then return nil end
	return S
end

function Skin.Wanted() return ns.settings and ns.settings.style == "ellesmere" end
function Skin.On() return Skin.Wanted() and Skin.Handle() ~= nil end

-- A dark panel drawn by EllesmereUI behind a frame that has its own
-- backdrop (tracker, checklist, rebuff header): a child one level under it,
-- so the frame keeps its own backdrop calls (made transparent while skinned).
local function PanelBehind(S, frame)
	if frame.skinBg then return end
	local ok, bg = pcall(CreateFrame, "Frame", nil, frame, "BackdropTemplate")
	if not ok then bg = CreateFrame("Frame", nil, frame) end
	bg:SetAllPoints(frame)
	bg:SetFrameLevel(math.max(0, (tonumber(frame:GetFrameLevel()) or 1) - 1))
	S.Panel(bg)
	frame.skinBg = bg
	if frame.SetBackdropColor then
		frame:SetBackdropColor(0, 0, 0, 0)
		frame:SetBackdropBorderColor(0, 0, 0, 0)
	end
end

local APPLY = {
	text = function(S, fs) S.Font(fs) end,
	heading = function(S, h)
		S.Font(h)
		local r, g, b = S.GetAccentColor()
		h.line:SetColorTexture(r, g, b, 0.5)
	end,
	button = function(S, b) S.Button(b); S.StateButtonLabel(b) end,
	check = function(S, cb) S.Checkbox(cb); S.Font(cb.label) end,
	panel = function(S, p) S.Inset(p); S.Panel(p, { inset = true }) end,
	drop = function(S, b) S.Font(b.label) end,
	segmented = function(S, seg) for _, b in ipairs(seg.buttons) do S.Button(b) end end,
	shell = function(S, f) S.Shell(f); if f.CloseButton then S.CloseButton(f.CloseButton) end end,
	close = function(S, b) S.CloseButton(b) end,
	tab = function(S, t) S.Tab(t) end,
	scroll = function(S, sf)
		local bar = sf.ScrollBar or (sf.GetName and sf:GetName() and _G[sf:GetName() .. "ScrollBar"])
		if bar then S.ScrollBar(bar) end
		if sf.track then sf.track:Hide() end -- its own look instead
	end,
	editbox = function(S, e) S.EditBox(e) end,
	frame = PanelBehind,
	icon = function(S, b) S.SquareIcon(b.icon, b) end,
	band = function(S, band)
		-- the header and footer bands of the editor: the house line color
		local r, g, b = S.GetAccentColor()
		band.line:SetColorTexture(r, g, b, 0.5)
	end,
}

local function Apply(kind, obj)
	local S = Skin.Handle()
	local fn = APPLY[kind]
	if not (S and fn and obj) or obj.skinned then return end
	obj.skinned = true
	local ok, err = pcall(fn, S, obj)
	if not ok and err and ns.debug then ns.Print("skin " .. kind .. ": " .. tostring(err)) end
	Skin.applied = true
end

-- Records a frame or region to paint in the EllesmereUI look (now, when on).
function Skin.Track(kind, obj)
	if not obj then return obj end
	Skin.tracked[#Skin.tracked + 1] = { kind, obj }
	if Skin.On() then
		if ns.InCombat() then Skin.pending = true else Apply(kind, obj) end
	end
	return obj
end

-- Paints everything recorded so far, then the frames that draw their own
-- look again (tracker colors, rebuff button).
function Skin.ApplyAll()
	if not Skin.On() then return end
	-- the rebuff button is protected in combat: after it
	if ns.InCombat() then Skin.pending = true; return end
	for _, t in ipairs(Skin.tracked) do Apply(t[1], t[2]) end
	if ns.TrackerUI and ns.TrackerUI.ApplyLook then ns.TrackerUI.ApplyLook() end
	if ns.Rebuff and ns.Rebuff.ApplyLook then ns.Rebuff.ApplyLook() end
	-- the selected tab drawn as such
	if ns.ConfigUI and ns.ConfigUI.frame then ns.ConfigUI.SelectPage(ns.ConfigUI.page or 1) end
end

-- "classic" or "ellesmere"; turning it off needs a reload (returns true).
function Skin.SetStyle(style)
	ns.settings.style = style ~= "classic" and style or nil
	if Skin.On() then Skin.ApplyAll() end
	return style == "classic" and Skin.applied
end

-- Why the EllesmereUI look is not available, or nil.
function Skin.Unavailable()
	if not Skin.Installed() then return L["EllesmereUI is not installed"] end
	if Skin.loggedIn and not Skin.Handle() then
		return L["Turned off in EllesmereUI's options (Window Skins > Third-Party Addons)"]
	end
end

-- The factories record what they make.
local function Wrap(name, kind)
	local make = W[name]
	W[name] = function(...)
		local obj = make(...)
		Skin.Track(kind, obj)
		return obj
	end
end
Wrap("Text", "text")
Wrap("Heading", "heading")
Wrap("Button", "button")
Wrap("Check", "check")
Wrap("Panel", "panel")
Wrap("DropButton", "drop")
Wrap("Segmented", "segmented")

-- EllesmereUI hands its skinning handle once, at login (or at once when
-- registered later), only while its third-party skinning is on for us.
if Skin.Installed() then
	EllesmereUI.RegisterSkin("ShConsums", function(S)
		Skin.S = S
		if Skin.On() then Skin.ApplyAll() end
		if S.OnLooksChanged then
			S.OnLooksChanged(function()
				-- accent color lines follow a live change
				if not Skin.On() then return end
				local r, g, b = S.GetAccentColor()
				for _, t in ipairs(Skin.tracked) do
					if (t[1] == "heading" or t[1] == "band") and t[2].skinned then t[2].line:SetColorTexture(r, g, b, 0.5) end
				end
			end)
		end
	end)
end

function Skin.OnLogin()
	Skin.loggedIn = true
	ns.On("PLAYER_REGEN_ENABLED", function()
		if Skin.pending then Skin.pending = nil; Skin.ApplyAll() end
	end)
end
ns.RegisterModule(Skin)
