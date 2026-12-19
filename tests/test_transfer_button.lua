-- The button of the open bank or mailbox: on the window in sight, else in the
-- tracker's footer; only while preparing (TransferUI.lua).
local MONGOOSE, TITANS = 13452, 13510

function SETUP()
	WOW.UseBags({ [0] = 4, [1] = 4, [-1] = 8 })
	WOW.items[MONGOOSE] = { name = "Elixir of the Mongoose", stack = 20 }
	WOW.items[TITANS] = { name = "Flask of the Titans", stack = 5 }
end

function RUN()
	login()
	local ns = ShConsums
	local P, S, U, t = ns.Presets, WOW.slots, ns.TransferUI, ShConsumsTracker
	ns.settings.placement = "float"; ns.TrackerUI.Place()
	local p = P.New("Raid")
	P.AddItem(p, MONGOOSE).want = 10
	P.AddItem(p, TITANS).want = 2
	P.Changed()
	local function Shown() return U.button ~= nil and U.button:IsShown() end
	local function Tip(b)
		local lines, add = {}, GameTooltip.AddLine
		GameTooltip.AddLine = function(_, l) lines[#lines + 1] = l end
		b.scripts.OnEnter(b)
		GameTooltip.AddLine = add
		return table.concat(lines, " / ")
	end
	S[-1] = { { MONGOOSE, 20 }, { TITANS, 5 } }
	WOW.inbox = { { { TITANS, 2 } }, { { MONGOOSE, 20 } } }

	-- no mode: nothing, the bank nor the mailbox
	BankFrame = CreateFrame("Frame", "BankFrame")
	MailFrame = CreateFrame("Frame", "MailFrame")
	WOW.Bank(true); check(not Shown() and not t.moveBtn:IsShown(), "no mode: none at the bank")
	P.SetPreparing(p.id); WOW.Advance(1)
	check(Shown() and U.button.text == "Take from bank" and U.button.point[2] == BankFrame, "preparing: on the bank's window")
	check(not t.moveBtn:IsShown(), "not in the tracker too")
	local tip = Tip(U.button)
	check(tip:find("10 .*Mongoose") and tip:find("2 .*Titans") and not tip:find("Not enough"), "what it takes: " .. tip)
	for i = 1, 4 do S[0][i] = { 99, 1 }; S[1][i] = { 99, 1 } end
	check(Tip(U.button):find("2 more free slot", 1, true), "without the room: how many slots")
	S[0], S[1] = {}, {}
	-- a fight
	WOW.state.combat = true; WOW.Fire("PLAYER_REGEN_DISABLED"); ns.TrackerUI.Refresh()
	check(not Shown(), "hidden in a fight")
	WOW.state.combat = false; WOW.Fire("PLAYER_REGEN_ENABLED"); WOW.Advance(2)
	check(Shown(), "back after it")
	-- no window recognized: the tracker's footer
	BankFrame:Hide(); WOW.Advance(0.1)
	check(not Shown() and t.moveBtn:IsShown() and t.moveBtn.text == "Take from bank", "its window unknown: in the footer")
	eq(t.moveBtn.point[1], "TOPRIGHT", "at the bottom right")
	t.moveBtn:Click(); WOW.Advance(5)
	eq(WOW.Have(MONGOOSE) .. "/" .. WOW.Have(TITANS), "10/2", "a click takes them")
	check(not t.moveBtn:IsShown(), "nothing left to take: gone")
	WOW.Bank(false)

	-- the mailbox: the flasks, not the Mongoose (a surplus)
	S[0], S[1] = {}, {}; WOW.Fire("BAG_UPDATE_DELAYED")
	WOW.Mail(true)
	check(Shown() and U.button.text == "Take from mail" and U.button.point[2] == MailFrame, "on the mailbox")
	tip = Tip(U.button)
	check(tip:find("2 .*Titans") and tip:find("Mongoose: too many", 1, true), "what it takes, what it leaves: " .. tip)
	U.button:Click(); WOW.Advance(5)
	eq(WOW.Have(MONGOOSE) .. "/" .. WOW.Have(TITANS), "0/2", "the flasks")
	check(not Shown(), "only a surplus left: gone")
	-- with Fill mail beside it
	WOW.inbox = { { { TITANS, 2 } } }
	ns.db.chars["Mule-Bite"] = { faction = ns.char.faction, realm = "Bite", name = "Mule", class = "DRUID", classID = 11, bags = {}, bank = {}, mail = {} }
	S[0] = { { MONGOOSE, 5 } }
	MailFrame:Hide(); P.SetPreparing(p.id, "Mule-Bite"); WOW.Mail(true)
	check(t.mailBtn:IsShown() and t.moveBtn:IsShown() and t.moveBtn.point[2] == t.mailBtn, "both in the footer, side by side")
	local need = t.prepBtn:GetWidth() + t.mailBtn:GetWidth() + t.moveBtn:GetWidth()
	check(t.width > need, "the tracker wide enough: " .. t.width .. " for " .. need)
	WOW.Mail(false)
	check(not t.moveBtn:IsShown(), "closed")
	eq(#WOW.chat, 0, "nothing in the chat")
end
