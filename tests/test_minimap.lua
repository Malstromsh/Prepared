-- The minimap button and broker (LibDataBroker / LibDBIcon stand-ins).
function RUN()
	login()
	local ns = ShConsums
	local ldb, icon = LibStub("LibDataBroker-1.1"), LibStub("LibDBIcon-1.0")
	local o = ldb.objects.ShConsums
	check(o and o.icon == ns.ICON and icon.registered.ShConsums and icon.shown.ShConsums, "broker and minimap button registered")
	eq(o.text, "no preset", "text without a preset")
	local p = ns.Presets.New("Raid")
	ns.Presets.AddItem(p, 13452)
	ns.Presets.Force(p.id)
	check(o.text:find("^Raid: 1 due"), "text: the active preset and what is due: " .. tostring(o.text))
	o.OnClick(nil, "LeftButton")
	check(ShConsumsConfig:IsShown(), "click opens the window")
	o.OnClick(nil, "RightButton")
	eq(ns.ConfigUI.page, ns.ConfigUI.PAGE_SETTINGS, "right-click: settings")
	local opt = ns.ConfigUI.options
	opt.minimap:SetChecked(false); opt.minimap:Click()
	check(ns.settings.minimap.hide and not icon.shown.ShConsums, "hidden from the settings")
	opt.minimap:SetChecked(true); opt.minimap:Click()
	check(not ns.settings.minimap.hide and icon.shown.ShConsums, "shown again")
end
