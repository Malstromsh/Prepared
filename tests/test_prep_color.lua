-- The count of a line being prepared: red only when some must be bought;
-- what waits in the mail, the bank or on another character is orange.
function RUN()
	login()
	local T = ShConsums.TrackerUI
	local GREEN, ORANGE, RED, BLUE = "66dd66", "ff9933", "ff4040", "8888ff"
	eq(T.PrepCountColor({ need = 0, how = {} }), GREEN, "all in the bags")
	eq(T.PrepCountColor({ need = 20, how = { { "", "mail" } } }), ORANGE, "all in the mail")
	eq(T.PrepCountColor({ need = 20, how = { { "", "bank" }, { "", "alt" } } }), ORANGE, "bank and a mule")
	eq(T.PrepCountColor({ need = 20, how = { { "", "here" } } }), ORANGE, "on the character prepared from")
	eq(T.PrepCountColor({ need = 20, how = { { "", "bank" }, { "", "get" } } }), RED, "some to buy")
	eq(T.PrepCountColor({ need = 20, how = { { "", "farm" } } }), BLUE, "to farm")
	eq(T.PrepCountColor({ need = 20, how = { { "", "mail" }, { "", "ask" } } }), BLUE, "to ask for")
	eq(T.PrepCountColor({ need = 20, how = { { "", "farm" }, { "", "get" } } }), RED, "to buy wins")
	eq(T.PrepCountColor({ need = 20, how = {} }), RED, "missing, nowhere known")
end
