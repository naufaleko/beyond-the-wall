--!strict
-- Draws the ground slams of monsters. The server only sends where, how wide and in which color.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SurvivalTypes = require(Shared:WaitForChild("survival"):WaitForChild("SurvivalTypes"))
local WeaponsVFX = require(Shared:WaitForChild("WeaponsController"):WaitForChild("Vfx"))

export type MonsterSlamFxClient = {
	Destroy: (self: MonsterSlamFxClient) -> (),
}

type Tremor = (dirWorld: Vector3, intensity: number) -> ()

local MonsterSlamFxClient = {}

function MonsterSlamFxClient.new(remotes: SurvivalTypes.SurvivalRemoteBundle, onTremor: Tremor?): MonsterSlamFxClient
	local eventConn = remotes.MonsterEvent.OnClientEvent:Connect(
		function(kind: unknown, _model: unknown, position: unknown, radius: unknown, color: unknown, breaksFloor: unknown)
			if kind ~= "SlamFx" or typeof(position) ~= "Vector3" or typeof(radius) ~= "number" or typeof(color) ~= "Color3" then
				return
			end
			WeaponsVFX.playGroundSlam(position, Vector3.yAxis, {
				radius = radius,
				primary = color,
				core = color:Lerp(Color3.new(1, 1, 1), 0.72),
				plates = breaksFloor ~= false,
			})
			local cam = Workspace.CurrentCamera
			if onTremor and cam then
				local left = 1.0 - (cam.CFrame.Position - position).Magnitude / (radius * 5.0 + 20.0)
				if left > 0.05 then
					onTremor(Vector3.new(0, -1, 0), math.clamp(radius / 16.0, 0.35, 1.0) * left)
				end
			end
		end
	)

	return {
		Destroy = function(_self: MonsterSlamFxClient)
			eventConn:Disconnect()
		end,
	}
end

return MonsterSlamFxClient
