--!strict

export type ApexBossPhase = "Idle" | "Fight" | "Won" | "TimedOut" | "Wiped" | "Cancelled"

local ApexBossConfig = {}

-- Crater floor, south of the lava mound. Both points snap to terrain Y at runtime
ApexBossConfig.BeaconXZ = Vector2.new(-220.0, -2430.0)
ApexBossConfig.BossSpawnXZ = Vector2.new(-220.0, -2540.0)
-- Measured in 3D, so players watching from the rim 250 studs above do not count as fighting
ApexBossConfig.ArenaCenter = Vector3.new(-220.0, -14.0, -2610.0)
ApexBossConfig.ArenaRadiusStuds = 330.0
ApexBossConfig.RequiredUnlockedRings = 3
ApexBossConfig.SpeciesId = "CinderGoliath"
ApexBossConfig.DisplayName = "Apex Cinder Goliath"

ApexBossConfig.TimeLimitSec = 600.0
-- Leaves room for a teammate to revive or run back before the attempt counts as a wipe
ApexBossConfig.WipeGraceSec = 12.0
ApexBossConfig.CooldownSec = 30.0

ApexBossConfig.RewardBreakerXp = 500
ApexBossConfig.RewardScoutXp = 500

-- Workspace attributes, so late joiners and arrivals see the running fight without a sync request
ApexBossConfig.PhaseAttribute = "ApexBossPhase"
ApexBossConfig.EndsAtAttribute = "ApexBossEndsAt"

return table.freeze(ApexBossConfig)
