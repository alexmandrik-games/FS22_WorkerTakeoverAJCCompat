--
-- FS22 Worker Takeover + Attacher Joint Control compatibility
--
-- Keeps cutter/header working height when the player dismisses an AI worker
-- while controlling the vehicle. FS22_attacherJointControl's onAIImplementEnd
-- forces heightTargetAlpha to upperAlpha; WorkerTakeover's setLoweredAll cannot
-- override that continuous height controller.
--
-- AttacherJointControllable lives in the other mod's environment, so a plain
-- global lookup often fails — resolve via specialization manager (same pattern
-- as FS22_MajorServiceDecay → MajorService).
--

WorkerTakeoverAJCCompat = {}
WorkerTakeoverAJCCompat.patchedAJC = false
WorkerTakeoverAJCCompat.patchedToggle = false

local function getRootVehicle(vehicle)
	if vehicle == nil then
		return nil
	end
	if vehicle.rootVehicle ~= nil then
		return vehicle.rootVehicle
	end
	return vehicle
end

local function isPlayerControlled(vehicle)
	local root = getRootVehicle(vehicle)
	return root ~= nil and root.getIsControlled ~= nil and root:getIsControlled()
end

--- Resolve AttacherJointControllable across mod environments / renamed folders.
local function resolveAttacherJointControllable()
	if AttacherJointControllable ~= nil then
		return AttacherJointControllable
	end
	if _G ~= nil and _G.AttacherJointControllable ~= nil then
		return _G.AttacherJointControllable
	end
	if g_specializationManager == nil then
		return nil
	end

	local names = {
		"FS22_attacherJointControl.attacherJointControllable",
		"attacherJointControllable",
	}

	if g_modIsLoaded ~= nil then
		for modName, loaded in pairs(g_modIsLoaded) do
			if loaded and type(modName) == "string"
				and string.find(modName, "attacherJointControl", 1, true)
				and not string.find(modName, "cutters_", 1, true)
			then
				table.insert(names, 1, modName .. ".attacherJointControllable")
			end
		end
	end

	for _, name in ipairs(names) do
		local classObject = nil

		if g_specializationManager.getSpecializationObjectByName ~= nil then
			classObject = g_specializationManager:getSpecializationObjectByName(name)
		end

		if classObject == nil then
			local spec = g_specializationManager:getSpecializationByName(name)
			if spec ~= nil then
				if spec.classObject ~= nil then
					classObject = spec.classObject
				elseif spec.object ~= nil then
					classObject = spec.object
				elseif spec.className ~= nil and ClassUtil ~= nil and ClassUtil.getClassObject ~= nil then
					classObject = ClassUtil.getClassObject(spec.className)
				elseif spec.onAIImplementEnd ~= nil then
					classObject = spec
				end
			end
		end

		if classObject ~= nil and classObject.onAIImplementEnd ~= nil then
			return classObject
		end
	end

	return nil
end

--- Keep the height that onAIImplementEnd just sampled into moveAlpha,
--- instead of letting heightTargetAlpha jump to upperAlpha.
local function restoreAttacherJointWorkingHeight(vehicle)
	local spec = vehicle.spec_attacherJointControl
	if spec == nil or spec.jointDesc == nil then
		return false
	end

	local alpha = nil
	if spec.heightController ~= nil then
		alpha = spec.heightController.moveAlpha
	end
	if alpha == nil then
		alpha = spec.lastHeightAlpha
	end
	if alpha == nil then
		alpha = spec.jointDesc.lowerAlpha
	end
	if alpha == nil then
		return false
	end

	spec.heightTargetAlpha = alpha

	if spec.heightController ~= nil then
		spec.heightController.moveAlphaLastManual = alpha
	end

	return true
end

local function restoreHeightsOnVehicleTree(rootVehicle)
	if rootVehicle == nil or rootVehicle.getChildVehicles == nil then
		return
	end

	local vehicles = rootVehicle:getChildVehicles()
	if vehicles == nil then
		return
	end

	for _, vehicle in ipairs(vehicles) do
		restoreAttacherJointWorkingHeight(vehicle)
	end
end

--- AttacherJointControllable raises to upperAlpha whenever AI ends.
--- For player takeover (Worker Takeover), keep the sampled working height.
local function onAIImplementEndOverwrite(self, superFunc, ...)
	superFunc(self, ...)

	if isPlayerControlled(self) then
		restoreAttacherJointWorkingHeight(self)
	end
end

--- Safety net after WorkerTakeover's toggleAIVehicle restore (turn-on / lower).
local function toggleAIVehicleOverwrite(aiJobVehicle, superFunc)
	local takeoverPending = aiJobVehicle ~= nil
		and aiJobVehicle.getIsControlled ~= nil
		and aiJobVehicle:getIsControlled()
		and aiJobVehicle.getIsAIActive ~= nil
		and aiJobVehicle:getIsAIActive()

	local returnValue = superFunc(aiJobVehicle)

	if takeoverPending
		and aiJobVehicle.getIsControlled ~= nil
		and aiJobVehicle:getIsControlled()
		and aiJobVehicle.getIsAIActive ~= nil
		and not aiJobVehicle:getIsAIActive()
	then
		restoreHeightsOnVehicleTree(aiJobVehicle)
	end

	return returnValue
end

local function tryPatchAttacherJointControllable()
	if WorkerTakeoverAJCCompat.patchedAJC then
		return true
	end

	local classObject = resolveAttacherJointControllable()
	if classObject == nil or classObject.onAIImplementEnd == nil then
		return false
	end

	classObject.onAIImplementEnd = Utils.overwrittenFunction(
		classObject.onAIImplementEnd,
		onAIImplementEndOverwrite
	)
	WorkerTakeoverAJCCompat.patchedAJC = true
	return true
end

local function tryPatchToggleAIVehicle()
	if WorkerTakeoverAJCCompat.patchedToggle then
		return true
	end
	if AIJobVehicle == nil or AIJobVehicle.toggleAIVehicle == nil then
		return false
	end

	AIJobVehicle.toggleAIVehicle = Utils.overwrittenFunction(
		AIJobVehicle.toggleAIVehicle,
		toggleAIVehicleOverwrite
	)
	WorkerTakeoverAJCCompat.patchedToggle = true
	return true
end

tryPatchAttacherJointControllable()
tryPatchToggleAIVehicle()

-- Class / type registration can finish after extraSourceFiles run.
if not WorkerTakeoverAJCCompat.patchedAJC or not WorkerTakeoverAJCCompat.patchedToggle then
	TypeManager.validateTypes = Utils.appendedFunction(TypeManager.validateTypes, function(typeManager)
		if typeManager == nil or typeManager.typeName ~= "vehicle" then
			return
		end

		local ajcOk = tryPatchAttacherJointControllable()
		local toggleOk = tryPatchToggleAIVehicle()

		if ajcOk and toggleOk then
			Logging.info("[WorkerTakeoverAJCCompat] patches ready after validateTypes (AJC=%s, toggle=%s)",
				tostring(WorkerTakeoverAJCCompat.patchedAJC),
				tostring(WorkerTakeoverAJCCompat.patchedToggle))
		end
	end)
end

Logging.info("[WorkerTakeoverAJCCompat] loaded (AJC onAIImplementEnd patch: %s, toggleAIVehicle patch: %s)",
	tostring(WorkerTakeoverAJCCompat.patchedAJC),
	tostring(WorkerTakeoverAJCCompat.patchedToggle))
