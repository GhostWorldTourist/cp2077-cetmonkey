-- CETMonkey -- a toolbox for diagnosing and building Cyberpunk mods.
--
--   Library    reusable scripts from the scripts\ folder. Run any of them with
--              a click, or from its own entry in CET's Bindings tab -- every
--              script gets a real hotkey, registered at load.
--   Crosshair  a toggleable centre-screen crosshair, so the game's own does
--              not have to be left on just to aim at a prop.
--   Teleport   filter and jump to any of AMM's saved locations, and record new
--              ones in AMM's own JSON format.
--
-- Why scripts live on disk: the CET console strips newlines from multi-line
-- pastes, silently concatenating statements into a syntax error. Anything
-- longer than one line has to be read from a file.
--
-- CET is LuaJIT (Lua 5.1): no `load`, no `_G`, no bitwise operators, and no
-- integer subtype. Scripts receive their helpers as chunk varargs:
--
--     local LOG, TRY, APPEND = ...

local M = {}

local SCRIPT_DIR = "scripts"
local OUT_FILE = "output.txt"
local LOG_FILE = "log.txt"
local CONFIG_FILE = "config.lua"

local out = nil
local library = {}          -- { file, title, desc }
-- A script's tick is a MARK, not a switch. Nothing here disables anything:
-- every script stays runnable, and every script keeps its hotkey, ticked or
-- not. The tick exists so a long library can be filtered down to the few you
-- actually use. It was called "enabled" until somebody reasonably assumed
-- unticking a script turned it off, which it never did.
local config = { checked = {}, onlyChecked = false }
local lastStatus = "nothing run yet"

local locations = {}
local filterText = ""
local recordName = "RD My Location"
local tpStatus = ""

local crosshairOn = false
local crosshairSize = 30
local crosshairGap = 0

-- ------------------------------------------------------------- file utils --

local function readFile(name)
	local fh = io.open(name, "r")
	if not fh then
		return nil
	end
	local src = fh:read("*a")
	fh:close()
	return src
end

local function compile(src, chunkname)
	if type(load) == "function" then
		local c, e = load(src, chunkname)
		return c, e, "load"
	end
	if type(loadstring) == "function" then
		local c, e = loadstring(src, chunkname)
		return c, e, "loadstring"
	end
	return nil, "no loadstring available", "none"
end

-- ---------------------------------------------------------------- logging --

local function LOG(...)
	local n = select("#", ...)
	local parts = {}
	for i = 1, n do
		parts[i] = tostring((select(i, ...)))
	end
	local line = table.concat(parts, " ")
	pcall(function()
		print("[monkey] " .. line)
	end)
	if out then
		out:write(line, "\n")
		out:flush() -- flush per line: a later error must not lose what we learned
	end
end

-- Appends to log.txt, which is never truncated. Use for "walk the room and
-- fire at things" workflows where each run adds to a growing list.
local function APPEND(line)
	local fh = io.open(LOG_FILE, "a")
	if fh then
		fh:write(tostring(line), "\n")
		fh:close()
	end
end

-- Call a method that may not exist on this object; log only if it works.
-- Lets one script interrogate an unknown type without erroring.
local function TRY(label, fn)
	local ok, v = pcall(fn)
	if ok and v ~= nil then
		LOG(string.format("%-18s %s", label, tostring(v)))
	elseif not ok then
		LOG(string.format("%-18s (unavailable)", label))
	end
end

-- ----------------------------------------------------------------- config --

local function saveConfig()
	local fh = io.open(CONFIG_FILE, "w")
	if not fh then
		return
	end
	fh:write("-- CETMonkey settings. Written by the mod; safe to delete.\n")
	fh:write("return {\n  checked = {\n")
	for file, on in pairs(config.checked) do
		if on then
			fh:write(string.format("    [%q] = true,\n", file))
		end
	end
	fh:write("  },\n")
	fh:write(string.format("  onlyChecked = %s,\n", tostring(config.onlyChecked and true or false)))
	fh:write("}\n")
	fh:close()
end

local function loadConfig()
	local src = readFile(CONFIG_FILE)
	if not src then
		return
	end
	local chunk = compile(src, CONFIG_FILE)
	if not chunk then
		return
	end
	local ok, t = pcall(chunk)
	if ok and type(t) == "table" then
		-- `enabled` is the old name for `checked`. Read either, so an existing
		-- config keeps its marks instead of silently coming back blank.
		config.checked = t.checked or t.enabled or {}
		config.onlyChecked = t.onlyChecked and true or false
	end
end

-- ---------------------------------------------------------------- library --

-- A script's first two comment lines are its title and description, so the
-- library reads like documentation without a separate manifest to maintain.
local function describe(src)
	local title, desc = nil, nil
	for line in src:gmatch("[^\r\n]+") do
		local text = line:match("^%s*%-%-%s?(.*)$")
		if not text then
			break
		end
		text = text:gsub("%s+$", "")
		if text ~= "" then
			if not title then
				title = text
			elseif not desc then
				desc = text
				break
			end
		end
	end
	return title, desc
end

local function scanLibrary()
	library = {}

	local files = {}
	-- CET exposes dir(); fall back to a manifest if this build does not.
	local ok = pcall(function()
		for _, entry in ipairs(dir(SCRIPT_DIR) or {}) do
			if entry.name and entry.name:match("%.lua$") then
				table.insert(files, entry.name)
			end
		end
	end)
	if not ok or #files == 0 then
		local manifest = readFile(SCRIPT_DIR .. "/manifest.lua")
		if manifest then
			local chunk = compile(manifest, "manifest")
			if chunk then
				local ok2, list = pcall(chunk)
				if ok2 and type(list) == "table" then
					files = list
				end
			end
		end
	end

	table.sort(files)
	for _, file in ipairs(files) do
		if file ~= "manifest.lua" then
			local src = readFile(SCRIPT_DIR .. "/" .. file)
			if src then
				local title, desc = describe(src)
				table.insert(library, {
					file = file,
					title = title or file,
					desc = desc or "",
				})
			end
		end
	end
	return #library
end

function M.run(file)
	if not file then
		lastStatus = "no script selected"
		return
	end

	out = io.open(OUT_FILE, "w")
	LOG("==== " .. file .. " ====")

	local ok, err = pcall(function()
		local src = readFile(SCRIPT_DIR .. "/" .. file)
		if not src then
			LOG("not found: " .. SCRIPT_DIR .. "/" .. file)
			return
		end
		local chunk, cerr, how = compile(src, file)
		if not chunk then
			LOG("COMPILE ERROR (via " .. tostring(how) .. "):", cerr)
			return
		end
		local ran, rerr = pcall(chunk, LOG, TRY, APPEND)
		if not ran then
			LOG("RUNTIME ERROR:", rerr)
		end
	end)

	if not ok and out then
		out:write("LOADER ERROR: " .. tostring(err) .. "\n")
		out:flush()
	end

	if out then
		out:close()
		out = nil
	end
	lastStatus = "ran " .. file .. " -- see " .. OUT_FILE
	pcall(function()
		print("[monkey] " .. lastStatus)
	end)
end

-- -------------------------------------------------------------- teleport ---

local function loadLocations()
	local src = readFile("locations.lua")
	if not src then
		return {}
	end
	local chunk = compile(src, "locations.lua")
	if not chunk then
		return {}
	end
	local ok, list = pcall(chunk)
	if ok and type(list) == "table" then
		return list
	end
	return {}
end

local function teleportTo(entry)
	local player = Game.GetPlayer()
	if not player then
		tpStatus = "no player"
		return
	end
	local pos = Vector4.new(entry.x, entry.y, entry.z, entry.w or 1)
	local ang = EulerAngles.new(0, 0, entry.yaw or 0)
	local ok = pcall(function()
		Game.GetTeleportationFacility():Teleport(player, pos, ang)
	end)
	if not ok then
		ok = pcall(function()
			Game.TeleportPlayerToPosition(entry.x, entry.y, entry.z)
		end)
	end
	tpStatus = ok and ("jumped to " .. entry.name) or "teleport failed"
end

-- Writes AMM's own location format, so the file can be dropped straight into
-- AppearanceMenuMod\User\Locations and AMM will list it.
local function recordHere(name)
	local player = Game.GetPlayer()
	if not player then
		tpStatus = "no player"
		return
	end
	local pos = player:GetWorldPosition()
	local yaw = 0
	pcall(function()
		yaw = player:GetWorldOrientation():ToEulerAngles().yaw
	end)
	local safe = name:gsub("[^%w%s%-_%.]", "")
	if safe == "" then
		safe = "Recorded Location"
	end
	local fh = io.open(safe .. ".json", "w")
	if not fh then
		tpStatus = "could not write " .. safe .. ".json"
		return
	end
	fh:write(string.format(
		'{\n    "x": %.10f,\n    "z": %.10f,\n    "loc_name": "%s",\n    "yaw": %.10f,\n    "w": 1,\n    "y": %.10f\n}\n',
		pos.x, pos.z, safe, yaw, pos.y))
	fh:close()
	tpStatus = "wrote " .. safe .. ".json"
end

-- ------------------------------------------------------------- crosshair ---

-- Click-through, backgroundless, full-screen: shows with the overlay closed
-- and never takes input from the game.
local function drawCrosshair()
	local width, height = GetDisplayResolution()
	local cx, cy = width / 2, height / 2

	ImGui.SetNextWindowPos(0, 0, ImGuiCond.Always)
	ImGui.SetNextWindowSize(width, height, ImGuiCond.Always)

	local flags = ImGuiWindowFlags.NoTitleBar + ImGuiWindowFlags.NoResize
		+ ImGuiWindowFlags.NoMove + ImGuiWindowFlags.NoScrollbar
		+ ImGuiWindowFlags.NoSavedSettings + ImGuiWindowFlags.NoInputs
		+ ImGuiWindowFlags.NoBackground + ImGuiWindowFlags.NoFocusOnAppearing
		+ ImGuiWindowFlags.NoBringToFrontOnFocus

	if ImGui.Begin("##monkey_crosshair", true, flags) then
		local dl = ImGui.GetWindowDrawList()
		local white, black = 0xFFFFFFFF, 0xAA000000
		for _, o in ipairs({ { 1, black, 3 }, { 0, white, 1.5 } }) do
			local off, colour, thick = o[1], o[2], o[3]
			ImGui.ImDrawListAddLine(dl, cx - crosshairSize + off, cy + off, cx - crosshairGap + off, cy + off, colour, thick)
			ImGui.ImDrawListAddLine(dl, cx + crosshairGap + off, cy + off, cx + crosshairSize + off, cy + off, colour, thick)
			ImGui.ImDrawListAddLine(dl, cx + off, cy - crosshairSize + off, cx + off, cy - crosshairGap + off, colour, thick)
			ImGui.ImDrawListAddLine(dl, cx + off, cy + crosshairGap + off, cx + off, cy + crosshairSize + off, colour, thick)
		end
		ImGui.ImDrawListAddCircleFilled(dl, cx, cy, 1.5, white)
	end
	ImGui.End()
end

-- ------------------------------------------------------------------- CET ---

-- Scan at load, not in onInit: registerHotkey only takes effect while the mod
-- is loading, so the library has to be known before the loop below runs. That
-- is also why a newly added script needs a mod reload before its binding shows
-- up in CET's Bindings tab -- there is no way to register one later.
loadConfig()
scanLibrary()

for _, item in ipairs(library) do
	-- CET hotkey ids must be stable and identifier-safe; the filename is both.
	local id = "run_" .. item.file:gsub("%.lua$", ""):gsub("[^%w]", "_")
	local file = item.file
	registerHotkey(id, "Run: " .. item.title, function()
		M.run(file)
	end)
end

registerForEvent("onInit", function()
	locations = loadLocations()
	print(string.format("[monkey] ready -- %d scripts, %d locations", #library, #locations))
end)

registerHotkey("monkey_crosshair", "Toggle crosshair", function()
	crosshairOn = not crosshairOn
end)

registerHotkey("monkey_record", "Record location here", function()
	recordHere(recordName)
end)

local showWindow = false
registerForEvent("onOverlayOpen", function()
	showWindow = true
end)
registerForEvent("onOverlayClose", function()
	showWindow = false
end)

registerForEvent("onDraw", function()
	if crosshairOn then
		pcall(drawCrosshair)
	end
	if not showWindow then
		return
	end

	ImGui.SetNextWindowSize(520, 620, ImGuiCond.FirstUseEver)
	if ImGui.Begin("CETMonkey") then

		if ImGui.CollapsingHeader("Library", ImGuiTreeNodeFlags.DefaultOpen) then
			ImGui.TextDisabled(string.format("%d scripts in %s\\", #library, SCRIPT_DIR))
			ImGui.SameLine()
			if ImGui.SmallButton("rescan") then
				scanLibrary()
			end
			-- Capture `changed` and save. Without it the filter reverted to off
			-- on every reload, because nothing ever wrote it down.
			local filterChanged
			config.onlyChecked, filterChanged = ImGui.Checkbox("show only checked", config.onlyChecked)
			if filterChanged then
				saveConfig()
			end
			if ImGui.IsItemHovered() then
				ImGui.SetTooltip("A tick is a bookmark, not a switch.\nUnticked scripts still run and still keep their hotkey.")
			end
			ImGui.Separator()

			local listed = 0
			for _, item in ipairs(library) do
				local on = config.checked[item.file] and true or false
				if not config.onlyChecked or on then
					listed = listed + 1
					local changed
					on, changed = ImGui.Checkbox("##chk_" .. item.file, on)
					if changed then
						config.checked[item.file] = on or nil
						saveConfig()
					end
					ImGui.SameLine()
					if ImGui.Button("run##" .. item.file, 44, 20) then
						M.run(item.file)
					end
					ImGui.SameLine()
					ImGui.Text(item.title)
					if item.desc ~= "" then
						ImGui.TextDisabled("        " .. item.desc)
					end
				end
			end

			-- An empty list looks broken. Say which of the two reasons it is,
			-- because the filter one is a setting the player can undo and the
			-- other one is a missing folder.
			if listed == 0 then
				if config.onlyChecked and #library > 0 then
					ImGui.TextDisabled(string.format("Nothing ticked yet, so nothing is listed. %d script(s) are here -", #library))
					ImGui.TextDisabled("untick the box above to see them.")
				else
					ImGui.TextDisabled("No scripts found. Expected them in " .. SCRIPT_DIR .. "\\ beside init.lua.")
				end
			end

			ImGui.Separator()
			ImGui.TextWrapped(lastStatus)
		end

		if ImGui.CollapsingHeader("Crosshair") then
			local changed
			crosshairOn, changed = ImGui.Checkbox("Show crosshair", crosshairOn)
			crosshairSize = ImGui.SliderInt("size", crosshairSize, 0, 60)
			crosshairGap = ImGui.SliderInt("gap", crosshairGap, 0, 20)
		end

		if ImGui.CollapsingHeader("Teleport") then
			ImGui.TextDisabled(string.format("%d locations from AMM", #locations))
			filterText = ImGui.InputText("filter", filterText, 100)
			ImGui.Separator()
			local needle = filterText:lower()
			local shown = 0
			for _, entry in ipairs(locations) do
				if shown >= 40 then
					break
				end
				if needle == "" or entry.name:lower():find(needle, 1, true) then
					shown = shown + 1
					if ImGui.Button("go##" .. entry.name, 40, 20) then
						teleportTo(entry)
					end
					ImGui.SameLine()
					ImGui.Text(entry.name)
				end
			end
			if shown >= 40 then
				ImGui.TextDisabled("... narrow the filter")
			end
			ImGui.Separator()
			recordName = ImGui.InputText("name", recordName, 100)
			if ImGui.Button("Record here", 200, 26) then
				recordHere(recordName)
			end
			ImGui.Text(tpStatus)
		end
	end
	ImGui.End()
end)

return M
