-- ShConsums - Prep
-- Preparation checklist: for the preset being prepared (or every preset
-- combined), each consumable with the count in the bags against the count to
-- carry, and what is left to do: take from the bank or get (auction house,
-- craft, vendor). It follows the bags live, so it can stay open while going
-- from the bank to the auction house.
local _, ns = ...
local W = ns.Widgets

local Prep = { name = "Prep", rows = {} }
ns.Prep = Prep

local WIDTH, ROW_HEIGHT = 300, 20
local GREY, ORANGE, RED, GREEN, BLUE = "808080", "ff9933", "ff4040", "66dd66", "66aaff"
local CHECK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:14|t"
local WAIT = "|TInterface\\RaidFrame\\ReadyCheck-Waiting:14|t"
local CROSS = "|TInterface\\RaidFrame\\ReadyCheck-NotReady:14|t"

-- The preset being prepared: char.prepTarget = preset id, 0 = all combined.
function Prep.Target()
	local id = ns.char.prepTarget
	if id == 0 then return ns.Presets.Combined() end
	local p = id and ns.Presets.Get(id)
	if p and p.class == (ns.ClassInfo()) then return p end
	return (ns.Presets.Active()) or ns.Presets.Mine()[1]
end

function Prep.SetTarget(id)
	ns.char.prepTarget = id
	Prep.Refresh()
end

-- Checklist rows of a preset: only what has a count to carry.
function Prep.Rows(p)
	local out = {}
	for _, r in ipairs(ns.Presets.Shopping(p)) do
		if r.want > 0 then out[#out + 1] = r end
	end
	return out
end

local function TargetMenu(_, root)
	local current = ns.char.prepTarget
	local target = Prep.Target()
	for _, p in ipairs(ns.Presets.Mine()) do
		root:CreateRadio(p.name, function() return target and target.id == p.id end, function() Prep.SetTarget(p.id) end)
	end
	root:CreateDivider()
	root:CreateRadio("All my presets (combined)", function() return current == 0 end, function() Prep.SetTarget(0) end)
end

local function CreateRow(f, i)
	local row = CreateFrame("Button", nil, f.content)
	row:SetSize(WIDTH - 20, ROW_HEIGHT)
	row:SetPoint("TOPLEFT", f.content, "TOPLEFT", 0, -(i - 1) * ROW_HEIGHT)
	row.mark = W.Text(row, "GameFontHighlightSmall")
	row.mark:SetPoint("LEFT", 0, 0)
	row.mark:SetWidth(16)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(16, 16)
	row.icon:SetPoint("LEFT", 18, 0)
	row.status = W.Text(row, "GameFontHighlightSmall")
	row.status:SetPoint("RIGHT", 0, 0)
	row.status:SetJustifyH("RIGHT")
	row.name = W.Text(row, "GameFontHighlightSmall")
	row.name:SetPoint("LEFT", row.icon, "RIGHT", 5, 0)
	row.name:SetPoint("RIGHT", row, "RIGHT", -96, 0)
	row.name:SetJustifyH("LEFT")
	if row.name.SetWordWrap then row.name:SetWordWrap(false) end
	row:SetScript("OnEnter", function(self)
		local r = self.data
		if not r then return end
		W.ItemTooltip(self, r.id, { { string.format("In bags %d (keep %d), in bank %d", r.bags, r.want, r.bank), 0.7, 0.7, 0.7 } })
	end)
	row:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return row
end

function Prep.Create()
	if Prep.frame then return Prep.frame end
	local f = CreateFrame("Frame", "ShConsumsPrep", UIParent, "BackdropTemplate")
	Prep.frame = f
	f:SetSize(WIDTH, 120)
	f:SetFrameStrata("MEDIUM")
	f:SetToplevel(true) -- clicked: above the other windows
	f:SetClampedToScreen(true)
	if f.SetBackdrop then
		f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
		f:SetBackdropColor(0, 0, 0, 0.8)
		f:SetBackdropBorderColor(0.5, 0.5, 0.5, 0.9)
	end
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local point, _, rel, x, y = self:GetPoint(1)
		ns.settings.prepPos = { point, rel, x, y }
	end)
	local pos = ns.settings.prepPos
	if pos then f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else f:SetPoint("CENTER", UIParent, "CENTER", 300, 100) end
	table.insert(UISpecialFrames, "ShConsumsPrep")
	f:Hide()

	f.title = W.Text(f, "GameFontNormal", "Preparation")
	f.title:SetPoint("TOPLEFT", 10, -9)
	ns.Skin.Track("frame", f)
	f.close = ns.Skin.Track("close", CreateFrame("Button", nil, f, "UIPanelCloseButton"))
	f.close:SetSize(22, 22)
	f.close:SetPoint("TOPRIGHT", -2, -2)
	f.target = W.Button(f, "", 160, 20)
	f.target:SetPoint("TOPRIGHT", -26, -6)
	f.target:SetScript("OnClick", function(self) W.OpenMenu(self, TargetMenu) end)
	f.progress = W.Text(f, "GameFontHighlightSmall")
	f.progress:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -8)
	f.hideDone = W.Check(f, "hide ready", function(checked) ns.char.prepHideDone = checked or nil; Prep.Refresh() end)
	f.hideDone:SetPoint("TOPRIGHT", f, "TOPRIGHT", -70, -28)
	f.content = CreateFrame("Frame", nil, f)
	f.content:SetPoint("TOPLEFT", f.progress, "BOTTOMLEFT", 0, -8)
	f.content:SetSize(WIDTH - 20, ROW_HEIGHT)
	f.hint = W.Text(f, "GameFontDisableSmall")
	f.hint:SetPoint("BOTTOMLEFT", 10, 8)
	f.hint:SetPoint("RIGHT", f, "RIGHT", -10, 0)
	f.hint:SetJustifyH("LEFT")
	f:SetScript("OnShow", function() Prep.Refresh() end)
	return f
end

function Prep.Refresh()
	local f = Prep.frame
	if not f or not f:IsShown() then return end
	local p = Prep.Target()
	f.target:SetText(p and p.name or "no preset")
	f.hideDone:SetChecked(ns.char.prepHideDone)
	local all = p and Prep.Rows(p) or {}
	local ready, rows = 0, {}
	for _, r in ipairs(all) do
		if r.need == 0 then ready = ready + 1 end
		if not (ns.char.prepHideDone and r.need == 0) then rows[#rows + 1] = r end
	end
	f.progress:SetText(#all == 0 and W.Color(GREY, "nothing to keep: set how many to keep in bags in /cons")
		or ((ready == #all and W.Color(GREEN, "Ready: ") or "Ready: ") .. ready .. " / " .. #all))
	for i, r in ipairs(rows) do
		local row = Prep.rows[i] or CreateRow(f, i)
		Prep.rows[i] = row
		row.data = r
		row.icon:SetTexture(ns.Catalog.Icon(r.id))
		local name = ns.Catalog.Name(r.id)
		local count = string.format(" %d/%d", r.bags, r.want)
		if r.need == 0 then
			row.mark:SetText(CHECK)
			row.name:SetText(W.Color(GREY, name .. count))
			row.status:SetText(W.Color(GREEN, "ok"))
		else
			row.mark:SetText(r.toGet > 0 and CROSS or WAIT)
			row.name:SetText(name .. W.Color(GREY, count))
			local parts = {}
			if r.fromBank > 0 then parts[#parts + 1] = W.Color(ORANGE, r.fromBank .. " bank") end
			if r.toGet > 0 then parts[#parts + 1] = W.Color(RED, r.toGet .. " get") end
			if r.ask > 0 then parts[#parts + 1] = W.Color(BLUE, r.source == "self" and "conjure" or "ask a warlock") end
			row.status:SetText(table.concat(parts, " "))
		end
		row:Show()
	end
	for i = #rows + 1, #Prep.rows do Prep.rows[i]:Hide(); Prep.rows[i].data = nil end
	local seen = ns.char.bankSeen
	f.hint:SetText(seen and "" or W.Color(ORANGE, "Bank not counted yet: open it once."))
	f:SetHeight(9 + 14 + 8 + 12 + 8 + math.max(1, #rows) * ROW_HEIGHT + (seen and 8 or 24))
end

function Prep.Show(target)
	local f = Prep.Create()
	if target then ns.char.prepTarget = target end
	f:Show()
	Prep.Refresh()
end

function Prep.Toggle()
	local f = Prep.Create()
	if f:IsShown() then f:Hide() else Prep.Show() end
end

function Prep.OnLogin()
	local refresh = ns.Debounce(0.2, Prep.Refresh)
	ns.Stock.Listen(refresh)
	ns.Presets.Listen(refresh)
	ns.On("GET_ITEM_INFO_RECEIVED", refresh)
end
ns.RegisterModule(Prep)
