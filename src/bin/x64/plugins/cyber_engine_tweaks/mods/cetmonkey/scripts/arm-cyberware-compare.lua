-- Compare arm cyberware variants
-- Physical vs Chemical/Electric/Thermal at one quality tier, side by side.
--
-- Built to answer a balance question: the elemental variants feel strictly
-- better than the plain ones, and we want real numbers before designing a buff.
-- What matters is the capacity cost (the UI's "Cyberware Capacity" is the
-- Humanity stat family internally), the raw damage, crit, and whatever the
-- elemental versions apply that the plain ones do not.
--
-- Record naming, confirmed from the game's own data:
--     physical  Items.AdvancedMantisBladesLegendary
--     elemental Items.AdvancedMantisBladesThermalLegendary
-- i.e. the element is infixed before the quality. Monowire and Gorilla Arms
-- are ASSUMED to follow the same pattern; the script probes and reports which
-- names actually resolve, so a miss tells us the real name rather than failing.
--
-- Change QUALITY below to compare a different tier.

local LOG, TRY, APPEND = ...

local QUALITY = "Legendary"        -- Uncommon | Rare | Epic | Legendary

local FAMILIES = {
	{ label = "Mantis Blades", base = "Items.AdvancedMantisBlades" },
	{ label = "Monowire",      base = "Items.AdvancedNanoWires"    },
	{ label = "Gorilla Arms",  base = "Items.AdvancedStrongArms"   },
}

local ELEMENTS = { "", "Chemical", "Electric", "Thermal" }

-- Flats worth printing directly if the record carries them. Anything absent is
-- reported as "-" rather than skipped, so a missing field is visible.
local DIRECT_FLATS = {
	"quality", "damageType", "humanityCost", "statusEffects", "attacks",
}

local function flat(path)
	local ok, v = pcall(function() return TweakDB:GetFlat(path) end)
	if not ok then return nil end
	return v
end

local function exists(record)
	local ok, r = pcall(function() return TweakDB:GetRecord(record) end)
	if ok and r then return true end
	-- some records resolve as flats even when GetRecord is unhappy
	return flat(record .. ".displayName") ~= nil
end

local function localized(record)
	local key = flat(record .. ".displayName")
	if not key then return "?" end
	local ok, text = pcall(function() return Game.GetLocalizedText(key) end)
	return (ok and text ~= "" and text) or "?"
end

local function scalar(v)
	if v == nil then return "-" end
	if type(v) == "table" then
		if v.value ~= nil then return tostring(v.value) end
		return "table[" .. tostring(#v) .. "]"
	end
	return tostring(v)
end

-- Resolve one entry of a statModifiers array into a readable line.
local function describeModifier(name)
	local statType = flat(name .. ".statType")
	local modType  = flat(name .. ".modifierType")
	local value    = flat(name .. ".value")
	local refStat  = flat(name .. ".refStat")
	local opSymbol = flat(name .. ".opSymbol")

	local st = statType and tostring(statType.value or statType) or "?"
	st = st:gsub("^BaseStats%.", "")

	local mt = modType and tostring(modType.value or modType) or "?"

	if value ~= nil then
		return string.format("%-34s %-10s %s", st, mt, tostring(value))
	end
	if refStat ~= nil then
		local rs = tostring(refStat.value or refStat):gsub("^BaseStats%.", "")
		return string.format("%-34s %-10s from %s %s", st, mt, rs,
			opSymbol and tostring(opSymbol.value or opSymbol) or "")
	end
	return string.format("%-34s %-10s (curve or nested)", st, mt)
end

local function dumpModifiers(record, indent)
	local mods = flat(record .. ".statModifiers")
	if type(mods) ~= "table" then
		LOG(indent .. "statModifiers: " .. scalar(mods))
		return
	end
	LOG(indent .. string.format("statModifiers: %d", #mods))
	for _, m in ipairs(mods) do
		local name = tostring(m.value or m)
		LOG(indent .. "  " .. describeModifier(name))
	end
end

local function dumpRecord(record)
	LOG("")
	LOG("---- " .. record)
	if not exists(record) then
		LOG("     (no such record)")
		return false
	end
	LOG("     display : " .. localized(record))
	for _, f in ipairs(DIRECT_FLATS) do
		local v = flat(record .. "." .. f)
		if v ~= nil then
			LOG(string.format("     %-14s %s", f, scalar(v)))
		end
	end
	dumpModifiers(record, "     ")
	return true
end

local function main()
	APPEND("")
	APPEND("===== ARM CYBERWARE COMPARE (" .. QUALITY .. ") =====")
	LOG("===== ARM CYBERWARE COMPARE (" .. QUALITY .. ") =====")
	LOG("Physical is the variant with no element in the name.")

	local found, missing = 0, {}

	for _, fam in ipairs(FAMILIES) do
		LOG("")
		LOG("##########  " .. fam.label .. "  ##########")
		for _, el in ipairs(ELEMENTS) do
			local record = fam.base .. el .. QUALITY
			if dumpRecord(record) then
				found = found + 1
			else
				table.insert(missing, record)
			end
		end
	end

	LOG("")
	LOG(string.format("resolved %d records", found))
	if #missing > 0 then
		LOG("NOT FOUND -- the naming guess was wrong for these:")
		for _, m in ipairs(missing) do LOG("  " .. m) end
		LOG("Search the TweakDB string dump for the real names.")
	end
	LOG("")
	LOG("appended a marker to log.txt; full detail is in output.txt")
end

main()
