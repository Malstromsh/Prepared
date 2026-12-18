-- What comes next (the small icon, the tooltip's list and its total), with what
-- is in the bags: one stone does one hand.
local SHARP, SOLID, MONGOOSE = 12404, 7964, 13452
local worn = { [16] = 1, [17] = 1 }

function SETUP()
	GetInventoryItemID = function(_, slot) return worn[slot] end
	C_Item.GetItemInfoInstant = function(id) if id == 1 then return id, nil, nil, nil, nil, 2, 7 end return id end
end

function RUN()
	login()
	local ns = ShConsums
	local R = ns.Rebuff
	ns.db.vendorPrices = { [SHARP] = 100, [SOLID] = 10, [MONGOOSE] = 1000 }
	local p
	local function Preset(...)
		p = ns.Presets.New("Next")
		for _, id in ipairs({ ... }) do ns.Presets.AddItem(p, id) end
		ns.Presets.Force(p.id); WOW.Advance(1)
	end
	local function Bags(sharp, solid, mongoose)
		WOW.state.bags = { [SHARP] = sharp, [SOLID] = solid, [MONGOOSE] = mongoose }
		WOW.Fire("BAG_UPDATE_DELAYED"); WOW.Advance(1)
		local out = {}
		for _, row in ipairs(R.Upcoming(p)) do out[#out + 1] = row.id .. "/" .. tostring(row.entry.slot) end
		local _, total = R.UpcomingPrices(p)
		return table.concat(out, " "), total, R.AfterNext(R.Next())
	end
	local function Is(label, list, total, after, ...)
		local l, t, a = Bags(...)
		eq(l, list, label); eq(t, total, label .. ", the total"); eq(a, after, label .. ", the one after")
	end
	local MH, OH = SHARP .. "/mh", SHARP .. "/oh"

	Preset(SHARP)
	Is("two stones", MH .. " " .. OH, 200, SHARP, 2)
	Is("one stone", MH, 100, nil, 1)
	Preset(SHARP, SOLID, MONGOOSE)
	Is("enough of the first", MH .. " " .. OH .. " " .. MONGOOSE .. "/nil", 1200, SHARP, 2, 5, 1)
	Is("one of the first", MH .. " " .. SOLID .. "/oh " .. MONGOOSE .. "/nil", 1110, SOLID, 1, 5, 1)
	Is("one of each", MH .. " " .. SOLID .. "/oh", 110, SOLID, 1, 1)
	Is("one in all", MH .. " " .. MONGOOSE .. "/nil", 1100, MONGOOSE, 1, 0, 1)

	-- during the cast of the last one: still in the bags, no longer to use
	Bags(1)
	local b = ShConsumsRebuffButton
	ns.settings.rebuffConfirmWorld = false
	b.scripts.PreClick(b, "LeftButton", false); b.scripts.PostClick(b, "LeftButton", false)
	eq(#R.Upcoming(p), 0, "the last one being applied: nothing to come")
end
