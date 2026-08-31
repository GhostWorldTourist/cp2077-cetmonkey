-- Balance snapshot
-- Eddies, attributes, perk points, materials, gear tiers -- the things saves do not expose.
--
-- The save's metadata.9.json already gives level, street cred, attributes,
-- skills, playtime, finished quests and quest facts, and that can be read off
-- disk without you doing anything. This covers what metadata does NOT carry:
-- money, inventory, materials, cyberware and equipped gear -- i.e. everything
-- needed to judge the economy and progression curve.
--
-- Appends to log.txt so repeated runs build a time series. Run it whenever
-- something feels off -- too rich, too poor, too spongy -- and the shape over
-- time is what makes the diagnosis rather than any single reading.
--
-- Everything is wrapped: an API that does not exist on this build reports
-- "(unavailable)" rather than killing the run.

local LOG, TRY, APPEND = ...

local function line(label, value)
	local s = string.format("  %-30s %s", label, tostring(value))
	LOG(s)
	APPEND(s)
end

local function attempt(label, fn)
	local ok, v = pcall(fn)
	if ok and v ~= nil then
		line(label, v)
		return v
	end
	line(label, "(unavailable)")
	return nil
end

-- Item quantity by TweakDB path, for money and crafting materials.
local function quantity(player, tdb)
	local ok, v = pcall(function()
		local ts = Game.GetTransactionSystem()
		return ts:GetItemQuantity(player, ItemID.FromTDBID(TweakDBID.new(tdb)))
	end)
	return (ok and v) or nil
end

local function main()
	local player = Game.GetPlayer()
	if not player then
		LOG("no player")
		return
	end

	APPEND("")
	APPEND("========== BALANCE SNAPSHOT ==========")
	LOG("========== BALANCE SNAPSHOT ==========")

	-- ---------------------------------------------------------- progression --
	local dev = nil
	pcall(function()
		dev = PlayerDevelopmentSystem.GetData(player)
	end)

	attempt("level", function()
		return dev:GetLevel()
	end)
	attempt("street cred", function()
		return dev:GetProficiencyLevel(gamedataProficiencyType.StreetCred)
	end)
	attempt("attribute points unspent", function()
		return dev:GetDevPoints(gamedataDevelopmentPointType.Attribute)
	end)
	attempt("perk points unspent", function()
		return dev:GetDevPoints(gamedataDevelopmentPointType.Primary)
	end)
	attempt("relic points unspent", function()
		return dev:GetDevPoints(gamedataDevelopmentPointType.Espionage)
	end)

	LOG("")
	APPEND("")
	local stats = nil
	pcall(function()
		stats = Game.GetStatsSystem()
	end)
	local id = nil
	pcall(function()
		id = player:GetEntityID()
	end)

	local function stat(label, statType)
		attempt(label, function()
			return math.floor(stats:GetStatValue(id, statType) + 0.5)
		end)
	end
	stat("body", gamedataStatType.Strength)
	stat("reflexes", gamedataStatType.Reflexes)
	stat("technical ability", gamedataStatType.TechnicalAbility)
	stat("intelligence", gamedataStatType.Intelligence)
	stat("cool", gamedataStatType.Cool)

	LOG("")
	APPEND("")
	stat("carry capacity", gamedataStatType.CarryCapacity)
	stat("cyberware capacity", gamedataStatType.HumanityTotalMaxValue)
	stat("cyberware capacity used", gamedataStatType.HumanityAllocated)
	stat("cyberware capacity free", gamedataStatType.HumanityAvailable)
	stat("health", gamedataStatType.Health)
	stat("armor", gamedataStatType.Armor)
	stat("RAM", gamedataStatType.Memory)

	-- --------------------------------------------------------------- wallet --
	LOG("")
	APPEND("")
	local money = quantity(player, "Items.money")
	line("eddies", money ~= nil and money or "(unavailable)")

	-- ---------------------------------------------------------- materials ---
	-- Crafting economy: the ratio of these to eddies is what decides whether
	-- crafting is genuinely cheaper than buying.
	LOG("")
	APPEND("")
	local mats = {
		{ "common materials",    "Items.CommonMaterial1" },
		{ "uncommon materials",  "Items.UncommonMaterial1" },
		{ "rare materials",      "Items.RareMaterial1" },
		{ "epic materials",      "Items.EpicMaterial1" },
		{ "legendary materials", "Items.LegendaryMaterial1" },
	}
	for _, m in ipairs(mats) do
		local q = quantity(player, m[2])
		line(m[1], q ~= nil and q or "(unavailable)")
	end

	-- ------------------------------------------------------------ equipped --
	LOG("")
	APPEND("")
	attempt("equipped weapon", function()
		local ts = Game.GetTransactionSystem()
		local w = ts:GetItemInSlot(player, TweakDBID.new("AttachmentSlots.WeaponRight"))
		if not w then
			return nil
		end
		local rec = w:GetItemData():GetID()
		return TDBID.ToStringDEBUG(ItemID.GetTDBID(rec))
	end)

	attempt("cyberdeck", function()
		local ts = Game.GetTransactionSystem()
		local d = ts:GetItemInSlot(player, TweakDBID.new("AttachmentSlots.SystemReplacementCW"))
		if not d then
			return nil
		end
		return TDBID.ToStringDEBUG(ItemID.GetTDBID(d:GetItemData():GetID()))
	end)

	-- ---------------------------------------------------------- Dark Future --
	-- Needs are the other half of the difficulty picture once DF is running.
	LOG("")
	APPEND("")
	local quests = Game.GetQuestsSystem()
	local function fact(label, name)
		local v = nil
		pcall(function()
			v = quests:GetFactStr(name)
		end)
		line(label, v ~= nil and v or "(unavailable)")
	end
	fact("DF: player drunk", "player_drunk")
	fact("street cred (fact)", "street_cred")

	LOG("")
	LOG("appended to log.txt")
end

main()
