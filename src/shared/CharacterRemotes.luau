--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

export type RemoteBundle = {
	Folder: Folder,
	ModeRequest: RemoteEvent,
	LimpSimulateRequest: RemoteEvent,
	LimbHit: RemoteEvent,
	LimbReset: RemoteEvent,
	LimbStateSync: RemoteEvent,
	PistolFire: RemoteEvent,
	PistolVisual: RemoteEvent,
	BulletHit: RemoteEvent,
	ResetCharacterRequest: RemoteEvent,
}

local CharacterRemotes = {}

CharacterRemotes.FolderName = "CharacterSystemRemotes"
CharacterRemotes.Names = table.freeze({
	ModeRequest = "SetRagdollMode",
	LimpSimulateRequest = "SetSimulatedLimp",
	LimbHit = "LimbHit",
	LimbReset = "LimbReset",
	LimbStateSync = "LimbStateSync",
	PistolFire = "PistolFire",
	PistolVisual = "PistolVisual",
	BulletHit = "BulletHit",
	ResetCharacterRequest = "ResetCharacterRequest",
})

local function getOrCreateEvent(folder: Folder, name: string): RemoteEvent
	local existing = folder:FindFirstChild(name)
	if existing and existing:IsA("RemoteEvent") then
		return existing
	end

	local remote = Instance.new("RemoteEvent")
	remote.Name = name
	remote.Parent = folder
	return remote
end

function CharacterRemotes.EnsureServerRemotes(): RemoteBundle
	local existingFolder = ReplicatedStorage:FindFirstChild(CharacterRemotes.FolderName)
	local folder: Folder
	if existingFolder and existingFolder:IsA("Folder") then
		folder = existingFolder
	else
		local newFolder = Instance.new("Folder")
		newFolder.Name = CharacterRemotes.FolderName
		newFolder.Parent = ReplicatedStorage
		folder = newFolder
	end

	return {
		Folder = folder,
		ModeRequest = getOrCreateEvent(folder, CharacterRemotes.Names.ModeRequest),
		LimpSimulateRequest = getOrCreateEvent(folder, CharacterRemotes.Names.LimpSimulateRequest),
		LimbHit = getOrCreateEvent(folder, CharacterRemotes.Names.LimbHit),
		LimbReset = getOrCreateEvent(folder, CharacterRemotes.Names.LimbReset),
		LimbStateSync = getOrCreateEvent(folder, CharacterRemotes.Names.LimbStateSync),
		PistolFire = getOrCreateEvent(folder, CharacterRemotes.Names.PistolFire),
		PistolVisual = getOrCreateEvent(folder, CharacterRemotes.Names.PistolVisual),
		BulletHit = getOrCreateEvent(folder, CharacterRemotes.Names.BulletHit),
		ResetCharacterRequest = getOrCreateEvent(folder, CharacterRemotes.Names.ResetCharacterRequest),
	}
end

function CharacterRemotes.WaitForClientRemotes(timeoutSeconds: number?): RemoteBundle?
	local timeout = timeoutSeconds or 10.0
	local folderInst = ReplicatedStorage:WaitForChild(CharacterRemotes.FolderName, timeout)
	if not folderInst or not folderInst:IsA("Folder") then
		return nil
	end

	local modeReq = folderInst:WaitForChild(CharacterRemotes.Names.ModeRequest, timeout)
	local limpSimReq = folderInst:WaitForChild(CharacterRemotes.Names.LimpSimulateRequest, timeout)
	local limbHit = folderInst:WaitForChild(CharacterRemotes.Names.LimbHit, timeout)
	local limbReset = folderInst:WaitForChild(CharacterRemotes.Names.LimbReset, timeout)
	local limbSync = folderInst:WaitForChild(CharacterRemotes.Names.LimbStateSync, timeout)
	local pistolFire = folderInst:WaitForChild(CharacterRemotes.Names.PistolFire, timeout)
	local pistolVisual = folderInst:WaitForChild(CharacterRemotes.Names.PistolVisual, timeout)
	local bulletHit = folderInst:WaitForChild(CharacterRemotes.Names.BulletHit, timeout)
	local resetCharReq = folderInst:WaitForChild(CharacterRemotes.Names.ResetCharacterRequest, timeout)
	if
		not modeReq
		or not modeReq:IsA("RemoteEvent")
		or not limpSimReq
		or not limpSimReq:IsA("RemoteEvent")
		or not limbHit
		or not limbHit:IsA("RemoteEvent")
		or not limbReset
		or not limbReset:IsA("RemoteEvent")
		or not limbSync
		or not limbSync:IsA("RemoteEvent")
		or not pistolFire
		or not pistolFire:IsA("RemoteEvent")
		or not pistolVisual
		or not pistolVisual:IsA("RemoteEvent")
		or not bulletHit
		or not bulletHit:IsA("RemoteEvent")
		or not resetCharReq
		or not resetCharReq:IsA("RemoteEvent")
	then
		return nil
	end

	return {
		Folder = folderInst,
		ModeRequest = modeReq,
		LimpSimulateRequest = limpSimReq,
		LimbHit = limbHit,
		LimbReset = limbReset,
		LimbStateSync = limbSync,
		PistolFire = pistolFire,
		PistolVisual = pistolVisual,
		BulletHit = bulletHit,
		ResetCharacterRequest = resetCharReq,
	}
end

return table.freeze(CharacterRemotes)
