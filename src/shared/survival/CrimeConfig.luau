--!strict

local CrimeConfig = {}

CrimeConfig.StartingGold = 150
CrimeConfig.SelfDefenseWindowSec = 30.0
CrimeConfig.AttackerAttributionTimeoutSec = 25.0

CrimeConfig.OutlawTrackRemoteName = "OutlawTrack"
CrimeConfig.OutlawTrackAreaRadiusStuds = 160.0
CrimeConfig.OutlawTrackRefreshSec = 30
CrimeConfig.OutlawTrackNoticeCooldownSec = 60.0
CrimeConfig.OutlawShelterAlertCooldownSec = 20.0
-- Smuggler Camp, beside the central campfire; Y is snapped to terrain at runtime
CrimeConfig.OutlawRespawnPosition = Vector3.new(2180.0, -9.7, 594.0)

-- Line-of-sight witness radii matching the RDR2 frontier reporting rules (gunfire expands Watchtower acoustic detection 2.5x)
CrimeConfig.WatchtowerWitnessRadius = 45.0
CrimeConfig.GunshotWatchtowerWitnessMult = 2.5
CrimeConfig.PlayerWitnessRadius = 75.0
CrimeConfig.NpcWitnessRadius = 65.0
CrimeConfig.NpcFleeReportSec = 12.0
CrimeConfig.ReportPromptWindowSec = 45.0

CrimeConfig.MaxWantedLevel = 3
CrimeConfig.WantedDecayIntervalSec = 420.0

CrimeConfig.Penalties = table.freeze({
	Assault = table.freeze({
		WantedDelta = 1,
		BountyAdd = 40,
		Label = "Unlawful Assault",
	}),
	Robbery = table.freeze({
		WantedDelta = 1,
		BountyAdd = 85,
		Label = "Robbery",
	}),
	Murder = table.freeze({
		WantedDelta = 2,
		BountyAdd = 200,
		Label = "Frontier Murder",
	}),
})

CrimeConfig.RobberyStealFraction = 0.25
CrimeConfig.RobberyMinGold = 20
CrimeConfig.TipsterGoldReward = 25
CrimeConfig.TipsterWardenXp = 30
CrimeConfig.BountyKillWardenXp = 75

return table.freeze(CrimeConfig)
