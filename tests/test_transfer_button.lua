-- The buttons of the open bank or mailbox, in the tracker's footer: beside Stop
-- preparing, on a second row without the room; only in a mode (TransferUI.lua).
local MONGOOSE, TITANS = 13452, 13510

function SETUP()
	WOW.UseBags({ [0] = 4, [1] = 4, [-1] = 8 })
	WOW.items[MONGOOSE] = { name = "Elixir of the Mongoose", stack = 20 }
	WOW.items[TITANS] = { name = "Flask of the Titans", stack = 5 }
end

function RUN()
	login()
	local ns = ShConsums
	local P, S, t = ns.Presets, WOW.slots, ShConsumsTracker
	local B = t.moveBtns[1]
	t.prepBtn.GetWidth = function() return 110 end -- the purse as drawn
	ns.settings.placement = "float"; ns.TrackerUI.Place()
	local p = P.New("Raid")
	P.AddItem(p, MONGOOSE).want = 10
	P.AddItem(p, TITANS).want = 2
	P.Changed()
	local function Tip(b)
		local lines, add = {}, GameTooltip.AddLine
		GameTooltip.AddLine = function(_, l) lines[#lines + 1] = l end
		b.scripts.OnEnter(b)
		GameTooltip.AddLine = add
		return table.concat(lines, " / ")
	end
	S[-1] = { { MONGOOSE, 20 }, { TITANS, 5 } }
	WOW.inbox = { { { TITANS, 2 } } }

	-- no mode: nothing, the tracker at its place
	BankFrame = CreateFrame("Frame", "BankFrame")
	MailFrame = CreateFrame("Frame", "MailFrame")
	WOW.Bank(true); check(not B:IsShown() and t.point[2] ~= BankFrame, "no mode: none at the bank")
	P.SetPreparing(p.id); WOW.Advance(1)
	check(B:IsShown() and B.text == "Take from bank" and B.parent == t.footer, "preparing: in the tracker's footer")
	check(t.point[2] == BankFrame and ns.TrackerUI.DockKind(t.point[2]) == "bank", "the tracker beside the bank")
	check(ns.TransferUI.button == nil, "nothing on the bank's window")
	-- past the bank's tabs on its right, which may come later; what is inside the
	-- window or far from it does not count; dragged: where it was put
	eq(t.point[4], 4, "no tab: right beside it")
	local function At(f, left, right) f.GetLeft, f.GetRight = function() return left end, function() return right end return f end
	local panel = CreateFrame("Frame", nil, BankFrame)
	At(BankFrame, 0, 400); At(panel, 0, 400)
	local tab = At(CreateFrame("Button", nil, panel), 398, 452)
	At(CreateFrame("Button", nil, panel), 300, 430); At(CreateFrame("Button", nil, panel), 420, 700)
	ns.TrackerUI.Refresh()
	eq(t.point[4], 56, "past the tabs")
	tab:Hide(); ns.TrackerUI.Refresh()
	eq(t.point[4], 4, "no longer there")
	tab:Show()
	local other = At(CreateFrame("Frame", "EUI_BankFrame"), 0, 400)
	At(CreateFrame("Button", nil, other), 398, 452)
	WOW.Advance(0.1); ns.TrackerUI.Refresh()
	check(t.point[2] == other and t.point[4] == 4, "another addon's bank: right beside it")
	other:Hide(); WOW.Advance(0.1)
	ns.settings.dockOffsets = { bank = { 20, -5 } }; ns.TrackerUI.Place()
	eq(t.point[4], 20, "dragged: its place kept")
	ns.settings.dockOffsets = nil; ns.TrackerUI.Place()
	local tip = Tip(B)
	check(tip:find("10 .*Mongoose") and tip:find("2 .*Titans") and not tip:find("Not enough"), "what it takes: " .. tip)
	for i = 1, 4 do S[0][i] = { 99, 1 }; S[1][i] = { 99, 1 } end
	check(Tip(B):find("2 more free slot", 1, true), "without the room: how many slots")
	S[0], S[1] = {}, {}

	-- one row when it fits, else a second one, the footer taller by it
	local function Row() return -(B.point[5] or 0) end
	ns.Look().width = 360; ns.TrackerUI.ApplyLook(); ns.TrackerUI.Refresh()
	local one, height = Row(), t.footer:GetHeight()
	check(one < 22 and B.point[1] == "TOPRIGHT", "beside Stop preparing: " .. one)
	ns.Look().width = 150; ns.TrackerUI.ApplyLook()
	local text, width = WOW.charWidth, B.GetWidth
	B.GetWidth = function() return 190 end
	ns.TrackerUI.Refresh()
	eq(Row(), one + 22, "a second row")
	check(B.point[1] == "TOPLEFT" and B.point[2] == t.footer and B.point[4] == 0, "in the left corner, under Stop preparing")
	S[0][1] = { MONGOOSE, 12 }; WOW.Fire("BAG_UPDATE_DELAYED"); WOW.Advance(1)
	local second = t.moveBtns[2]
	check(second:IsShown() and second.point[1] == "TOPRIGHT" and second.point[2] == t.footer and second.point[4] == 0
		and second.point[5] == B.point[5], "the other in the right one, on the same row")
	S[0][1] = nil; WOW.Fire("BAG_UPDATE_DELAYED"); WOW.Advance(1)
	eq(t.footer:GetHeight(), height + 22, "the footer taller")
	check(t.width >= 190 + 20 and t.width < 110 + 190 + 20, "as wide as the longest row, not both: " .. t.width)
	B.GetWidth = width
	ns.Look().width = 214; ns.TrackerUI.ApplyLook(); ns.TrackerUI.Refresh()

	-- a fight
	WOW.state.combat = true; WOW.Fire("PLAYER_REGEN_DISABLED"); WOW.Advance(0.1)
	check(not B:IsShown(), "hidden in a fight")
	WOW.state.combat = false; WOW.Fire("PLAYER_REGEN_ENABLED"); WOW.Advance(2)
	check(B:IsShown(), "back after it")
	-- an unknown window: the tracker at its place, the button all the same
	BankFrame:Hide(); WOW.Advance(0.1)
	check(B:IsShown() and t.point[2] ~= BankFrame, "its window unknown")
	B:Click(); WOW.Advance(5)
	eq(WOW.Have(MONGOOSE) .. "/" .. WOW.Have(TITANS), "10/2", "a click takes them")
	check(not B:IsShown(), "nothing left to take: gone")
	WOW.Bank(false)

	-- the mailbox, then with the Fill mail of another character's preparation
	S[0], S[1] = {}, {}; WOW.Fire("BAG_UPDATE_DELAYED")
	WOW.Mail(true)
	check(B:IsShown() and B.text == "Take from mail" and t.point[2] == MailFrame, "at the mailbox")
	ns.db.chars["Mule-Bite"] = { faction = ns.char.faction, realm = "Bite", name = "Mule", class = "DRUID", classID = 11, bags = {}, bank = {}, mail = {} }
	S[0] = { { MONGOOSE, 5 } }
	P.SetPreparing(p.id, "Mule-Bite"); WOW.Advance(1)
	check(t.mailBtn:IsShown() and B:IsShown(), "both in the footer")
	check(B.point[2] == t.mailBtn or Row() > 22, "side by side, or under it")
	WOW.Mail(false)
	check(not B:IsShown() and not t.mailBtn:IsShown(), "closed")
	-- closed without MAIL_CLOSED, as on the modern client: the interaction's end
	Enum = { PlayerInteractionType = { MailInfo = 17, Banker = 8, Vendor = 5 } }
	WOW.Mail(true)
	check(B:IsShown() and t.mailBtn:IsShown(), "open again")
	WOW.Fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", 5); WOW.Advance(0.1)
	check(B:IsShown(), "a vendor left: still there")
	WOW.Fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", 17); WOW.Advance(0.1)
	check(not ns.Stock.mailOpen and not B:IsShown() and not t.mailBtn:IsShown(), "the mailbox left: gone, Fill mail too")
	P.SetPreparing(p.id); S[0] = {}; WOW.bankOpen = true; WOW.Fire("BANKFRAME_OPENED"); WOW.Advance(1)
	S[-1] = { { MONGOOSE, 20 } }; WOW.Fire("BAG_UPDATE_DELAYED"); WOW.Advance(1)
	check(B:IsShown(), "at the bank")
	WOW.bankOpen = false; WOW.Fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", 8); WOW.Advance(0.1)
	check(not ns.Stock.bankOpen and not B:IsShown(), "the bank left: gone")
	eq(#WOW.chat, 0, "nothing in the chat")
end
