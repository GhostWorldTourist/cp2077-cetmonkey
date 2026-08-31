-- Identify what is under the crosshair
-- Class, entity ID, device state, TweakDB record and vendor ID. Used to find Vik's door.
--
-- Works on entities: doors, devices, lights, NPCs, vendors. Static meshes are
-- not entities and will report nothing -- use log-target-position for those.

local LOG, TRY, APPEND = ...

local function main()
	local player = Game.GetPlayer()
	if not player then
		LOG("no player")
		return
	end

	local ts = Game.GetTargetingSystem()
	local target = nil
	pcall(function()
		target = ts:GetLookAtObject(player, true, false)
	end)
	if not target then
		pcall(function()
			target = ts:GetLookAtObject(player)
		end)
	end

	if not target then
		LOG("nothing under the crosshair -- if it is scenery, it is a static mesh, not an entity")
		return
	end

	LOG("---------- target ----------")
	TRY("class", function()
		return target:GetClassName().value
	end)
	TRY("entityID", function()
		return string.format("0x%016X", target:GetEntityID().hash)
	end)
	TRY("displayName", function()
		return target:GetDisplayName()
	end)
	TRY("position", function()
		local p = target:GetWorldPosition()
		return string.format("x=%.3f y=%.3f z=%.3f", p.x, p.y, p.z)
	end)

	-- 64-bit hashes arrive as FFI cdata. "cdata" means the full value survived;
	-- "number" would mean a lossy double, which matters above 2^53.
	TRY("hash lua type", function()
		return type(target:GetEntityID().hash)
	end)

	local record = nil
	pcall(function()
		record = TDBID.ToStringDEBUG(target:GetRecordID())
	end)
	if record and record ~= "" then
		LOG(string.format("%-18s %s", "record", record))
		TRY("vendorID", function()
			local v = TweakDB:GetFlat(record .. ".vendorID")
			return v and (v.value or tostring(v)) or nil
		end)
	end

	LOG("---------- device state ----------")
	local ps = nil
	pcall(function()
		ps = target:GetDevicePS()
	end)
	if not ps then
		LOG("no device PS (not a device)")
	else
		TRY("ps class", function()
			return ps:GetClassName().value
		end)
		-- The PersistentID is the durable handle a mod can address across loads.
		-- Component name "controller" is what doors and most devices use.
		TRY("persistent lookup", function()
			local pid = CreatePersistentID(target:GetEntityID(), "controller")
			local obj = Game.GetPersistencySystem():GetConstAccessToPSObject(pid, ps:GetClassName().value)
			return obj and ("resolves as " .. obj:GetClassName().value) or "did not resolve"
		end)
	end

	LOG("---------- done ----------")
end

main()
