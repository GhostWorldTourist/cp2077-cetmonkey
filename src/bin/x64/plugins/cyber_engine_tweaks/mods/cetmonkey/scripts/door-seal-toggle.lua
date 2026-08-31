-- Seal or unseal the door you are looking at
-- Proven technique behind the Vik clinic mod. State persists in the save.
--
-- Aim at a door and run. If it is open it gets closed and sealed; if already
-- sealed it is unsealed and unlocked.
--
-- Close BEFORE sealing: sealing an open door leaves it standing open and
-- merely un-interactable.
--
-- Two routes are tried. ExecutePSAction drives the controller the way it
-- drives itself. QueuePSEvent goes through the persistency system, which is
-- what Eviction Notice uses on apartment doors -- it needs a PersistentID
-- built from the entity ID plus the component name "controller".

local LOG, TRY, APPEND = ...

local function main()
	local player = Game.GetPlayer()
	local ts = Game.GetTargetingSystem()
	local target = nil
	pcall(function()
		target = ts:GetLookAtObject(player, true, false)
	end)
	if not target then
		LOG("nothing under the crosshair")
		return
	end

	local cls = "?"
	pcall(function()
		cls = target:GetClassName().value
	end)
	LOG("target class: " .. cls)
	if cls ~= "Door" then
		LOG("not a Door -- refusing to act")
		return
	end

	local hash = target:GetEntityID().hash
	LOG(string.format("entityID: 0x%016X   (lua type %s)", hash, type(hash)))

	local ps = target:GetDevicePS()
	if not ps then
		LOG("no device PS")
		return
	end

	local sealed = false
	pcall(function()
		sealed = ps:IsSealed()
	end)
	LOG("currently sealed: " .. tostring(sealed))

	local okA = pcall(function()
		if sealed then
			ps:ExecutePSAction(ps:ActionQuestForceUnseal(), ps)
			ps:ExecutePSAction(ps:ActionQuestForceUnlock(), ps)
		else
			ps:ExecutePSAction(ps:ActionQuestForceCloseImmediate(), ps)
			ps:ExecutePSAction(ps:ActionQuestForceSeal(), ps)
		end
	end)
	LOG("route A ExecutePSAction: " .. (okA and "OK" or "failed"))

	if not okA then
		local okB = pcall(function()
			local pid = CreatePersistentID(target:GetEntityID(), "controller")
			local p = Game.GetPersistencySystem()
			if sealed then
				p:QueuePSEvent(pid, "DoorControllerPS", ps:ActionQuestForceUnseal())
				p:QueuePSEvent(pid, "DoorControllerPS", ps:ActionQuestForceUnlock())
			else
				p:QueuePSEvent(pid, "DoorControllerPS", ps:ActionQuestForceCloseImmediate())
				p:QueuePSEvent(pid, "DoorControllerPS", ps:ActionQuestForceSeal())
			end
		end)
		LOG("route B QueuePSEvent: " .. (okB and "OK" or "failed"))
	end

	LOG(sealed and "should now be OPEN" or "should now be SEALED")
end

main()
