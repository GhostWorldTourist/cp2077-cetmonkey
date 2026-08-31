-- Dump a vendor's stock
-- Every item a vendor lists, with quality and the price records behind it.
--
-- Reads Vendors.<id>.itemStock from the live TweakDB, so it shows stock AFTER
-- mods have rewritten it -- which is what the vendor will actually offer, not
-- what the base game shipped.
--
-- Edit VENDORS below. Vendor IDs look like wat_kab_netrunner_01. An NPC's
-- vendor ID can be read with identify-target.

local LOG, TRY, APPEND = ...

local VENDORS = {
	{ id = "Vendors.wat_kab_netrunner_01", label = "Edge Net (Kabuki)" },
	{ id = "Vendors.wat_kab_ripperdoc_02", label = "Charles Bucks (Kabuki)" },
}

-- Only list items whose record name contains this. "" lists everything.
local FILTER = ""

local function flat(path)
	local ok, v = pcall(function()
		return TweakDB:GetFlat(path)
	end)
	return ok and v or nil
end

local function localized(record)
	local key = flat(record .. ".displayName")
	if not key then
		return "?"
	end
	local ok, text = pcall(function()
		return Game.GetLocalizedText(key)
	end)
	return (ok and text ~= "" and text) or "?"
end

local function priceLevers(item)
	local buy = flat(item .. ".buyPrice")
	if type(buy) ~= "table" then
		return ""
	end
	local parts = {}
	for _, c in ipairs(buy) do
		local name = tostring(c.value or c):gsub("^Price%.", "")
		local v = flat("Price." .. name .. ".value")
		table.insert(parts, v ~= nil and string.format("%s=%s", name, tostring(v)) or name)
	end
	return table.concat(parts, "  ")
end

local function main()
	for _, vendor in ipairs(VENDORS) do
		LOG("========== " .. vendor.label .. "  " .. vendor.id .. " ==========")
		local stock = flat(vendor.id .. ".itemStock")
		if type(stock) ~= "table" then
			LOG("  no itemStock -- wrong vendor id?")
		else
			LOG(string.format("  %d stock entries", #stock))
			local seen, shown = {}, 0
			for _, e in ipairs(stock) do
				local entry = e and e.value
				if entry then
					local item = flat(entry .. ".item")
					local itemName = item and item.value
					if itemName and not seen[itemName] and (FILTER == "" or itemName:find(FILTER)) then
						seen[itemName] = true
						shown = shown + 1
						local q = flat(itemName .. ".quality")
						LOG(string.format("  %-34s %-12s %s",
							localized(itemName),
							q and tostring(q.value):gsub("^Quality%.", "") or "?",
							itemName:gsub("^Items%.", "")))
						local levers = priceLevers(itemName)
						if levers ~= "" then
							LOG("      " .. levers)
						end
					end
				end
			end
			LOG(string.format("  %d distinct items shown", shown))
		end
		LOG("")
	end
	LOG("---------- done ----------")
end

main()
