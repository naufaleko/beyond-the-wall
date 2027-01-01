--!strict

-- Roblox Studio Local Plugin: Beyond The Wall Forest Toggle
-- Moves ProceduralForest folders and legacy Tropical* tree models between Workspace.WorldAreas
-- and ServerStorage.__EditorHiddenForest so Edit mode stays 60 FPS with zero viewport draw calls.

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

if not RunService:IsEdit() then
	return
end

local HIDDEN_ROOT_NAME = "__EditorHiddenForest"
local WORLD_AREAS_NAME = "WorldAreas"
local FOREST_FOLDER_NAME = "ProceduralForest"

local LEGACY_TREE_PREFIXES = {
	"TropicalBanyanTree",
	"TropicalTrembesi",
	"TropicalKapokPalm",
}

local toolbar = plugin:CreateToolbar("Beyond The Wall")
local toggleBtn = toolbar:CreateButton(
	"BTW_HideShowTrees",
	"Hide or show ProceduralForest and legacy trees in Edit mode to prevent viewport lag",
	"rbxassetid://6031094678",
	"Hide Trees"
)
toggleBtn.ClickableWhenViewportHidden = true

local rebuildBtn = toolbar:CreateButton(
	"BTW_RebuildForest",
	"Rebuild procedural pine forest, boulders, and mossy logs into Workspace.WorldAreas",
	"rbxassetid://6031302931",
	"Rebuild Forest"
)
rebuildBtn.ClickableWhenViewportHidden = true

local function isLegacyTreeModel(inst: Instance): boolean
	if not inst:IsA("Model") then
		return false
	end
	for _, prefix in ipairs(LEGACY_TREE_PREFIXES) do
		if string.sub(inst.Name, 1, #prefix) == prefix then
			return true
		end
	end
	return false
end

local function isCurrentlyHidden(): boolean
	local stash = ServerStorage:FindFirstChild(HIDDEN_ROOT_NAME)
	return stash ~= nil and #stash:GetChildren() > 0
end

local function syncButtonState()
	local hidden = isCurrentlyHidden()
	toggleBtn:SetActive(hidden)
end

local function hideTrees(): number
	local worldAreas = Workspace:FindFirstChild(WORLD_AREAS_NAME)
	if not worldAreas then
		warn("[BTW ForestToggle] Workspace.WorldAreas not found.")
		return 0
	end

	local stash = ServerStorage:FindFirstChild(HIDDEN_ROOT_NAME)
	if not stash then
		local folder = Instance.new("Folder")
		folder.Name = HIDDEN_ROOT_NAME
		folder.Parent = ServerStorage
		stash = folder
	end

	local moved = 0
	for _, area in ipairs(worldAreas:GetChildren()) do
		if area:IsA("Folder") then
			local areaStash: Folder? = nil
			local function getAreaStash(): Folder
				if areaStash then
					return areaStash
				end
				local existing = (stash :: Instance):FindFirstChild(area.Name)
				if existing and existing:IsA("Folder") then
					areaStash = existing
					return existing
				end
				local f = Instance.new("Folder")
				f.Name = area.Name
				f.Parent = stash
				areaStash = f
				return f
			end

			for _, child in ipairs(area:GetChildren()) do
				if child.Name == FOREST_FOLDER_NAME or isLegacyTreeModel(child) then
					child.Parent = getAreaStash()
					moved += 1
				end
			end
		elseif area.Name == FOREST_FOLDER_NAME or isLegacyTreeModel(area) then
			area.Parent = stash
			moved += 1
		end
	end

	if moved > 0 then
		ChangeHistoryService:SetWaypoint("Hide Beyond The Wall Trees")
	end
	syncButtonState()
	print(string.format("[BTW ForestToggle] Hidden %d tree/forest containers into ServerStorage.%s (0 viewport draw calls).", moved, HIDDEN_ROOT_NAME))
	return moved
end

local function showTrees(): number
	local stash = ServerStorage:FindFirstChild(HIDDEN_ROOT_NAME)
	if not stash then
		syncButtonState()
		return 0
	end

	local worldAreas = Workspace:FindFirstChild(WORLD_AREAS_NAME)
	if not worldAreas then
		local f = Instance.new("Folder")
		f.Name = WORLD_AREAS_NAME
		f.Parent = Workspace
		worldAreas = f
	end

	local restored = 0
	for _, entry in ipairs(stash:GetChildren()) do
		if entry:IsA("Folder") and entry.Name ~= FOREST_FOLDER_NAME then
			local targetArea = (worldAreas :: Instance):FindFirstChild(entry.Name)
			if not targetArea then
				local f = Instance.new("Folder")
				f.Name = entry.Name
				f.Parent = worldAreas
				targetArea = f
			end
			for _, child in ipairs(entry:GetChildren()) do
				child.Parent = targetArea
				restored += 1
			end
		else
			entry.Parent = worldAreas
			restored += 1
		end
	end

	stash:Destroy()
	if restored > 0 then
		ChangeHistoryService:SetWaypoint("Show Beyond The Wall Trees")
	end
	syncButtonState()
	print(string.format("[BTW ForestToggle] Restored %d tree/forest containers back to Workspace.%s.", restored, WORLD_AREAS_NAME))
	return restored
end

toggleBtn.Click:Connect(function()
	if isCurrentlyHidden() then
		showTrees()
	else
		hideTrees()
	end
end)

rebuildBtn.Click:Connect(function()
	if isCurrentlyHidden() then
		showTrees()
	end
	local srv = ServerScriptService:FindFirstChild("Server")
	local surv = srv and srv:FindFirstChild("survival")
	local builderMod = surv and surv:FindFirstChild("SandboxWorldBuilder")
	if not builderMod or not builderMod:IsA("ModuleScript") then
		warn("[BTW ForestToggle] SandboxWorldBuilder module not found (ensure Rojo is synced).")
		return
	end
	local ok, result = pcall(function()
		local builder = require(builderMod) :: any
		return builder.RebuildForestInEditor()
	end)
	if ok then
		ChangeHistoryService:SetWaypoint("Rebuild Beyond The Wall Forest")
		syncButtonState()
	else
		warn("[BTW ForestToggle] RebuildForestInEditor failed: " .. tostring(result))
	end
end)

syncButtonState()
