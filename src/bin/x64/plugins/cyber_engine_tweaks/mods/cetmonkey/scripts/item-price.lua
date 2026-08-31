-- Explain an item's price
-- Breaks buyPrice into its Price.* records, and lists anything pre-installed in it.
--
-- Item price is not a number on the item: .buyPrice is an ARRAY of Price.*
-- records combined at runtime, and Price.ItemQualityMultiplier is a curve
-- lookup rather than a value. Two items with identical formulas can still
-- differ wildly in price -- usually because one ships with parts in its
-- slotPartList, and attached parts are billed with the item.
--
-- That is why the Militech Paraline MK.I costs ~5x the Arasaka Shadow MK.I:
-- it comes with three quickhacks already in it.
--
-- Edit ITEMS below.

local LOG, TRY, APPEND = ...

local ITEMS = {
	"Items.AdvancedMilitechParalineMKICommon",
	"Items.AdvancedArasakaShadowMKICommon",
}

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

local function dumpPrice(item, indent)
	local buy = flat(item .. ".buyPrice")
	if type(buy) ~= "table" then
		LOG(indent .. "buyPrice: " .. tostring(buy))
		return
	end
	for _, c in ipairs(buy) do
		local name = tostring(c.value or c)
		local v = flat(name .. ".value")
		LOG(indent .. "- " .. name .. (v ~= nil and (" = " .. tostring(v)) or "  (curve, no scalar)"))
	end
end

local function main()
	for _, item in ipairs(ITEMS) do
		LOG("========== " .. item:gsub("^Items%.", "") .. " ==========")
		LOG("  display: " .. localized(item))
		local q = flat(item .. ".quality")
		LOG("  quality: " .. tostring(q and q.value or "?"))
		LOG("  buyPrice components:")
		dumpPrice(item, "    ")

		local parts = flat(item .. ".slotPartList")
		if type(parts) ~= "table" then
			LOG("  slotPartList: none -- nothing pre-installed")
		else
			LOG(string.format("  slotPartList: %d entries", #parts))
			for i, entry in ipairs(parts) do
				local entryName = tostring(entry.value or entry)
				local slot = flat(entryName .. ".slot")
				LOG(string.format("  [%d] slot %s", i, tostring(slot and (slot.value or slot) or "?")))
				local list = flat(entryName .. ".itemPartList")
				if type(list) == "table" then
					for _, sub in ipairs(list) do
						local subName = tostring(sub.value or sub)
						local subItem = flat(subName .. ".item")
						local name = subItem and tostring(subItem.value or subItem) or subName
						LOG("      part: " .. name .. "  (" .. localized(name) .. ")")
						dumpPrice(name, "        ")
					end
				end
			end
		end
		LOG("")
	end
	LOG("---------- done ----------")
end

main()
