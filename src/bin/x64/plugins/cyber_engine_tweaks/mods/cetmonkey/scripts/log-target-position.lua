-- Log where you are aiming, for identifying scenery
-- Appends to log.txt. Fire at each prop in turn; positions get ray-matched offline.
--
-- Most decor is a static mesh, not an entity, so the crosshair returns nothing
-- and there is no ID to read. Instead this records your position and facing;
-- a node table plus forward = (-sin(yaw), cos(yaw)) identifies the prop by ray.
-- This is how the dumpster's props were found.
--
-- Get within a couple of metres and aim square: from across a room the ray
-- passes near several candidates and the match becomes a guess.

local LOG, TRY, APPEND = ...

local function main()
	local player = Game.GetPlayer()
	if not player then
		LOG("no player")
		return
	end

	local me = player:GetWorldPosition()
	local yaw = 0
	pcall(function()
		yaw = player:GetWorldOrientation():ToEulerAngles().yaw
	end)

	-- An entity may still be under the crosshair; if so, record it exactly,
	-- since that beats a ray match every time.
	local ts = Game.GetTargetingSystem()
	local target = nil
	pcall(function()
		target = ts:GetLookAtObject(player, true, false)
	end)

	APPEND("---- entry ----")

	if target then
		local cls, pos = "?", nil
		pcall(function()
			cls = target:GetClassName().value
		end)
		pcall(function()
			pos = target:GetWorldPosition()
		end)
		local line = string.format("  ENTITY class=%s", cls)
		LOG(line)
		APPEND(line)
		if pos then
			local l2 = string.format("  target x=%.3f y=%.3f z=%.3f", pos.x, pos.y, pos.z)
			LOG(l2)
			APPEND(l2)
		end
	else
		LOG("  NO-ENTITY (static mesh?)")
		APPEND("  NO-ENTITY (static mesh?)")
	end

	local line = string.format("  player x=%.3f y=%.3f z=%.3f yaw=%.1f", me.x, me.y, me.z, yaw)
	LOG(line)
	APPEND(line)
	LOG("appended to log.txt")
end

main()
