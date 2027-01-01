--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local SurvivalShared = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("survival")
local ForestBiomeConfig = require(SurvivalShared:WaitForChild("ForestBiomeConfig"))
local ZoneConfig = require(SurvivalShared:WaitForChild("ZoneConfig"))

local UiFolder = script.Parent.Parent:WaitForChild("ui")
local PerformanceTierClient = require(UiFolder:WaitForChild("PerformanceTierClient"))

export type ForestCullingClient = {
	Destroy: (self: ForestCullingClient) -> (),
}

type TierState = "Full" | "VisualOnly" | "Culled"

type TrackedProp = {
	Model: Model,
	OriginalParent: Instance,
	PosX: number,
	PosZ: number,
	SolidParts: { BasePart },
	AllParts: { BasePart },
	State: TierState,
}

local ForestCullingClient = {}
ForestCullingClient.__index = ForestCullingClient

local FOREST_FOLDER_NAME = "ProceduralForest"
local STASH_FOLDER_NAME = "__ClientCulledForest"
local STEP_INTERVAL_SEC = 0.15

local function getFocusPosition(): Vector3?
	local lp = Players.LocalPlayer
	if lp and lp.Character then
		local hrp = lp.Character:FindFirstChild("HumanoidRootPart")
		if hrp and hrp:IsA("BasePart") then
			return hrp.Position
		end
	end
	local cam = Workspace.CurrentCamera
	if cam then
		return cam.CFrame.Position
	end
	return nil
end

local function isLeafPart(part: BasePart): boolean
	local low = string.lower(part.Name)
	return string.find(low, "leaf", 1, true) ~= nil
		or string.find(low, "leaves", 1, true) ~= nil
		or string.find(low, "daun", 1, true) ~= nil
		or string.find(low, "foliage", 1, true) ~= nil
		or string.find(low, "canopy", 1, true) ~= nil
		or low == "batang"
end

local function applyTier(entry: TrackedProp, nextState: TierState, stashFolder: Folder)
	if entry.State == nextState then
		return
	end
	if not entry.Model.Parent then
		return
	end

	if nextState == "Culled" then
		-- Reparenting locally outside Workspace removes all draw calls and physics broadphase cost
		entry.Model.Parent = stashFolder
		entry.State = "Culled"
		return
	end

	if entry.State == "Culled" then
		if entry.OriginalParent.Parent then
			entry.Model.Parent = entry.OriginalParent
		else
			return
		end
	end

	if nextState == "Full" then
		for _, p in entry.SolidParts do
			p.CanCollide = true
			p.CanQuery = true
		end
		for _, p in entry.AllParts do
			p.CastShadow = true
		end
	else
		-- VisualOnly: distant silhouette stays visible with zero collision and zero shadow pass cost
		for _, p in entry.SolidParts do
			p.CanCollide = false
			p.CanQuery = false
		end
		for _, p in entry.AllParts do
			p.CastShadow = false
		end
	end
	entry.State = nextState
end

function ForestCullingClient.new(): ForestCullingClient
	local self = setmetatable({}, ForestCullingClient)

	local destroyed = false
	local trackedMap: { [Model]: TrackedProp } = {}
	local trackedList: { TrackedProp } = {}
	local connections: { RBXScriptConnection } = {}

	local existingStash = ReplicatedStorage:FindFirstChild(STASH_FOLDER_NAME)
	if existingStash then
		existingStash:Destroy()
	end
	local stashFolder = Instance.new("Folder")
	stashFolder.Name = STASH_FOLDER_NAME
	stashFolder.Parent = ReplicatedStorage

	local function getTierSpec()
		local presetId = PerformanceTierClient.GetPresetId()
		return ForestBiomeConfig.CullingTiers[presetId] or ForestBiomeConfig.CullingTiers.Balanced
	end

	local function evaluateInitialTier(posX: number, posZ: number, focusPos: Vector3?): TierState
		if not focusPos then
			return "Full"
		end
		local spec = getTierSpec()
		local dx = posX - focusPos.X
		local dz = posZ - focusPos.Z
		local distSq = dx * dx + dz * dz
		if distSq > (spec.RenderRadiusStuds * spec.RenderRadiusStuds) then
			return "Culled"
		elseif distSq > (spec.CollisionRadiusStuds * spec.CollisionRadiusStuds) then
			return "VisualOnly"
		end
		return "Full"
	end

	local function registerPropModel(model: Model, cachedFocus: Vector3?)
		if destroyed or trackedMap[model] then
			return
		end
		local parent = model.Parent
		if not parent then
			return
		end
		-- Only track prop models inside ProceduralForest/ForestChunk_*
		local grandParent = parent.Parent
		if not grandParent or grandParent.Name ~= FOREST_FOLDER_NAME then
			return
		end

		local solidParts: { BasePart } = {}
		local allParts: { BasePart } = {}
		for _, desc in model:GetDescendants() do
			if desc:IsA("BasePart") then
				table.insert(allParts, desc)
				if not isLeafPart(desc) then
					table.insert(solidParts, desc)
				end
			end
		end
		if #allParts == 0 then
			return
		end

		local piv = model:GetPivot().Position
		local entry: TrackedProp = {
			Model = model,
			OriginalParent = parent,
			PosX = piv.X,
			PosZ = piv.Z,
			SolidParts = solidParts,
			AllParts = allParts,
			State = "Full",
		}
		trackedMap[model] = entry
		table.insert(trackedList, entry)

		-- Apply initial tier immediately on registration so distant streamed trees cull on frame 0
		local focus = cachedFocus or getFocusPosition()
		local initialTier = evaluateInitialTier(piv.X, piv.Z, focus)
		if initialTier ~= "Full" then
			applyTier(entry, initialTier, stashFolder)
		end
	end

	local function hookWorldAreas(worldAreas: Instance)
		local lp = Players.LocalPlayer
		if lp then
			lp:SetAttribute("SurvivalForestCullingReady", false)
		end
		task.spawn(function()
			local focus = getFocusPosition()
			local count = 0
			for _, desc in worldAreas:GetDescendants() do
				if destroyed then
					return
				end
				if desc:IsA("Model") then
					registerPropModel(desc, focus)
					count += 1
					if count % 400 == 0 then
						focus = getFocusPosition()
						task.wait()
					end
				end
			end
			if not destroyed and lp then
				lp:SetAttribute("SurvivalForestCullingReady", true)
			end
		end)
		table.insert(
			connections,
			worldAreas.DescendantAdded:Connect(function(desc: Instance)
				if desc:IsA("Model") then
					registerPropModel(desc, nil)
				end
			end)
		)
	end

	local wa = Workspace:FindFirstChild(ZoneConfig.WorldAreasFolderName)
	if wa then
		hookWorldAreas(wa)
	else
		table.insert(
			connections,
			Workspace.ChildAdded:Connect(function(child: Instance)
				if child.Name == ZoneConfig.WorldAreasFolderName then
					hookWorldAreas(child)
				end
			end)
		)
	end

	local scanCursor = 1

	task.spawn(function()
		while not destroyed do
			local focusPos = getFocusPosition()
			local total = #trackedList
			if focusPos and total > 0 then
				local spec = getTierSpec()
				local colR = spec.CollisionRadiusStuds
				local renR = spec.RenderRadiusStuds
				local hyst = spec.HysteresisStuds

				local colEnterSq = colR * colR
				local colExitSq = (colR + hyst) * (colR + hyst)
				local renEnterSq = renR * renR
				local renExitSq = (renR + hyst) * (renR + hyst)

				local ops = 0
				local visited = 0
				local maxOps = math.max(spec.MaxOpsPerStep * 6, 240)
				local maxInspect = math.min(total, 4000)

				while visited < maxInspect and ops < maxOps do
					if scanCursor > #trackedList then
						scanCursor = 1
					end
					local entry = trackedList[scanCursor]
					if not entry or not entry.Model.Parent or not entry.OriginalParent.Parent then
						if entry then
							trackedMap[entry.Model] = nil
						end
						local lastIdx = #trackedList
						trackedList[scanCursor] = trackedList[lastIdx]
						trackedList[lastIdx] = nil
						total = #trackedList
						if total == 0 then
							break
						end
					else
						local dx = entry.PosX - focusPos.X
						local dz = entry.PosZ - focusPos.Z
						local distSq = dx * dx + dz * dz
						local cur = entry.State
						local desired: TierState = cur

						if cur == "Full" then
							if distSq > renExitSq then
								desired = "Culled"
							elseif distSq > colExitSq then
								desired = "VisualOnly"
							end
						elseif cur == "VisualOnly" then
							if distSq <= colEnterSq then
								desired = "Full"
							elseif distSq > renExitSq then
								desired = "Culled"
							end
						else
							if distSq <= colEnterSq then
								desired = "Full"
							elseif distSq <= renEnterSq then
								desired = "VisualOnly"
							end
						end

						if desired ~= cur then
							applyTier(entry, desired, stashFolder)
							ops += 1
						end

						scanCursor += 1
					end
					visited += 1
				end
			end
			task.wait(STEP_INTERVAL_SEC)
		end
	end)

	function self:Destroy()
		if destroyed then
			return
		end
		destroyed = true
		for _, conn in connections do
			conn:Disconnect()
		end
		table.clear(connections)
		for _, entry in trackedList do
			if entry.State == "Culled" and entry.Model.Parent == stashFolder and entry.OriginalParent.Parent then
				entry.Model.Parent = entry.OriginalParent
			end
		end
		table.clear(trackedMap)
		table.clear(trackedList)
		if stashFolder.Parent then
			stashFolder:Destroy()
		end
	end

	return (self :: any) :: ForestCullingClient
end

return ForestCullingClient
