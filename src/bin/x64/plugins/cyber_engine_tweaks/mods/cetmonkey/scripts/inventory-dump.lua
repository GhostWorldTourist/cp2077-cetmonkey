-- Dump the player inventory
-- Every carried item with its record path, and whether that record still resolves.
--
-- The record column is the point. An item whose TweakDB record is gone -- the
-- mod that defined it was uninstalled, renamed, or updated -- stays in the save
-- as a live instance. It can still equip and still carry stats, but it renders
-- no name, no icon and no appearance, and it is absent from the lists that
-- filter on display data. MISSING marks those.
--
-- Templates leak the same way. A record that exists only as a $base for real
-- variants has no displayName or appearanceName of its own, so if a loot mod
-- enumerates records rather than curated lists, the template itself can drop.
-- Those resolve fine but show a blank equipArea or an odd doubled name.

local LOG, TRY, APPEND = ...

-- Only list items whose record path contains this. "" lists everything.
local FILTER = ""

local function str(fn, d)
	local ok, v = pcall(fn)
	if not ok then
		return "<THREW>"
	end
	if v == nil then
		return d or "<nil>"
	end
	return tostring(v)
end

-- Take whichever return slot holds an indexable array, preferring the LAST --
-- redscript out-params are appended after the real return value.
--
-- Call it as firstArray(obj:Method(args)) so every return slot is forwarded.
-- Do NOT collect the returns into a table literal first: a nil in slot 1 puts a
-- hole in that table, ipairs stops dead at it, and a single-return call is read
-- as "no array found". That cost a run that reported "could not read status
-- effects" while the array was sitting in slot 1 the whole time.
local function firstArray(...)
	for i = select("#", ...), 1, -1 do
		local c = select(i, ...)
		if c ~= nil and type(c) ~= "boolean" then
			local ok, n = pcall(function()
				return #c
			end)
			if ok and n ~= nil then
				return c
			end
		end
	end
	return nil
end

local function main()
	local player = Game.GetPlayer()
	if not player then
		LOG("no player")
		return
	end

	local items = firstArray(Game.GetTransactionSystem():GetItemList(player))
	if not items then
		LOG("could not read item list")
		return
	end

	LOG(string.format("%d item(s)", #items))
	LOG("")
	LOG(string.format("  %-3s %-56s %-5s %-8s %s", "n", "record", "qty", "resolves", "equipArea"))

	local broken = {}
	for i = 1, #items do
		local v = items[i]
		local id = nil
		pcall(function()
			id = v:GetID()
		end)

		local path = "<no id>"
		if id then
			path = str(function()
				return TDBID.ToStringDEBUG(ItemID.GetTDBID(id))
			end)
		end

		if FILTER == "" or path:find(FILTER) then
			local rec = nil
			if id then
				pcall(function()
					rec = RPGManager.GetItemRecord(id)
				end)
			end
			local resolves = rec and "ok" or "MISSING"
			local area = "-"
			if rec then
				area = str(function()
					return rec:EquipArea():EnumName()
				end, "-")
			end
			if not rec then
				table.insert(broken, string.format("%d  %s", i, path))
			end

			LOG(string.format("  %-3d %-56s %-5s %-8s %s",
				i, path, str(function() return v:GetQuantity() end, "?"), resolves, area))
		end
	end

	LOG("")
	if #broken > 0 then
		LOG(string.format("%d item(s) have NO record -- left behind by a removed or renamed mod:", #broken))
		for _, b in ipairs(broken) do
			LOG("  " .. b)
		end
		LOG("These cannot be sold, shown or disassembled normally.")
	else
		LOG("every item resolves to a live record")
	end
	LOG("---------- done ----------")
end

main()
