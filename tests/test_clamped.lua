-- Craft or buy, the Bank / Mail window and its icon stay on the screen: bound
-- to it (W.SideWindow), floating or beside their window, whatever the
-- resolution or the game's interface scale since they were placed.
local MONGOOSE = 13452

function SETUP()
	WOW.UseBags({ [0] = 8, [1] = 8, [-1] = 8 })
	WOW.items[MONGOOSE] = { name = "Elixir of the Mongoose", stack = 20 }
	SendMailNameEditBox = CreateFrame("EditBox", "SendMailNameEditBox")
	SendMailSubjectEditBox = CreateFrame("EditBox", "SendMailSubjectEditBox")
	-- the mock keeps no bound: noted here
	local create = CreateFrame
	CreateFrame = function(...)
		local f = create(...)
		f.SetClampedToScreen = function(self, on) self.clamped = on end
		return f
	end
end

function RUN()
	BankFrame, MailFrame = CreateFrame("Frame", "BankFrame"), CreateFrame("Frame", "MailFrame")
	login(); WOW.Advance(4)
	local ns = ShConsums
	local P, U = ns.Presets, ns.TransferUI
	local a = P.New("Raid")
	P.AddItem(a, MONGOOSE).want = 20
	P.Changed()

	-- Craft or buy
	local id
	for k in pairs(ns.RECIPES) do id = k break end
	ns.CraftUI.Open(id); WOW.Advance(1)
	check(ns.CraftUI.frame and ns.CraftUI.frame.clamped, "Craft or buy: on the screen")
	ns.settings.craftPos = { 5000, -300 }; ns.CraftUI.Place()
	check(ns.CraftUI.frame.clamped, "Craft or buy, floating past the edge: still bound")
	ns.CraftUI.frame:Hide()

	-- the Bank window, then its icon
	WOW.Bank(true); WOW.Advance(1)
	U.SetMinimized("bank", false); WOW.Advance(1)
	check(U.frame and U.frame:IsVisible() and U.frame.clamped, "the Bank window: on the screen")
	U.SetMinimized("bank", true); WOW.Advance(1)
	check(U.tab and U.tab:IsVisible() and U.tab.clamped, "its icon: on the screen")
	U.SetMinimized("bank", false)
	WOW.Bank(false); WOW.Advance(1)
end
