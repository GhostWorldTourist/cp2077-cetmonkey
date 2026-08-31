-- List active status effects
-- Every effect on the player, including ones with no UI and no stats-screen row.
--
-- Why this exists: an effect only appears under Character > Stats if its record
-- carries UIData. Plenty of modded effects are applied purely as stat carriers
-- and never declare any, so they show a HUD icon (or nothing at all) and cannot
-- be identified from the UI. The uiData column is the answer to "why can't I
-- see this anywhere".
--
-- Every field is read through pcall. The effect worth finding is usually the
-- one whose display data does not resolve -- a dump that dies on it, or quietly
-- skips it, hides the only row that mattered.
--
-- Also appends one line per effect to log.txt, so effects can be sampled
-- repeatedly (before a kill, after a kill) and compared afterwards.

local LOG, TRY, APPEND = ...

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

	local fx = firstArray(Game.GetStatusEffectSystem():GetAppliedEffects(player:GetEntityID()))
	if not fx then
		LOG("could not read status effects")
		return
	end

	LOG(string.format("%d active effect(s)", #fx))
	LOG("")
	LOG(string.format("  %-52s %-6s %-9s %-10s %s", "record", "stacks", "remaining", "uiData", "name"))

	local hidden = 0
	for i = 1, #fx do
		local e = fx[i]
		local rec = nil
		local ok = pcall(function()
			rec = e:GetRecord()
		end)

		local id, ui, name = "<no record>", "?", "-"
		if ok and rec then
			id = str(function()
				return TDBID.ToStringDEBUG(rec:GetID())
			end)
			local data = nil
			local hasUI = pcall(function()
				data = rec:UIData()
			end)
			if hasUI and data then
				ui = "yes"
				name = str(function()
					return Game.GetLocalizedText(NameToString(data:DisplayName()))
				end, "-")
			else
				ui = "NONE"
				hidden = hidden + 1
			end
		end

		local line = string.format("  %-52s %-6s %-9s %-10s %s",
			id,
			str(function() return e:GetStackCount() end, "?"),
			str(function() return e:GetRemainingDuration() end, "?"),
			ui, name)
		LOG(line)
		APPEND(line)
	end

	LOG("")
	if hidden > 0 then
		LOG(string.format("%d effect(s) have NO UIData -- these cannot appear under Character > Stats", hidden))
		LOG("That is how they are written, not a fault in the stats screen.")
	end
	LOG("---------- done ----------")
end

main()
