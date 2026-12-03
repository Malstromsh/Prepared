-- ShConsums - Stock
-- How many of an item the character carries, and keeps in the bank. The bank
-- is read when it is open and remembered (char.bank) for when it is not.
local _, ns = ...

local Stock = { name = "Stock" }
ns.Stock = Stock

local function Count(id, includeBank)
	if C_Item and C_Item.GetItemCount then
		local ok, n = pcall(C_Item.GetItemCount, id, includeBank)
		if ok and type(ns.Public(n)) == "number" then return n end
	end
	if GetItemCount then
		local ok, n = pcall(GetItemCount, id, includeBank)
		if ok and type(ns.Public(n)) == "number" then return n end
	end
	return 0
end

function Stock.Bags(id) return Count(id, false) end

function Stock.Bank(id)
	if Stock.bankOpen then
		return math.max(0, Count(id, true) - Count(id, false))
	end
	return ns.char.bank[id] or 0
end

-- Items worth remembering in the bank: every consumable the data knows and
-- every item of a preset.
local function TrackedIds()
	local ids = {}
	for id in pairs(ns.Catalog.byId) do ids[id] = true end
	for _, p in ipairs(ns.db.presets) do
		for _, e in ipairs(p.items) do ids[e.id] = true end
	end
	return ids
end

function Stock.ScanBank()
	if not Stock.bankOpen then return end
	local bank = {}
	for id in pairs(TrackedIds()) do
		local n = math.max(0, Count(id, true) - Count(id, false))
		if n > 0 then bank[id] = n end
	end
	ns.char.bank = bank
	ns.char.bankSeen = time and time() or nil
	Stock.Changed()
end

local listeners = {}
function Stock.Listen(fn) table.insert(listeners, fn) end
function Stock.Changed()
	for _, fn in ipairs(listeners) do ns.SafeCall("Stock listener", fn) end
end

-- On opening the bank: what the active preset should take from it.
local function BankReminder()
	local p = ns.Presets.Active()
	if not p then return end
	local parts = {}
	for _, row in ipairs(ns.Presets.Shopping(p)) do
		if row.fromBank > 0 then parts[#parts + 1] = string.format("%dx %s", row.fromBank, ns.Catalog.Name(row.id)) end
	end
	if #parts > 0 then ns.Print("take from the bank for %s: %s", p.name, table.concat(parts, ", ")) end
end

function Stock.OnLogin()
	local scan = ns.Debounce(0.5, Stock.ScanBank)
	ns.On("BANKFRAME_OPENED", function()
		Stock.bankOpen = true
		Stock.ScanBank()
		BankReminder()
	end)
	ns.On("BANKFRAME_CLOSED", function()
		Stock.bankOpen = false
		Stock.Changed()
	end)
	ns.On("PLAYERBANKSLOTS_CHANGED", scan)
	ns.On("BAG_UPDATE_DELAYED", function()
		if Stock.bankOpen then scan() end
		Stock.Changed()
	end)
end
ns.RegisterModule(Stock)
