# Project Plan

## [claude] 2027-01-02 - Focus Scan Markers, Real Monster Routes, Smarter Pathfinding [DONE]
- User asked: make the [C] scan reliable, keep a timed marker on scanned monsters after the scan ends, make the track path match where the monster really goes, and make all monsters choose better ways.
- Added by user: scanned drops and monsters get a small upside-down triangle and stay highlighted after the scan. A scanned monster that was attacked keeps a small health bar.
- Found: the first scan destroys the track beams, `waveRayParams` is used before it exists, the client shows monsters the server never counts as scanned, and the A* search is too small (220 cells) to get around a building.
- Files: `MonsterFocusClient/*` (new `ScanMarkers.luau`, `TrackRoutes.luau`), `MonsterAiService/` (`SmartNav`, `AStarPathfinder`, `WorldHelpers`, `SlotStep`, `BehemothKit`, new `NavWorld`, `Locomotion`, `RoutePublisher`), `MonsterConfig.luau` (scan numbers).
- **Paused 2027-01-02 12:03, usage limit. Code is complete on paper, the client half never ran.**
- Done: new pathfinding for all monsters, tested in a simulation and in one Play run. Server sends the real route. Scan markers, small health bar and route lines are written and connected.
- Finished on the laptop, all steps checked. Results and limits are in `log.md`.
- **Reopened 2027-01-02 by the user.** Added: monsters walk on their heels, and the steps while turning must be checked for all 7 species.
  1. [x] Chase a running player.
  2. [x] Find the heel walk: the foot IK set only a position, so it tilted the sole.
  3. [x] Level sole in `MonsterAnimClient.luau`, checked on all 7 species.
  4. [x] Turning steps, straight runs and slopes for Hound, Ruko and Alpha, measured in slowed time. The user updates the other species later.
  5. [x] Alpha Hound in the maze (`SmartNav.luau` remembers long routes).
  6. [x] Guardrails, build, log.

## [claude] 2027-01-02 - UI/UX Overhaul, The Division Look [DONE, NOT PUBLISHED]
- User asked: the whole UI should look like Tom Clancy's The Division, but stay easy to read and easy to navigate.
- Look: one font family (Roboto Condensed, same height as the old font but narrower, so small text goes up 1 to 3 px), flat charcoal glass panels, square corners, fills instead of outlines, orange only for the selected or urgent thing.
- HUD (PC): minimap bottom left, mission text top right without a box, weapons and throwable bottom right as one cluster, larger combat panel beside the character, key list closed by default.
- Menu: one profile card instead of two, page title, flat tab row, key bar at the bottom with a working Close, less tilt and larger text.
- Fix wrong key labels: M is the map, Tab is the menu.
- Same style for the map, workbench, store, guide cards and the phone layout.
- Added by user: phone HUD must have no overlapping elements (checked by a rect overlap test on several phone sizes), and every icon must come from one matching set.
- Not touched: files of the Ground Slam Overhaul (`DuelClient/init.luau`, `SurvivalClientBootstrap.luau`, `WeaponClient.client.luau`).
- Added by user: a richer mastery tree with an unlock animation, and the Tab menu must always keep the move to the room with the player's own character.
- **Paused 2027-01-02 12:03, usage limit.**
- Done: theme, icon set, PC HUD, Tab menu, mastery tree with unlock animation (checked frame by frame), normal phone HUD without overlaps.
- **Finished 2027-01-03 on the laptop.** All steps below are done, results and limits are in `log.md`.
- Steps that were left:
  1. Run the phone overlap test again. The last edit made `MobileHudLayout` follow the height of the Roblox top bar and changed 16 files that use it. It never ran.
  2. Rare phone panels: duel, death, carrying a teammate, day and night banner, squad invite. Then the menu and the mastery tree on a phone.
  3. Look at the Weapons tab, the Armor icons and the plus buttons in Stats.
  4. Big map: zoom buttons are small and still use the signs "-", "+", "FIT", "CENTER". `LimbHUD.luau` still says "EXIT TERMINAL [M]", but M is the map.
  5. Look at the workbench, store, guide cards, prompts and loading screen in the new style.
  6. Open question: the mission waypoint marker did not appear in a test with a fake mission.
  7. Guardrails, release the claim in `log.md`, mark this entry done.

## [claude] 2027-01-02 - Ground Slam on the Tollway [DONE, WAITING FOR USER PLAYTEST]
- User playtest: the broken floor still looks wrong. Screenshot on the tollway: brown flat plates, lane lines covered, hardly any depth.
- Cause: the tollway is a textured mesh, the plates got a guessed grey. Plates now take the picture of the road, each plate has the style of the ground below it, and the lane lines break with the plates.
- More depth: open dark gaps, kicked up plates, less regular shapes.
- Files: `Vfx/GroundFracture.luau`, `Vfx/GroundSlamFX.luau`, `Vfx/SkillFX.luau`, `Vfx/init.luau`, `BehemothFxClient.luau`.

## [claude] 2027-01-02 - Ground Slam Overhaul, Wind Moveset Style [DONE, WAITING FOR USER PLAYTEST]
- User asked: replace every ground slam effect with the look of the reference video (`ref.mp4`, "Wind Moveset").
- Look: short light burst, then the floor itself breaks into plates of the same material that close up to a shallow bowl, thin black cracks run out, light shafts and a dust crown rise, wide shock ring, slow floating debris.
- Player weapons, duel finisher, and all monsters (Behemoth, Goliath, Wendigo, Alpha) share one effect module. The neon disc of the server is removed.
- The Terrain hole of `GroundFractureService` is removed, the plates replace it.
- Files: `WeaponsController/Vfx/GroundSlamFX.luau`, new `Vfx/GroundFracture.luau`, `SlashAndHitFX.luau`, `AttackRunner.luau`, `WeaponClient.client.luau`, `DuelClient/init.luau`, new `MonsterSlamFxClient.luau`, `BehemothFxClient.luau`, `SurvivalClientBootstrap.luau`, `SurvivalTypes.luau`, `MonsterAiService/VfxAndProjectiles.luau`, `AlphaKit.luau`, `CombatHandlers.luau`, `GroundFractureService.luau` (deleted).
- Added by the user during the work: the Solaris Blade V on the ground, and a test on hills.

## [claude] 2027-01-02 - Loading Screen Waits for All Assets, Skip Button [DONE, NOT PUBLISHED]
- User asked: loading may only end when every asset is loaded, with a skip button when it takes too long.
- Files: `LoadingScreen.client.luau`, new `LoadingAssetPreloader.luau`, `CloudModelLoader.luau`, `ProceduralFoliageClient.luau`.

## [claude] 2027-01-02 - Ruko Lurker Studio Test, Glow and Loose Drops [DONE, NOT PUBLISHED, NOT COMMITTED]
- User asked to finish the test of the new model, and wants the green throat sac and the tendons to glow.
- Found in the test: torn light parts spin up to 2232 rad/s and can shoot away. Fix for all monsters.
- Files: `MonsterEyeClient.luau`, `MonsterComponentService/DropsAndCarve.luau`.

## [claude] 2027-01-02 - Ruko Lurker New Model in the Game [TESTED IN STUDIO, NOT PUBLISHED]
- User approved the upload. New model and five maps, `UpperTorso` center changes with the mesh.
- Files: `WeaponAssets.luau`, `PbrSurfaceAppearances.model.json`, `MonsterRigBuilder/JointSpecs.luau`.
- Open, in this order:
  1. Publish and commit when the user says so.
- Only when the user asks: 360 render.

## [claude] 2027-01-02 - Ruko Lurker High and Low Poly Rebuild [DONE]
- Goal: a fresh Ruko Lurker built from the 8 sheets in `assets/blender/Monsters/nano_banana_results/RukoLurker/`, same method as the Stalker Hound: detailed model, light model, baked maps.
- Keep: 21 part names, joint positions, overall size, one material, so the 13 uploaded clips and the tear-off parts still work.
- Files: `highlow/lurker.py` and `highlow/species.py` (new), the other `highlow/*.py` scripts read the species from `MONSTER`, output in `highlow/RukoLurker/`.
- Not part of this entry: upload and game files, they wait for the user.

## [claude] 2027-01-01 - Armored Behemoth Overhaul [DONE, WAITING FOR USER PLAYTEST]
- The model is a siege bull, so it fights like one: horn toss, double stomp with a shockwave to jump over, and a charge that stuns it when it hits a wall. Its acid spit is removed, only the Crawler spits.
- Clips: new `behemoth_signature_anims.py` with Idle, Walk, Run, TurnL/R, Attack1 (gore), Attack2 (stomps), Attack3 (paws the ground), Ram, Skid, Crash, Stagger.
- AI: new `BehemothKit.luau`, `BehemothKit` numbers in `MonsterConfig.luau`. Client: new `BehemothFxClient.luau`, HUD strips, eyes, foot planting for its wide stance.
- Sounds: own bull voice and one new event (Crash).

## [claude] 2027-01-01 - Stalker Hound Clean-Up Pass and Live Checks [DONE, NOT PUBLISHED]
- Fix rough tendon and joint edges, upload again, test tearing and a live Alpha, render the turntable again.
- Files: `assets/blender/Monsters/highlow/*`, `WeaponAssets.luau`, `PbrSurfaceAppearances.model.json`, `MonsterComponentService/DropsAndCarve.luau`.

## [claude] 2027-01-01 - Stalker Hound New Model in the Game [DONE, NOT PUBLISHED]
- User approved the upload. New model and five maps, new ids for the Stalker and the Alpha (shared mesh).
- The rig is placed from the center of `UpperTorso`, which sits 0.036 studs lower in the new mesh, so `JointSpecs.luau` changes with it.
- Files: `WeaponAssets.luau`, `PbrSurfaceAppearances.model.json`, `JointSpecs.luau`.

## [claude] 2027-01-01 - Ciliwung Crawler Overhaul [DONE, WAITING FOR USER PLAYTEST]
Third special kit after the Hounds and the Lurker. A river crocodile: slow to start, terrible once it holds you.
- Tail sweep: coils, then spins a full turn low over the ground. Hits all around it, a jump clears it. Answers players who flank it.
- Death roll: bites at short range, holds the victim and rolls around its own length. Damage to the Crawler breaks the hold.
- Bile pools: three globs in a fan that leave burning pools and cut off the way out. No sac, no bile. The only monster that spits.
- 12 or 13 new clips with planted feet, new wet reptile sounds, same dry and close style as the other three.
- Files: `crawler_signature_anims.py`, `CrawlerKit.luau`, `MonsterConfig`, `SlotStep`, `Types`, `MonsterAlsAnimator`, client animation, HUD and audio rows.
- Studio test first, upload only with the user's OK.

## [claude] 2027-01-01 - Stalker Hound: Match the Reference Sheets [DONE, NOT IN GAME YET]
- Goal from user: the model must really look like the reference.
- Fit the camera of all 32 sheet views, compare outlines, correct shapes, project the sheet art onto the texture, rebake the normal map. Files: `assets/blender/Monsters/highlow/` only.

## [claude] 2027-01-01 - Stalker Hound High to Low Poly Remake [DONE, NOT IN GAME YET]
- Request: build the model from the Nano Banana sheets. One high poly and one light low poly, details moved with a baked normal map.
- Method (user asked for a completely fresh model): every shape is modeled again from the sheets, none of the old mesh is reused. Only joint positions, overall size and the 23 part names stay, so clips and tear-off parts keep working. Each shape has a detailed and a light version from the same definition. Bake normal, albedo, roughness, metalness, emissive.
- Files: new `assets/blender/Monsters/highlow/` (scripts and output). The live `StalkerHound.glb`, game code and uploaded assets stay untouched until the user approves.

## [claude] 2027-01-01 - Ruko Lurker Overhaul: Kit, Clips, Sounds [DONE, WAITING FOR USER PLAYTEST]
- Request: same treatment as the Alpha, plus new sounds in the hound style without the wolf.
- It hunts by sound only. A player who stands still or crouches out of earshot is lost, and it walks to the last noise.
- Kit: two claw rakes; sonar pulse that finds everyone who moves while the wave passes; scream cone that walls stop and shots to the throat break; ambush grab on a player the sonar found.
- Crest broken: no sonar, weaker hearing. Throat sac broken: no scream.
- Clips: 13 in new `assets/blender/Monsters/ruko_signature_anims.py` on the hound solver with the Lurker's own joints.
- Sounds: raspy shriek kept, machine voice and metal throat added, dry and close. User feedback: the clean clicks sounded bad and not like horror, so wet broken croaks replace them.
- Files: see the claims in `log.md`. Uploads only after the user's OK.

## [claude] 2027-01-01 - Alpha Hound Howl Sounds Like a Wolf [DONE, EXTENDED TO ALL SOUNDS OF BOTH HOUNDS]
- User feedback: the howl sounds like a bull. Wanted: wolf, creepy, with a robotic edge.
- Cause: `NocturnalAlphaHoundRoar` is mixed from a pitched-down roar with boosted bass.
- New wolf howl takes from ElevenLabs, own mix recipe, 4 variations to match the 4 slots in `SoundVariants.luau`.
- Files: `assets/audio/elevenlabs/` (Alpha Roar only), `src/shared/SoundAssets.luau`, `src/shared/SoundVariants.luau`.

## [claude] 2027-01-01 - Fast Turns Without Sliding, Alpha and Hound [DONE]
- User asked to fix the three limits of the last revision: slower Alpha pivot, sliding while braking into a turn, old Hound turn clips.
- New turn clips made for 4.6 rad/s for both, pivot cap removed, client locks the paws to the ground while running and turning mix.

## [claude] 2027-01-01 - Alpha Hound Shoulder and Turn Revision [DONE]
- User asked for two fixes before upload: front shoulders past their limit in the claws, feet sliding while turning on the spot.
- Clips: claw paws land under the shoulder, new quick-step turn clip. Runtime: turn clip speed follows the real turn speed, Alpha pivot capped.

## [claude] 2027-01-01 - Nocturnal Alpha Hound Kit [DONE]
- Keeps behind its pack and watches. Three attacks: claw chain (left, right, slam), leap onto a turned back with a pin, howl that drives nearby Hounds into a frenzy. No acid.
- Facing the Alpha when it lands turns the pin into a light hit. Damage during the howl wind-up cancels it.
- Own clips from `assets/blender/Monsters/alpha_signature_anims.py`, preview before upload.
- Helpers that `HoundKit` and the next kits share move to `MonsterAiService/KitCommon.luau`.

## [claude] 2027-01-01 - Monster Prompts Based on the Existing Models [DONE]
- User feedback: results must stay close to the existing models and only add detail. The earlier text-only versions ignored the meshes.
- Files: new `assets/blender/Monsters/render_reference_sheets.py`, renders in `assets/blender/Monsters/preview/nano_banana_refs/`, rewritten `docs/MONSTER_NANO_BANANA_PROMPTS.md`.

## [claude] 2027-01-01 - Monster Prompts Rewritten as Cyborg Animals [DONE]
- User direction: living animals turned into cyborgs with a broken horror animatronic look, not plain mutants and not robots with flesh inside.
- File: `docs/MONSTER_NANO_BANANA_PROMPTS.md`.

## [claude] 2027-01-01 - Nano Banana 3 Prompts for the Seven Monsters [DONE]
- One full-body turnaround prompt and seven body part follow-ups per monster, in the flat albedo format the user gave.
- File: `docs/MONSTER_NANO_BANANA_PROMPTS.md` (new).

## [claude] 2027-01-01 - Signature Attacks and New Animations for Each Monster [IN PROGRESS: WENDIGO AND GOLIATH LEFT]
- Request: attacks must differ per monster instead of lunge plus spit for all, and the walk and attack animations look bad. Use `prompt-to-animation`.
- Cause, animation: the six quadrupeds share one sine formula in `build_monster_als_anims.py` with one generic skeleton. No planted feet, diagonal legs move as a pair, attacks leave most legs unposed.
- Cause, runtime (`MonsterAlsAnimator.luau`): charge wind-ups and the Wendigo bile and tail attacks trigger no clip, and attack clips play at fixed speed instead of matching the wind-up.
- Method: the skill's drawn key sheets need a human body, so at most the Wendigo can use them. Quadrupeds use its timing, charge and check rules with hand-set keys and planted feet on the real meshes.
- Kits: Hound flank bite, latch and drag, acid trail. Alpha howl buff, three-way slash, leap to the back. Lurker sonar pulse, scream cone, ambush grab. Crawler death roll, low tail sweep, bile pools (only spitter). Behemoth horn toss, double stomp wave, charge that stuns itself on walls. Wendigo delayed claw combo, lift and throw, crawl pounce, shriek. Goliath lava cracks, furnace beam, magma rain, tail whip, by HP phase.
- Added by user 2027-01-01: Alpha Hound gets its own colors. All monster eyes glow and change: yellow while searching, blinking when it spots a player and while attacking.
- Files for the pilot: new `MonsterEyeClient.luau`, `SurvivalClientBootstrap.luau`, `MonsterRigBuilder/init.luau`, `MonsterAlsAnimator.luau`, `SlotStep.luau`, `Types.luau`, `VfxAndProjectiles.luau`, `MonsterAiService/init.luau`, `MonsterConfig.luau`, `MonsterAnimations.luau` (generated), new Hound builder in `assets/blender/Monsters/`.
- Order: Stalker Hound pilot (walk, run, three attacks, AI, Studio check), user review, then the other six.

## [claude] 2027-01-01 - Monster AI Logic Fixes [DONE, WAITING FOR USER PLAYTEST]
- Gunshots heard through walls: monsters give up at once because the noise position is never stored. Store it and hold the chase for the alert window.
- Wendigo `SpineCore` (9999 HP) can never break, so shriek and overdrive cannot be disabled. Give it a real HP pool.
- Goliath slam: the shoulder penalty is cancelled by its own floor since the damage rebalance. Rescale both.
- Broken Lurker crest (`Deafened`) only changes the animation. Make it cut the senses too.
- Files: `MonsterAiService/{init,SlotStep,WorldHelpers}.luau`, `MonsterComponentService/init.luau`, `MonsterConfig.luau`, `docs/MONSTER_CONTEXT_BUNDLE.md`

## [claude] 2027-01-01 - Solar Cut for the Free-Mode Combo [DONE, WAITING FOR USER PLAYTEST]
- The three Solaris Blade combo swings outside lock-on get the duel's flame ribbon, sparks and contact timing. The blade path is computed from each clip on the live rig.
- Files: see the claim in `log.md`. `SolarCutVfx` and `BladePaths` move from `DuelClient` to `WeaponsController/Vfx` so both modes share them.

## [claude] 2027-01-01 - Solaris Blade Hit Effect Timing [DONE, WAITING FOR USER PLAYTEST]
- Play the hit effects on the frame the blade touches the target, at any frame rate, without changing damage or the parry window.
- Files: `DuelClient/{init,SolarCutVfx}.luau`, `ActiveRagdollController/{WorldActionsAndAim,BlenderCombatLayer,Types,init}.luau`.

## [claude] 2027-01-01 - Own Voice for Each Monster [DONE, LISTENING TEST PENDING]
- User feedback: monster sounds are not specific and sound hollow.
- Cause: seven species share two voice sets, and every species except `ArmoredBehemoth` (the boss too) plays the Hound set. Steps and body hits have almost nothing above 250 Hz; impacts are short.
- Nine sounds per species (roar, attack, charge, spit, strike, hurt, death, idle, step), four variations each, mixed from several takes plus a chest layer and a short dense tail.
- Files: see the claim row in `log.md`

## [claude] 2027-01-01 - SFX Overhaul with ElevenLabs [DONE, LISTENING TEST PENDING]
- User choice: replace the sounds (not the visual effects), mixed style: world, guns and monsters realistic; special weapons and skills stylized.
- Pilot first: 10 keys, 2 takes each, on a listening page next to the current sound names. Full run only after the user has heard it, because the agent cannot hear audio and credits and uploads cannot be taken back.
- Full run: about 155 keys in `SoundAssets.Ids`. New clips become the variants of the same key, so callers do not change. `Seek` and `Gain` are measured from the files. Old ids stay in git.
- Limits: about 50 credits per take, 19,050 left before the pilot. Roblox docs disagree on audio uploads per 30 days (2,000 or 100 with ID verification).
- Files: `assets/audio/elevenlabs/*` (new), `tools/roblox-asset-uploader/upload_asset.py`, `src/shared/SoundAssets.luau`, `src/shared/SoundVariants.luau`, `src/shared/WeaponsController/Audio.luau`

## [claude] 2027-01-01 - ALS Walk Foot Drag, Hanging on Characters, Stop Steps for Other Players [DONE, SECOND CLIENT TEST PENDING]
- Follow-up: after a sprint both legs slanted the same way and took no closing step. `StopSteps.luau` now predicts the stop point per frame and steps until the pelvis is between the feet.
- Walk: the clip covers about 4.5 studs per second but the body moves at 9.5, and its grounded feet are never locked. Raise its playback rate and lock grounded feet.
- Hanging near spawn: the Humanoid climbs the Duel Test Dummy. Block climbing on characters, let go of low objects without input, and stop the walk or run clip while the body is blocked.
- Other players: run the same foot solve on remote players through a new `AlsObserver.luau`, inside the existing `ObserverFootIkMaxDist` limit.
- Files: `src/shared/AlsController/{AlsObserver,ClimbGuard}.luau` (new), `RetargetSolver.luau`, `ClipMixer.luau`, `LocomotionStep.luau`, `PoseDatabase.luau`, `TrajectoryQuery.luau`, `ProceduralGait.luau`, `init.luau`, `src/shared/ActiveRagdollController/{AlsLocomotionLayer,Types,init}.luau`

## [claude] 2027-01-01 - ALS Run to Stop without Foot Sliding [DONE, FULL-SPEED PLAYTEST PENDING]
- Cause: `RetargetSolver` unlocks both feet while braking, but the body still coasts about 3.6 studs from a sprint, so grounded feet are dragged along.
- Fix: new `StopSteps.luau` keeps grounded feet locked and plans two braking steps to the predicted stop point, then hands both feet to the idle lock. Body speed and braking distance stay the same.
- Files: `src/shared/AlsController/StopSteps.luau` (new), `RetargetSolver.luau`, `ClipMixer.luau`, `ProceduralGait.luau`, `tools/als-stop-test/stop_slide_test.luau` (new)

## [claude] 2027-01-01 - Right Light Attack from the 4 x 3 Sheet, with the Cut Effect [DONE, WAITING FOR USER PLAYTEST]
- Source: `assets/pose_sheets/greatsword/light_right_4x3.jpg`. Cells 5, 7 and 9 are corrected: hands stay at the shoulder, the blade passes the right side, then the left side.
- Same builder, checks and timing as Left (67 frames, hit at 40), so `SolarCutVfx` only needs the new blade path.
- User feedback: both swings looked like a formality, without force. Left and Right now share a whip timing (`TIMES`): heave and hold, hips first, blade last, diagonal cut down. Top tip speed 183 and 185 studs/s at the hit, before 132 and 101.
- User: the effect in Roblox looked much simpler than the preview. Soft flame textures, hotter core, flame licks and a real spark shower; both new clips and their blade paths are in the game files.
- Files: `greatsword_light_sheet.py`, `manifest_animations.json`, `src/shared/WeaponAnimations.luau`, `src/client/survival/DuelClient/BladePaths.luau`, `SolarCutVfx.luau`

## [claude] 2026-12-31 - Left Light Attack into the Game, with Its Own Cut Effect [DONE]
- The user approved the motion. Export it with the block rig, upload it as a new asset, swap the id of `GS_DuelAttack_Left`. The old id stays in `log.md` for a way back.
- Effect: the generic wave starts at frame 26 and sweeps right to left, against the blade. Replace it for this clip with a solar ribbon on the blade's own baked path, driven by the track's TimePosition.
- Files: `greatsword_light_sheet.py`, `manifest_animations.json`, `src/shared/WeaponAnimations.luau`, `src/client/survival/DuelClient/init.luau`, new `DuelClient/BladePaths.luau` and `DuelClient/SolarCutVfx.luau`

## [claude] 2026-12-31 - Solaris Blade Left Light Attack from the 4 x 3 Sheet [PREVIEW DONE, WAITING FOR APPROVAL]
- New builder `greatsword_light_sheet.py`: 12 sheet poses at their own frames, 67 frames, guard equal to the clip in the game, two endings (Left guard, Right guard). Reuses the solvers of `build_r15_greatsword_duel.py`.
- Preview on the owner's avatar. No upload and no change to the clips in the game before the user approves the motion.
- Files: `assets/blender/R15CombatRig/greatsword_light_sheet.py`

## [claude] 2026-12-31 - Solaris Blade Light Attack Sheets, One per Direction [PROMPTS DONE, WAITING FOR SHEETS]
- Split the duel sheet into Left, Right and Top at 12 cells per second for the 67 frame light attack. Left and Right carry two endings: back to the same guard, or into the opposite guard.
- Next: the user draws the sheets in Nano Banana, then read the points and pose the rig.
- Files: `assets/pose_sheets/greatsword/light_*_prompt.md`, `assets/pose_sheets/README.md`

## [claude] 2026-12-31 - Loading Screen Never Stuck [DONE]
- Goal: a slow profile, slow spawn or any loading error must never leave the loading screen up forever.
- `src/replicatedFirst/LoadingScreen.client.luau`: keep waiting for profile and character with a status text, cap the saved-position wait, always run the reveal.
- `src/server/survival/PlayerProfileService.luau`: an error while applying a profile kicks with a clear message instead of leaving the player waiting.

## [claude] 2026-12-31 - Solaris Blade Duel Footwork and Swing Rebuild [DONE, FULL-SPEED PLAYTEST PENDING]
### Problem
- The 9 `GS_Duel*` clips move the upper body only, and hips, chest, hands and blade reach every pose on the same frame, so the sword has no weight.
- At rest, `RetargetSolver` resets the hips to neutral. During the lunge the legs play the run cycle.
### Plan
1. Rebuild the clips full body: wide staggered stance, weight on the back leg, hips first and blade last, step into the hit, edge along the travel, follow-through, recovery. Clip length equals the real attack length.
2. New `GS_DuelStance_*` clips hold hips and legs while standing; walking hands them back to the gait.
3. `RetargetSolver`: during these clips keep the animated hips and lock planted feet to the ground.
### Files
- `assets/blender/R15CombatRig/*greatsword_duel*`, `manifest_animations.json`, `WeaponAnimations.luau`, `BlenderCombatLayer.luau`, `WorldActionsAndAim.luau`, `ClipMixer.luau`, `RetargetSolver.luau`, `LocomotionStep.luau`

## [claude] 2026-12-31 - Mr_MirAcle72 Blender Rig from the Studio .obj Export [DONE]
### Goal
- Rebuild `make_person.py`: 15 separate R15 body parts, each parented to its own bone, plus the real jacket, jeans, sneakers and hair as separate layers (`--no-jacket`, `--no-pants`, `--no-shoes`, `--no-hair`).
- Body from `avatar_meshes.json`; head and clothes from `export/avatar_full.obj` (user export of `4_Body_FullOutfit`).
- Bone axes equal to `R15CombatRig`, facing `-Y`, so its clips play on this rig unchanged.
### Checks
- `body_points.py`, `first_pictures.py`, default 1.8 m and `--studs`, front, 3/4 and side renders, bent poses.
### Files
- `assets/blender/MyAvatar/*`

## [gemini] 2026-12-31 - Export Mr_MirAcle72 Roblox Avatar as Separated R15 make_person.py [HANDED OFF TO CLAUDE]
### Result
- Scanned live Studio avatar (`Mr_MirAcle72`, UserId `114232135`, R15 AJU, height `6.801` studs in rest pose).
- Created clean Studio Edit-mode export models in `Workspace.AvatarExport_MrMirAcle72` (`1_BaseBody_NoLayered`, `2_Body_JacketOnly`, `3_FullBody_JacketAndRigid`).
- Extracted 14 real Roblox body meshes + 16 joint pivots into `assets/blender/MyAvatar/avatar_meshes.json` (Head + Sweater UGC are permission-locked by Roblox `EditableMesh`, so Studio `Export Selection...` `.obj` is needed for real UGC geometry).
- Handed off to `[claude]` per user request.

## [gemini] 2026-12-31 - Non-Weapon 3D Asset Nano Banana 3 Prompts, bpy Specs & ASSET_PRODUCTION_LIST Sync [DONE]
### Goal
1. Create `docs/WORLD_ASSETS_NANO_BANANA_BPY_SPECS.md` containing ready-to-copy Nano Banana 3 turnaround/reference prompts and Blender 5.2 `bpy` build specs for every non-weapon 3D asset in *Beyond the Wall* (buildings, walls, shelter props, high-rises, ruko, kampung, gang portals, bridges, wrecks, barriers, Batch 9 Tollway, Batch 10 Corridor structures, SmugglerCamp, tropical foliage, rocks/cliffs, active vehicles, medical/gear props, dummy kit, NPC outfits, and pending `GroundZero_Ruins`). Exclude all weapons, ammo/mags, and monsters per user request.
2. Update `ASSET_PRODUCTION_LIST.md` to match the live `WeaponAssets.luau` and `assets/blender/` inventory (Batch 8-13, Sculta V2/V3/V4 variants, Terrain PBR, vehicles, weapons/monsters already uploaded) and link to the new specs doc.

### Files
- `docs/WORLD_ASSETS_NANO_BANANA_BPY_SPECS.md` (new)
- `ASSET_PRODUCTION_LIST.md`

### Result
- Created `docs/WORLD_ASSETS_NANO_BANANA_BPY_SPECS.md` covering 81 non-weapon 3D assets/components across 10 categories with copy-ready Nano Banana 3 turnaround prompts and exact Blender 5.2 `bpy` specs (`sizeStuds`, triangle counts/budgets, origin/pivot, child hooks, PBR regions, export paths).
- Synced `ASSET_PRODUCTION_LIST.md` with `WeaponAssets.luau` (Batches 8-13, Sculta V2/V3/V4 variants, Terrain PBR, updated weapon/monster/carve-drop IDs, Splint `[T]` key, and links to the new specs doc).
- Verified `0` em dashes, `0` en dashes, and `74/74` AssetIds in `docs/WORLD_ASSETS_NANO_BANANA_BPY_SPECS.md` matching `WeaponAssets.luau`.

## [claude] 2026-12-31 - Combat Audio Overhaul, Revive Facing, and Special Weapon Animations [IN PROGRESS]
### Decisions from the user
- `[gemini]` writes the code, `[claude]` audits it. The user generates the key pose sheets.
- All sound effects are replaced except those of the 4 special weapons (`WeaponsController/Config.luau`, `WeaponsController/Audio.luau`).
- One signature finisher per special weapon, with dismemberment only on some of them.

### Finishers
- Solaris Blade: downward stab, then a burst of light. No dismemberment.
- Forgebreaker: overhead slam that cracks the ground. No dismemberment.
- Tempest Lance: stab, lift, then a lightning strike. Severs one arm.
- Override Twins: two crossing cuts, then a final cut from behind. Decapitation.
- The split of dismemberment above is a default, not confirmed by the user.

### Stages
1. Revive, Rob, and ally limb reattach: walk beside the victim, face them, then kneel.
2. Sound effects: new ids in `SoundAssets`, then layers and levels in `SwordAudioClient`.
3. Special weapon duel guards and Left, Right, Top attacks.
4. Transitions: special weapon to carve, special weapon to medkit, and throwable hold and throw.
5. Four finishers.

### Status
- Stages 1 and 2: code done and audited, Studio playtest pending. `WorkbenchClient` sounds are left.
- Stage 3, Solaris Blade: `[claude]` built 9 clips (3 guards, 3 light, 3 heavy) with `build_r15_greatsword_duel.py`. The user moved the coding from gemini to claude. Uploaded and wired into the duel; the user runs the Studio playtest.
- Stage 3, other 3 weapons, and stage 5: waiting for the pose sheets.

### Blocked by
- The tutorial and bag claims are released, so stages 4 and 5 no longer wait for them.
- The other 3 weapons and stage 5 wait for the pose sheets.

## [claude] 2026-12-31 - Keep Workbench Scroll Position [DONE]
- Both side panels are rebuilt on every click and lose their scroll. Save it before the rebuild and restore it while the tab and selection stay the same.
- Files: `WorkbenchClient.luau`, `ShdWeapon3dStage.luau`.

## [gemini + claude] 2026-12-31 - Workbench Slot Anchors for Every Weapon [DONE]
- Problem: slot dots float off the weapon. Rotated meshes are measured with their unrotated size, and a single mesh cannot tell where its grip or edge is.
- Plan: true world extents, broad side facing the camera, measured anchor points for the 10 weapons that have a model, a safe fallback for the 3 plain blocks, attachments mounted at the same points, labels kept off the weapon.
- Also: remove leftover lines after leaving the Upgrade tab, raise 10 to 11 px phone text, stop cutting the role line.
- Files: `ShdWeapon3dStage.luau`, `WorkbenchClient.luau`. `[gemini]` wrote the anchors, `[claude]` audited them and wrote the attachment shapes (role changed by the user). Results in `log.md`.

## [claude] 2026-12-31 - Learn-by-Doing Tutorial and 20-Slot Bag [DONE]
- Status after round 4: built and tested in Studio on PC and the iPhone 16 simulator. Two small leftovers and the untested items are listed in `log.md`.
### Decisions from the user
- Option 2 (`option-2-training-course.html`), plus a highlight and explanation inside every menu: what it is for and what to do.
- The bag rules below are approved. `[gemini]` writes the remaining code, `[claude]` audits it (changed by the user on 2026-12-31).
- The Outlaw claims are released, so the files they covered can be edited now.

### Implementation
- New `src/shared/survival/OnboardingConfig.luau`: lessons, steps, first-time tips, menu guides.
- `TutorialService.luau` and `TutorialHud.client.luau`: rewritten around steps that complete on the real action.
- New `src/client/ScreenGuide.client.luau`: highlights one element at a time inside each open menu.
- `BackpackConfig`, `BackpackService`, `LimbHUD`, new `ShdBagGrid.luau`: 20 slots, stacks, Locker.
- `PlayerProfileService.luau`: saves which menu guides and tips were seen.

### Goal
1. New players learn every core mechanic by doing it. A step completes only when the action happens, and a wrong key names the right one.
2. The bag works like a standard MMORPG bag: slots, stacks, clear full state, and a separate Locker.

### Mockups (pick one)
- `docs/mockups/onboarding/option-1-quest-tracker.html`, `option-2-training-course.html`, `option-3-field-guide.html` (shared `core.js`, `core.css`)

### Problems found in the current tutorial
- Steps advance on arrival, on `NEXT STEP`, or on any XP gain, so nothing proves the player did the action.
- `[B] Inspect Wounds` is wrong: `B` opens the backpack. `MedicalConfig` still labels Splint as `G`, but the key is `T`.
- Phone players see keyboard keys. Crouch, prone, roll, weapon skill, downed, revive, and limb reattach are never taught.
- Skipping marks the tutorial as completed and hides the replay button for good.

### Content
- 8 lessons, 34 steps: Move, Heal, Melee and duels, Guns, Hunt, Bag, Craft, Map.
- 7 first-time tips shown when they happen: downed, ally downed, lost limb, heavy bag, weapon skill, Outlaw, Ring 2.
- Vehicles are left out while they are limited to Studio and authorized users.

### Proposed bag rules, not confirmed by the user
- 20 slots shared by spare weapons, medical items, throwables, and materials. Today only materials are limited, to 8 items (+3 from Mastery).
- Materials stack to 5. Hotbar weapons, worn armor, and ammo use no slot.
- From 15 used slots, sprinting is loud. Today it starts at 4 items.
- Only materials drop when the player goes down outside the shelter. Entering the shelter stores them in the Locker.

### Blocked by
- `TutorialConfig`, `SurvivalBootstrap`, `MedicalConfig`, and other files claimed by the Outlaw entry below.

## [claude] 2026-12-31 - Keep Loot When the Bag Is Full [DONE]
### Goal
Loot stays in the world or trailer when the bag has no room. Today it is destroyed while the toast says it was collected.

### Files
- `src/server/survival/BackpackService.luau`, `DevVehicleService.luau`, `MonsterComponentService/DropsAndCarve.luau`

## [claude] 2026-12-31 - Smooth Stumble for NPCs and Other Players [DONE]
### Goal
Stumble and limp of other characters move every frame on the viewer's screen instead of freezing and jumping between network updates. Physics on the owner stays unchanged.

### Files
- `src/shared/ActiveRagdollController/ObserverPose.luau` (new), `init.luau`, `Types.luau`

## [claude] 2026-12-31 - Crater Portal, Crater Trail, and Creative Mode [DONE]
### Goal
1. A ground circle in the crater takes the player to the rim after standing still for 5s, with a top-down scan that dissolves the player model.
2. A walkable trail: mountain hairpins up the outside, a spiral down into the crater, flush with the slope. The server carves it when it starts.
3. Dev Console `PLR > Creative Mode`: no damage, monsters ignore the player, flight on double-tap Space. The server owns it and only developer accounts can use it.

### Files
- New: `CraterTravelConfig`, `CraterPortalService`, `CraterTrailBuilder`, `CharacterScanFx`, `ScanRigFx`, `CraterPortalClient`
- Edited: `DevAccessConfig`, `LimbHealthService/init`, `MonsterAiService/{WorldHelpers,VfxAndProjectiles}`, `SurvivalBootstrap`, `SurvivalClientBootstrap`, `ApexBossService`, `ApexBossConfig`, `DevToolsConsoleClient`

## [claude] 2026-12-31 - Outlaw, Downed, Ring, and Apex Boss Rules [DONE]
### Rules chosen by the user
1. Rob and Execute need a real Downed state. A plain ragdoll at low HP is not enough.
2. A downed player sees the bleed-out time left and a `Give up` button.
3. Wanted and bounty clear on death only when a player lawfully kills the target. Monster and suicide deaths keep both.
4. Rings stay open. The warning stays, and `unlock` wording is replaced in missions and map.
5. A Wanted player is called an `Outlaw`. NPC scavengers get no icon and no bounty.
6. Outlaws show an icon on the minimap and map at close range, plus an overhead icon with their bounty.
7. Tracking an Outlaw at a bounty board shows an approximate area, refreshed every 30s, then the exact icon at close range. One target per hunter. The Outlaw is notified.
8. Players in Safe Shelter are notified when an Outlaw enters. Outlaws can be attacked there and may hit anyone back. An Outlaw respawns at the Smuggler Camp, never in Safe Shelter.
9. Self-defense belongs to the first victim. The aggressor gains no right when the victim hits back.
10. Rob keeps taking gold and ammo only. Unsecured loot still drops as a satchel. Text is corrected.
11. Downed hold times are the same on mobile and PC, enforced by the server.
12. No game ending for now, so later expansions stay possible. The Ground Zero finale becomes a repeatable Apex Cinder Goliath boss fight. Only killing the boss counts as a win. The fight has a visible 10 minute limit, and a timeout or full wipe fails and can be retried. A failed boss spawn cancels it.
13. Medical use or spending a stat point completes the mission stat step.

### Implementation defaults, not confirmed by the user
- Remove the helicopter, the ending cinematic, and the extraction and evac wording. Keep the beacon as the boss summon, and keep the saved ending flag so existing profiles still load.
- Boss rewards go to players who damaged the boss or revived someone during the fight.
- In Safe Shelter only damage to or from an Outlaw is allowed. Two non-Outlaws still cannot hurt each other.
- Only real crafting completes the mission craft step.

### Note
- `CarryAndTriage.luau` and `DownedActionWheelClient.luau` are used by the entry `Separate Drag and Flashlight Keys` below. Wait for it to finish.

## [claude] 2026-12-31 - Separate Drag and Flashlight Keys, Keep Dropped Bodies in Place [DONE]
### Goal
1. `F` only toggles the flashlight. Dragging a downed body uses its own key, `L`.
2. A dragged body stays where it is dropped instead of snapping back to where the drag began.

### Files
- `src/server/survival/DownedInteractionService/CarryAndTriage.luau`
- `src/shared/ActiveRagdollController/RigAndJoints.luau`, `RecoveryAndSim.luau`
- `src/client/survival/DownedActionWheelClient.luau`, `ShoulderLightClient.luau`
- `src/shared/ProceduralFootIK/{LegSolver,init,Types}.luau`, `src/shared/AlsController/GaitCalibrator.luau` (feet ignore dragged bodies)
- `src/shared/ProceduralFootIK/TerrainFootIK.luau`, `src/shared/ActiveRagdollController/{WorldActionsAndAim,Types}.luau` (steady drag grip)

## [claude] 2026-12-31 - Fix Folded Floating Legs in Stumble and Scale It to Every Avatar [DONE]
### Goal
1. Feet stay on the ground when the character stands on a faded or invisible platform (the `SpawnLocation` has `Transparency = 0.85`).
2. Stance, pelvis travel, step speed, and airborne leg pose follow each avatar rig instead of fixed stud values.

### Files
- `src/shared/ProceduralFootIK/init.luau`, `LegSolver.luau`, `Types.luau`
- `src/shared/ActiveRagdollController/InjuryAndStumble.luau`, `RecoveryAndSim.luau`
- `src/shared/AlsController/GaitMath.luau`, `GaitCalibrator.luau`, `RetargetSolver.luau`, `ProceduralGait.luau`

### Result
- Floor rays exclude faded parts instead of restarting `0.05` below them. The old restart began inside Terrain, missed the floor, and gave the legs an airborne pose.
- Local player gait legs use `LegSolver.solveTwoBoneLegExact` instead of `IKControl`, which accepted a thigh spun `137` deg with a backwards knee.
- `GetStandLift` cancels the root sag in ragdoll modes. Stance, pelvis travel, step speed, lock distances, and airborne legs scale with the rig.

## [claude] 2026-12-31 - Rebuild Stumble Around a Falling-Body Balancer (GTA IV Euphoria Feel) [DONE]
### Goal
1. Replace the random weight-shift sway in `Stumble` with an inverted-pendulum balancer: a push moves the body first, the legs chase the capture point, and balance is lost for real when the legs cannot keep up.
2. Drive lean, catch-step direction and speed, foot placement, and arm windmill from that one balance state so they always agree.
3. Keep Limp, Crawl, FullRagdoll, Shield Break, weapon arm, and wall brace behavior intact.

### Files
- `src/shared/ActiveRagdollController/StumbleBalance.luau`
- `src/shared/ActiveRagdollController/InjuryAndStumble.luau`
- `src/shared/ActiveRagdollController/RecoveryAndSim.luau`
- `src/shared/ActiveRagdollController/init.luau`
- `src/shared/ActiveRagdollController/Types.luau`
- `src/shared/ProceduralFootIK/init.luau`, `src/shared/ProceduralFootIK/Types.luau`
- `src/shared/RagdollConfig.luau`

### Result
- `StumbleBalance` now simulates a falling body in world XZ: hits push it, ankles hold small errors, catch steps chase the capture point, and `Lost balance` fires when the legs stay too slow for 0.5s. Leg health, fatigue, slopes, wall brace, and WASD all feed the same state.
- Removed the random weight-shift sway and the Stumble foot-distance collapse test. Lean, hips, step targets, and arm windmill all read the balancer.
- Root causes of the messy look, measured live: `Waist` torque (`1550`) saturated during braking and missed its pose by up to 30 deg; Humanoid balancing rocked the root by up to 30 deg. Fixed with `12000` torque for Core and legs, plus a `PrimaryAxisParallel` `AlignOrientation` that is enabled only in `Stumble`.
- Verified in Studio Play: four hit directions, a leg burst that falls, W held during a hit, and the wander NPC. Not verified: multiplayer observers, duels, monsters, mobile, 60 fps feel (Studio ran at about 10 fps).

## [gemini] 2026-12-30 - Tune 4x4 Torque Curve (Strong Hill Torque, Progressive Pull, 120 KM/H Limiter) [DONE]
### Goal
1. Update `src/shared/survival/VehicleConfig.luau`: set `MaxForwardSpeed = 119.0` (`120 KM/H` on speedometer `fwdSpeed * 1.008`), lower base `MaxDriveAccel` (`82.0 -> 56.0`) for smoother mid/top acceleration, and nudge `AeroDrag` (`0.0014 -> 0.0020`). Keep `ReverseAccel = 84.0` and `TireMu = 1.35` for steep hill grip.
2. Update `src/client/survival/DevVehicleController.luau`:
   - Re-shape forward torque curve for heavy diesel 4x4 feel: high low-end boost (`+0.95 * exp(-ratio * 7.5)`) + `hillAssist` (`1.25x` gravity up to `32 studs/s`) + progressive top-end taper (`(1 - ratio)^1.35`).
   - Add electronic `120 KM/H` governor (`>= MaxForwardSpeed`) cutting drive force and applying soft braking drag so speed stays capped cleanly at `120 KM/H`.
   - Spread 5-speed gear indicators smoothly across `0..120 KM/H`.
3. Rebuild via `rojo sourcemap` + `rojo build` and run static Luau guardrails.

### Files
- `src/shared/survival/VehicleConfig.luau`
- `src/client/survival/DevVehicleController.luau`

### Result
- Updated `VehicleConfig.luau`: `MaxForwardSpeed = 119.0` (`120 KM/H` on HUD), `MaxDriveAccel = 56.0` (from `82.0`), `AeroDrag = 0.0020` (from `0.0014`), while keeping `ReverseAccel = 84.0` and `TireMu = 1.35`.
- Updated `DevVehicleController.luau`: diesel 4x4 low-end torque boost (`1 + 0.95 * exp(-ratio * 7.5)`), `hillAssist = 1.25x` up to `32 studs/s`, progressive top-end taper (`0.12 + 0.88 * (1 - ratio)^1.35`), electronic `120 KM/H` governor, and 5-speed gear points (`22/45/70/95 KM/H`).
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), and `ALL_GUARDRAILS_PASS=True`. Live Studio `F5` test drive awaits user verification.

## [gemini] 2026-12-30 - Fix Vehicle Impact SoundId nil Crash Blocking All Monster/Player/NPC Knockback & Damage [DONE]
### Goal
1. Fix `SoundAssets.*` -> `SoundAssets.Ids.*` (with nil/empty string guard inside `emit`) in both `src/server/survival/DevVehicleService.luau` (`playVehicleBodyThud`) and `src/client/survival/DevVehicleController.luau` (`playLocalImpactThud`).
   - Verified via live Studio `get_console_output`: BOTH functions threw `Unable to assign property SoundId. ContentId expected, got nil` BEFORE `LaunchRadial`, `SetCharacterMode`, `ApplyLimbDamage`, `ApplyBulletWound`, and client frame-0 `predVel`, completely blocking all vehicle knockback, damage, and run-overs!
2. Rebuild via `rojo sourcemap` + `rojo build` and run static Luau guardrails.

### Files
- `src/server/survival/DevVehicleService.luau`
- `src/client/survival/DevVehicleController.luau`

### Result
- Found the exact runtime error in Studio's `get_console_output`: both `DevVehicleService.playVehicleBodyThud` and `DevVehicleController.playLocalImpactThud` passed `SoundAssets.BodyThudHeavy` / `BodyThudCrack` / `BodyImpact` / `MetalImpact` (missing `.Ids`), throwing `Unable to assign property SoundId. ContentId expected, got nil` and aborting every vehicle collision BEFORE knockback, ragdoll, damage, or run-over could execute.
- Fixed all calls to `SoundAssets.Ids.*` with a `typeof(assetId) ~= "string" or assetId == ""` guard in `emit`. Verified zero remaining bad `SoundAssets.*` references across the entire `src/` tree.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), and `ALL_GUARDRAILS_PASS=True` across both files. Live Studio `F5` monster/player ram retest awaits user verification.

## [gemini] 2026-12-30 - Fix ShoulderLightClient:509 nil localPlayer Crash [DONE]
### Goal
1. Fix `Players.*.PlayerScripts.Client.survival.ShoulderLightClient:509: attempt to index nil with 'GetAttribute'` by defining `local localPlayer = Players.LocalPlayer` (nil-safe) inside the `[F]` flashlight `InputBegan` handler.
2. Rebuild via `rojo sourcemap` + `rojo build` and run static Luau guardrails.

### Files
- `src/client/survival/ShoulderLightClient.luau`

### Result
- Fixed `ShoulderLightClient.luau:509` by introducing `local lp = Players.LocalPlayer` with a nil check inside the `[F]` `InputBegan` listener (previously referenced undefined global `localPlayer`).
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), and static guardrails `PASS=True`. Live Studio `F5` `[F]` flashlight check awaits user verification.

## [gemini] 2026-12-30 - Fix Dropped Weapon Pickup Crash (MaxHotbarWeapons -> MaxHotbarSlots) & Recover Orphaned Weapons [DONE]
### Goal
1. Fix the critical crash in `src/server/survival/BackpackService.luau` line 1212 where `BackpackConfig.MaxHotbarWeapons` is `nil` (real constant is `BackpackConfig.MaxHotbarSlots`), causing picked-up weapons to vanish after `drop:Destroy()` without entering `HotbarWeapons`/`ReserveWeapons` or syncing to client.
2. Harden `DropWeapon` pickup: use `getState(who)`, preserve magazine ammo & upgrade tier, destroy world drop AFTER insertion, wrap `buildDroppedVisual` in `pcall`, and set explicit `[E]` `MaxActivationDistance = 10.0` prompt settings.
3. Auto-recover any previously orphaned `OwnedWeapons` missing from both `HotbarWeapons` and `ReserveWeapons` inside `RequestSync`.
4. Rebuild via `rojo sourcemap` + `rojo build` and run static Luau guardrails.

### Files
- `src/server/survival/BackpackService.luau`

### Result
- Fixed `BackpackService.luau` dropped weapon pickup crash: replaced `BackpackConfig.MaxHotbarWeapons` (`nil`) with `BackpackConfig.MaxHotbarSlots` (`5`). Previously the prompt threw `attempt to compare number < nil` right after `drop:Destroy()` and `OwnedWeapons[wid] = true`, swallowing the weapon with no hotbar/reserve insert, no `Tool` spawn, and no `BackpackSync`.
- Hardened `DropWeapon`: switched to `getState(who)`, preserved `droppedMag` & `droppedUpgrade` alongside mods/calibration, moved `pickedUp = true; drop:Destroy()` after insertion, wrapped `buildDroppedVisual` in `pcall`, and set explicit `KeyboardKeyCode = E`, `HoldDuration = 0.0`, `MaxActivationDistance = 10.0`.
- Added orphan weapon self-recovery in `RequestSync` so any weapons stuck from the old bug reappear immediately when opening `[Tab]`.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), and static checks (`strict`, `no_motor6d`, `no_maxtorque_0`, `no_hrp_anchored`, `no_em_dash`, `no_maxhotbarweapons`, balanced `()`/`{}` all `True`; `no_c0_c1` flags pre-existing `buildDroppedVisual` Weld layout lines 978-982). Live Studio `F5` drop & pickup test awaits user verification.

## [gemini] 2026-12-30 - Add Admin Console SYS Tab (In-Game Admin, Give Gold, Give Item, Double-Space Flight) [DONE]
### Goal
1. Add runtime admin promotion/revocation (`GrantRuntimeAdmin`, `RevokeRuntimeAdmin`, `IsPermanentUserId`) in `src/shared/survival/DevAccessConfig.luau`.
2. Add server-validated `SysAction` commands (`GrantAdmin`, `RevokeAdmin`, `GiveGold`, `GiveItem`, `SetFlight`) in `src/server/survival/SurvivalBootstrap.luau`, plus set `DevIsAdmin` attribute on join/promotion.
3. Update `src/client/survival/SurvivalClientBootstrap.luau` so players promoted to admin in-game immediately get `[F8]` Dev Console access.
4. Add the **`SYS`** tab in `src/client/ui/DevToolsConsoleClient.luau` with:
   - Live player selector (defaults to self, shows `[ADMIN]` tag).
   - `MAKE ADMIN` / `REVOKE ADMIN` buttons.
   - `Give Gold` input + quick chips + `SEND GOLD`.
   - `Give Item` kind selector (`Med`/`Gadget`/`Ammo`/`Weapon`/`Material`), item ID input + quick-pick chips (real `BackpackConfig` IDs), amount input, and `GIVE ITEM`.
   - `FLIGHT: ON / OFF` toggle + Minecraft-style **double-space** flight controller (`LinearVelocity` + `AlignOrientation`, `Space` up, `Ctrl`/`C` down, `Shift` boost, zero `Anchored = true`!).
5. Rebuild via `rojo sourcemap` + `rojo build` and run static Luau guardrails.

### Files
- `src/shared/survival/DevAccessConfig.luau`
- `src/server/survival/SurvivalBootstrap.luau`
- `src/client/survival/SurvivalClientBootstrap.luau`
- `src/client/ui/DevToolsConsoleClient.luau`

### Result
- Added `GrantRuntimeAdmin`, `RevokeRuntimeAdmin`, and `IsPermanentUserId` in `DevAccessConfig.luau` (permanent whitelist IDs cannot be revoked).
- Added server-validated `SysAction` commands (`GrantAdmin`, `RevokeAdmin`, `GiveGold`, `GiveItem`, `SetFlight`) and `DevIsAdmin` attribute sync in `SurvivalBootstrap.luau`.
- Wired dynamic `DevIsAdmin` console creation/removal in `SurvivalClientBootstrap.luau` so promoted players immediately get `[F8]` access.
- Added the 8th tab **`SYS`** in `DevToolsConsoleClient.luau` with live target player picker, admin grant/revoke, send gold (`+500`/`+5,000`/custom), give item (real `BackpackConfig` IDs across `Med`/`Gadget`/`Ammo`/`Weapon`/`Material`), and Minecraft-style double-space flight (`LinearVelocity` + `AlignOrientation`, zero `Anchored = true`).
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), and `ALL_GUARDRAILS_PASS=True` across all 4 files. Live Studio `F5` multi-player test awaits user verification.

## [gemini] 2026-12-30 - Fix PlayerVitalHudClient Crash, Tab-Only Segmented Orange Card, Readable Waist HUD & [Tab] Level/XP [DONE]
### Goal
1. Fix runtime crash `PlayerVitalHudClient:711: Argument 1 missing or nil` by replacing non-existent `ATTR.Vitality` with `LimbConfig.VitalityRatioAttribute`.
2. Show the orange Option 1 Player Vital Card (`PlayerVitalHudClient.luau`) **only while `[Tab]` is open** (`ShdTerminalOpen == true`), convert HP & XP bars (plus other players' overhead XP bars) to **segmented boxes** (`ShdUiTheme.CreateSegmentedBar`), and restore `IN SQUAD` (`PartyHudClient.luau`) and `OPEN TUTORIAL` (`TutorialHud.client.luau`) to their clean original top-left spots.
3. Make all 3D Waist HUD info crisp & readable on both PC and Mobile (`ShdWaistVitals.luau`, `ShdWaistHudPcLayout.luau`, `ShdWaistHudMobileLayout.luau`, `ShdWaistHudClient.luau`): bigger canvas + angular scale, larger bold fonts (`12-13px` + `StyleWorldText` outlines), and a 10-box segmented amber XP bar.
4. Display Agent `Level` + segmented `XP` bar inside the `[Tab]` menu (`LimbHudPcLayout.luau`, `LimbHudMobileLayout.luau`, `LimbHUD.luau`).
5. Rebuild via `rojo sourcemap` + `rojo build` and run static Luau guardrails.

### Files
- `src/client/survival/PlayerVitalHudClient.luau`
- `src/client/survival/PartyHudClient.luau`
- `src/client/TutorialHud.client.luau`
- `src/client/ui/waist/ShdWaistHudPcLayout.luau`
- `src/client/ui/waist/ShdWaistHudMobileLayout.luau`
- `src/client/ui/ShdWaistHudClient.luau`
- `src/client/ui/waist/ShdWaistVitals.luau`
- `src/client/ui/limb/LimbHudPcLayout.luau`
- `src/client/ui/limb/LimbHudMobileLayout.luau`
- `src/client/LimbHUD.luau`

### Result
- Fixed `PlayerVitalHudClient:711` nil crash by requiring `LimbConfig` and reading/listening to `LimbConfig.VitalityRatioAttribute` instead of non-existent `ATTR.Vitality`.
- Updated `PlayerVitalHudClient.luau`: visible **only while `[Tab]` is open** (`ShdTerminalOpen == true`, clear of `LeftRail` on PC and hidden on Mobile `Arsenal`); switched HP (`10` orange boxes), XP (`12` amber boxes), and other players' overhead XP bar (`8` amber boxes) to `ShdUiTheme.CreateSegmentedBar`.
- Restored `IN SQUAD` (`PartyHudClient.luau`) and `OPEN TUTORIAL` (`TutorialHud.client.luau`) back to their original top-left coordinates.
- Enlarged & sharpened 3D Waist HUD (`PC`: `308x222`, `BaseSizeStuds 0.88x0.63`, `AngularHeightFrac 0.365`; `Mobile`: `296x108`, `BaseSizeStuds 1.78x0.65`, `AngularHeightFrac 0.178`; `vitalsCard` `68px`; `StyleWorldText` outlines on all labels; 10-box segmented amber XP bar).
- Added `ScoreXpLbl` + 10-box `ScoreXpBar` to the `[Tab]` menu `scoreCard` in `LimbHudPcLayout.luau` (and matching type fields in `LimbHudMobileLayout.luau`), wired live in `LimbHUD.luau`.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), and `ALL_GUARDRAILS_PASS=True` across all 10 files. Live Studio `F5` check awaits user verification.

## [gemini] 2026-12-30 - Move Self Level/XP Bar & Popups to Waist HUD, Keep Overhead Billboard for Other Players [DONE]
### Goal
1. Update `src/client/survival/PlayerVitalHudClient.luau`:
   - Remove the overhead `BillboardGui` from `localPlayer`'s own head.
   - Attach overhead `BillboardGui` (`ShdOtherLevelXpHeadGui`) above every **other** player's head (`plr ~= localPlayer`) displaying `LV X`, XP progress bar, XP count, and floating `+XX XP` / `LEVEL UP! LV X` popups (driven by replicated `SurvivalAgentLevel`/`SurvivalAgentXp`/`SurvivalAgentNextXp` attributes).
   - Keep the Option 1 orange top-left player card (`CoreGuiType.Health = false`, avatar, `LV X`, HP bar + ghost trail, Gold chip, bottom XP bar).
2. Add the local player's `LV X`, current XP bar (`XP cur / next (%)`), and floating `+XX XP` / `LEVEL UP!` popup directly inside the 3D Waist HUD (`ShdWaistVitals.luau`, `ShdWaistHudPcLayout.luau`, `ShdWaistHudMobileLayout.luau`).
3. Wake the 3D Waist HUD in `ShdWaistHudClient.luau` whenever the local player's XP or Level changes so the gain is immediately visible on their waist.
4. Rebuild via `rojo sourcemap` + `rojo build` and run static Luau guardrails.

### Files
- `src/client/survival/PlayerVitalHudClient.luau`
- `src/client/ui/waist/ShdWaistVitals.luau`
- `src/client/ui/waist/ShdWaistHudPcLayout.luau`
- `src/client/ui/waist/ShdWaistHudMobileLayout.luau`
- `src/client/ui/ShdWaistHudClient.luau`

### Result
- Updated `src/client/survival/PlayerVitalHudClient.luau`: removed `BillboardGui` from `localPlayer`'s head and moved it to all **other** players (`ShdOtherLevelXpHeadGui`, tracking `Players.PlayerAdded`/`PlayerRemoving`, `CharacterAdded`/`CharacterRemoving`, `LV X`, XP bar, and `+XX XP` / `LEVEL UP! LV X` popups). Kept the Option 1 orange top-left player card intact (`CoreGuiType.Health = false`).
- Added local player's `WaistLevelXpRow` (`LV X`, amber XP progress bar + `XP cur / next (%)`, floating `+XX XP` / `LEVEL UP! LV X` popup) inside `src/client/ui/waist/ShdWaistVitals.luau` on both PC (`y = 112`) and Mobile (`y = 62`).
- Expanded waist canvas in `ShdWaistHudPcLayout.luau` (`CanvasH 166 -> 192`, `BaseSizeStuds 0.71x0.52`, shifted `pcMedsRow`/`carryBtn` to `y = 138`) and `ShdWaistHudMobileLayout.luau` (`CanvasH 62 -> 86`, `BaseSizeStuds 1.48x0.51`).
- Woke the 3D waist hologram automatically on XP/Level change in `src/client/ui/ShdWaistHudClient.luau`.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), and `ALL_GUARDRAILS_PASS=True` across all 5 files. Live Studio `F5` multi-player visual check awaits user verification.

## [gemini] 2026-12-30 - Custom Orange Player Vital HUD (Option 1), Disable Default Health Bar, XP Gain Popups & Overhead Head Level/XP [DONE]
### Goal
1. Replicate `AgentXp` (`SurvivalAgentXp`) and `AgentNextXp` (`SurvivalAgentNextXp`) attributes on both `player` and `char` in `SurvivalTypes.luau` and `MasteryService.luau`.
2. Build `src/client/survival/PlayerVitalHudClient.luau` implementing Option 1 (`SHD Squad Mirror Card`) in orange `#F67420`:
   - Disable default Roblox health bar (`StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)`).
   - Avatar headshot photo + overlapping `LV X` badge, callsign + status tag, orange HP bar with delayed damage ghost bar, Gold readout, and full-width bottom XP progress bar (`XP current / max` + `%`).
   - Show animated XP gain toast (`+XX XP` / `LEVEL UP! LV X`) on both the HUD card and the player's overhead head `BillboardGui` whenever XP/Level increases.
   - Attach overhead `BillboardGui` on the local player's head displaying `LV X`, current XP bar & numbers, and floating `+XP` popups.
3. Wire `PlayerVitalHudClient` into `SurvivalClientBootstrap.luau`.
4. Adjust `PartyHudClient.luau` (`ShdSquadRosterPanel`) and `TutorialHud.client.luau` (`SafeShelterTutorialBtn`) positions so nothing overlaps top-left.
5. Rebuild via `rojo sourcemap` + `rojo build` and run static Luau guardrails.

### Files
- `src/shared/survival/SurvivalTypes.luau`
- `src/server/survival/MasteryService.luau`
- `src/client/survival/PlayerVitalHudClient.luau`
- `src/client/survival/SurvivalClientBootstrap.luau`
- `src/client/survival/PartyHudClient.luau`
- `src/client/TutorialHud.client.luau`

### Result
- Added `AgentXp` (`SurvivalAgentXp`) and `AgentNextXp` (`SurvivalAgentNextXp`) attributes to `SurvivalTypes.luau` and replicated them on both `player` and `char` inside `MasteryService.luau`.
- Created `src/client/survival/PlayerVitalHudClient.luau` (Option 1 `SHD Squad Mirror Card` in orange `#F67420`):
  - Disables Roblox default health bar (`StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)`).
  - Top-left card (`304x120` PC / `268x108` Mobile) with cached headshot avatar, overlapping `LV X` badge, callsign + status (`ACTIVE`/`LOW HP`/`DOWNED`), orange HP bar with trailing damage ghost bar, Gold chip (`1,450 G`), and full-width bottom XP bar (`XP current / next (%)`).
  - Overhead `BillboardGui` (`ShdSelfLevelXpHeadGui`) above the local player's head displaying `LV X`, current XP bar + text, and floating `+XX XP` / `LEVEL UP! LV X` popups (coalesced via `task.defer` so level-ups fire cleanly once).
- Wired into `SurvivalClientBootstrap.luau`; shifted `PartyHudClient.luau` (`IN SQUAD` -> `safeTopY + 142` PC / `+ 128` Mobile) and `TutorialHud.client.luau` (`OPEN TUTORIAL` -> `x = 332` PC / `y = safeTopY + 124` Mobile) to avoid overlap.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), and `ALL_GUARDRAILS_PASS=True` across all 6 files. Live Studio `F5` visual check awaits user verification.

## [gemini] 2026-12-30 - Fix Vehicle 4-Player Exit Flip/Launch & Broken Player/Monster Impact Knockback [DONE]
### Goal
1. Fix vehicle flipping and flying when 4 players exit (`DevVehicleService.luau` + `DevVehicleController.luau`):
   - Make `DRIVER_COLLISION_GROUP` non-collidable with itself so 4 seated/exiting players never push each other inside the cab or doorways.
   - Keep exiting characters `Massless = true` and in `DRIVER_COLLISION_GROUP` until `placeCharacterAtExitSide` moves them outside and confirms zero overlap with the pickup/trailer (instead of restoring mass before teleport and forcing `"Default"` after `0.15s`).
   - Exclude all player characters from `rcExit` raycasts, widen `sideDist` to `7.4`, move rear fallback behind attached trailer (`z = 23.0` when attached), and return `NetworkOwner` to `entry.Owner` when driver exits.
   - Update suspension/wheel raycasts in `DevVehicleController.luau` to ignore ALL players, NPCs, and monsters (`RespectCanCollide = true`, `CollisionGroup = "DevVehicleBody"`, exclude all `Players` characters + `raycastGroundOnly` retry skipping `Humanoid` models) so nobody standing next to a tire can trigger a `3.2x` spring spike that flips/launches the truck.
2. Fix broken knockback ("mental") on players, NPCs, and monsters:
   - Lower victim `impactLaunchRemote` `Physics` state threshold in `DevVehicleController.luau` from `48.0 -> 16.0` (so Roblox `Running` state stops cancelling knockback on frame 1).
   - Fix `impactReportRemote` in `DevVehicleService.luau` to use `findEntryForSeatedPlayer(player)` (`curIdx == 1`) instead of `activeByUserId[player.UserId]` (so non-owner drivers also trigger hits).
   - Restore punchy grounded knockback (slow `horiz = speed * 1.15 + 7.5`, `up = 4.0`, `ragdollSec = 0.6`; high `horiz = speed * 1.25 + 12.0`, `up = clamp(speed * 0.28 + 5.5, 6.5, 22.0)`, `ragdollSec = clamp(1.0 + speed * 0.03, 1.1, 3.2)`), lower `FullRagdoll` threshold to `16.0`, and apply `hum:ChangeState(Enum.HumanoidStateType.Physics)` for NPCs at `speed >= 12.0`.
3. Rebuild via `rojo sourcemap` + `rojo build` and run static Luau guardrails.

### Files
- `src/server/survival/DevVehicleService.luau`
- `src/client/survival/DevVehicleController.luau`

### Result
- Fixed 4-player exit flip/launch in `DevVehicleService.luau` & `DevVehicleController.luau`:
  - `DRIVER_COLLISION_GROUP` vs `DRIVER_COLLISION_GROUP` set non-collidable.
  - Added `isCharacterClearOfVehicle` + `restoreExitCollisionWhenClear` so exiting players remain `Massless = true` and non-colliding with the vehicle/each other until verified clear (up to `1.2s` failsafe).
  - Updated `placeCharacterAtExitSide` (`sideDist = 7.4`, excludes all player characters, rear fallback `z = 23.0` when trailer attached + roof fallback).
  - Returned `NetworkOwner` to `entry.Owner` when driver exits (`sIdx == 1`).
  - Added `raycastGroundOnly` in `DevVehicleController.luau` with `RespectCanCollide = true`, `CollisionGroup = "DevVehicleBody"`, all `Players` characters excluded, and retry skipping `Humanoid`/vehicle models across pickup, trailer, jockey, and observer wheel raycasts.
- Fixed player/NPC/monster knockback ("mental"):
  - Lowered `impactLaunchRemote` victim `Physics` state threshold from `48.0 -> 16.0` in `DevVehicleController.luau`.
  - Switched `impactReportRemote` in `DevVehicleService.luau` to `findEntryForSeatedPlayer(player)` (`curIdx == 1`) so non-owner drivers register hits too.
  - Tuned grounded punchy knockback (slow `horiz = speed * 1.15 + 7.5`, `up = 4.0`; high `horiz = speed * 1.25 + 12.0`, `up = clamp(speed * 0.28 + 5.5, 6.5, 22.0)`), `FullRagdoll` at `speed >= 16.0`, and NPC `Physics` state at `speed >= 12.0`.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), and `ALL_GUARDRAILS_PASS=True`. Live Studio 4-player exit & monster/player ram retest awaits user verification.

## [gemini] 2026-12-30 - Add Admin UserId 172361566 & Ground Vehicle Bump Launch Physics [DONE]
### Goal
1. Add userId `172361566` to `src/shared/survival/DevAccessConfig.luau`.
2. Tone down vehicle bump launch velocity in both `src/server/survival/DevVehicleService.luau` and `src/client/survival/DevVehicleController.luau` (matching frame-0 client prediction) so slight nudges do not launch characters into the air.
3. Rebuild via `rojo sourcemap` + `rojo build` and run static Luau guardrails.

### Files
- `src/shared/survival/DevAccessConfig.luau`
- `src/server/survival/DevVehicleService.luau`
- `src/client/survival/DevVehicleController.luau`

### Result
- Added `172361566` to `userIds` in `src/shared/survival/DevAccessConfig.luau`.
- Grounded vehicle bump launch physics in both `src/server/survival/DevVehicleService.luau` and `src/client/survival/DevVehicleController.luau` (matching frame-0 prediction):
  - Slow bump (`2.5..11.9 studs/s`): `horizLaunch = speed * 1.05 + 3.5` (from `speed * 1.4 + 10.0`), `upLaunch = 1.5` (from `7.5`), `ragdollSec = 0.5` (from `0.65`).
  - High speed (`>= 12.0 studs/s`): `horizLaunch = speed * 1.05 + 6.0` (from `speed * 1.35 + 16.0`), `upLaunch = math.clamp(speed * 0.22 + 4.0, 5.0, 20.0)` (from `math.clamp(speed * 0.45 + 12.0, 14.0, 54.0)`), `ragdollSec = math.clamp(0.9 + speed * 0.025, 1.0, 2.8)` (from `math.clamp(1.1 + speed * 0.032, 1.2, 4.2)`).
  - Raised `FullRagdoll` speed threshold from `24.0` to `26.0 studs/s`.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), and `ALL_GUARDRAILS_PASS=True`. Live Studio `F5` test awaits user verification.

## [gemini] 2026-12-30 - Show Unsecured Drops, Bought Gadgets & Suppressor in [Tab] Inventory [DONE]
### Goal
1. Display `bag.UnsecuredLoot` (items picked up from monster carves, broken armor drops, and scrap piles outside Safe Shelter) inside `[Tab]` -> `ARSENAL` -> `LOOT` alongside secured `bag.MonsterLoot`, plus include it in the `ARSENAL` tab badge count and `Armor` craft hint in `src/client/LimbHUD.luau`.
2. Render bought tactical gadgets (`DecoyCan`, `AcidVial`, `ShockBomb`, `ImprovisedSuppressor`) inside `[Tab]` -> `ARSENAL` -> `MED` with live counts.
3. Subscribe `bindPlayerAttr` to throwable/suppressor/unsecured attributes and call `BackpackAction:FireServer("RequestSync")` whenever `[Tab]` opens so inventory is always up to date right after buying or picking up drops.
4. Rebuild via `rojo sourcemap` + `rojo build` and run static Luau guardrails.

### Files
- `src/client/LimbHUD.luau`

### Result
- Cross-checked all 40 store items, 15 monster drop IDs, 11 workbench IDs, and 5 store weapons: server grants were all valid (`0` missing IDs in `BackpackConfig` / `MaterialsOrder`).
- Fixed the real UI root causes in `src/client/LimbHUD.luau`:
  - Displayed `bag.UnsecuredLoot` alongside `bag.MonsterLoot` in `ARSENAL -> LOOT` (`[BAG xN]` amber badge + `"BANK AT SHELTER"` button state), added it to the `ARSENAL` badge total, and added `+bagCnt` hint inside `Armor` crafting.
  - Added live rows for **`ACOUSTIC DECOY CAN`**, **`VOLATILE ACID VIAL`**, **`STORMBURST EMP BOMB`**, and **`IMPROVISED SUPPRESSOR`** (`shots/12`) inside `ARSENAL -> MED`.
  - Subscribed `bindPlayerAttr` to throwable, suppressor, and unsecured salvage attributes, and triggered `BackpackAction:FireServer("RequestSync")` every time `[Tab]` opens.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), and `ALL_GUARDRAILS_PASS=True`. Live Studio `F5` buy & loot check awaits user verification.

## [gemini] 2026-12-30 - Block Driver [G] Throwables & Add Passenger [G] Lean-Out + Drive-By Cam [DONE]
### Goal
1. Block `[G]` throwable arming & throwing while driving (`WorkbenchClient.luau` blocks `setThrowableArmed(true)` & auto-disarms on `IsDrivingVehicle == true`, plus gates `[C]` Focus Scan inside vehicles; `ThrowableService.luau` rejects `"Throw"` from drivers server-side).
2. Let passengers holding `[G]` lean out the window (`DevVehicleController.luau` treats `ShdThrowableArmed` as a 1-hand GTA lean-out with door-frame `LeftHand` grab & `RightHand` camera aim) and push the outer-shoulder camera out (`ShdWaistHudClient.luau`).
3. Rebuild via `rojo sourcemap` + `rojo build` and run static Luau guardrails.

### Files
- `src/client/survival/WorkbenchClient.luau`
- `src/server/survival/ThrowableService.luau`
- `src/client/survival/DevVehicleController.luau`
- `src/client/ui/ShdWaistHudClient.luau`

### Result
- Blocked `[G]` throwables while driving on both client (`WorkbenchClient.luau` gates `setThrowableArmed`, `toggleThrowableArmed`, `[G]`, auto-disarms on switching to driver, and gates `[C]` Focus Scan while `IsInVehicle == true`) and server (`ThrowableService.luau` rejects `"Throw"` if `IsDrivingVehicle == true` or sitting in `VehicleSeat`).
- Mirrored `ShdThrowableArmed` onto `Character` so passengers holding `[G]` automatically lean out the window (1-hand GTA lean + door-frame grab + right-hand camera aim in `DevVehicleController.luau`) and push the outer-shoulder camera clear (`ShdWaistHudClient.luau`).
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), and static guardrails (`WorkbenchClient`, `ThrowableService`, `DevVehicleController` `PASS=True`; `ShdWaistHudClient` pre-existing regex `-1` verified balanced `depth=0`). Live Studio `F5` test awaits user verification.

## [gemini] 2026-12-30 - Upgrade Vehicle Impact & Run-Over SFX with Layered Body Thud Audio [DONE]
### Goal
1. Import `SoundAssets` in `DevVehicleService.luau` and `DevVehicleController.luau` (reusing verified `BodyImpact`, `BodyThudHeavy`, `BodyThudCrack`, `MetalImpact`).
2. Add `playVehicleBodyThud(pos, speed, isRunOver)` helper:
   - Frame-0 immediate local playback in `DevVehicleController.luau` when the bumper contacts a target.
   - Authoritative 3D world-space playback in `DevVehicleService.luau` for both bumper impacts (`processVehicleImpact`) and tire run-overs (`kelindes`) so victims and nearby players hear the impact too.
3. Rebuild via `rojo sourcemap` + `rojo build` and run static Luau guardrails.

### Files
- `src/server/survival/DevVehicleService.luau`
- `src/client/survival/DevVehicleController.luau`

### Result
- Added layered 3D velocity-scaled body-thud SFX in `DevVehicleService.luau` (`playVehicleBodyThud`) using verified `SoundAssets`: slow bump (`BodyImpact`), medium (`BodyThudHeavy` + `BodyImpact`), high-speed slam (`BodyThudHeavy` + `BodyThudCrack` + subtle `MetalImpact`), and tire run-over (`BodyThudCrack` + `BodyThudHeavy` pitched low).
- Added instant frame-0 `playLocalImpactThud` on bumper contact in `DevVehicleController.luau` so the driver hears the thud immediately with zero lag.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), and `ALL_GUARDRAILS_PASS=True` across both files. Live Studio `F5` audio check awaits user verification.

## [gemini] 2026-12-30 - Fix Vehicle Impact Real HP/Vitality Drain & Block Hits on Seated Occupants [DONE]
### Goal
1. Fix vehicle bumper/run-over damage not reducing main HP bar (`DevVehicleService.luau`):
   - Call `LimbHealthService.ApplyBulletWound(targetModel, hitLimb, Vector3.zero, Vector3.yAxis, finalDmg, bleedAdd, true)` alongside `ApplyLimbDamage` so BOTH individual limb health AND real `Vitality`/`Humanoid.Health` drop cleanly (with bleeding, combat tag, and Downed Gate).
   - Also record attacker via `LimbHealthService.RecordAttacker` when a driver hits/runs over a player.
2. Fix seated players getting hit/crushed inside vehicles (`DevVehicleService.luau` & `DevVehicleController.luau`):
   - Publish `occChar:SetAttribute("IsInVehicle", true)` / `false` authoritatively on the **server** inside `sObj:GetPropertyChangedSignal("Occupant")` (and reset on `DespawnPlayerVehicle`).
   - Check `hum.SeatPart ~= nil` AND `IsInVehicle == true` in `processVehicleImpact`, the server `Heartbeat` tire run-over loop, and the client bumper sweep.
3. Rebuild via `rojo sourcemap` + `rojo build` and run static Luau guardrails.

### Files
- `src/server/survival/DevVehicleService.luau`
- `src/client/survival/DevVehicleController.luau`

### Result
- Added `LimbHealthService.ApplyBulletWound(..., true)` and `LimbHealthService.RecordAttacker` alongside `ApplyLimbDamage` on both bumper impacts (`bleedAdd 0.8..3.0`) and tire run-overs (`bleedAdd 4.5`) in `DevVehicleService.luau`, so real `Vitality` / `Humanoid.Health`, limb fracture, bleeding, and Downed Gate all trigger cleanly.
- Published `IsInVehicle = true` / `false` authoritatively on the server inside the `Occupant` listener (plus `DespawnPlayerVehicle`), and guarded `hum.SeatPart ~= nil` across `processVehicleImpact`, server `Heartbeat` tire run-over, and client bumper sweep so NO seated player inside ANY vehicle can ever be hit or crushed.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), and `ALL_GUARDRAILS_PASS=True` across both files. Live Studio `F5` combat retest awaits user verification.

## [gemini] 2026-12-30 - Limb-Specific Vehicle Impact ("Tubruk") & Tire Run-Over ("Kelindes") Damage [DONE]
### Goal
1. Add exact R15 limb resolution (`resolveHitLimb`) and limb damage multipliers (`Head 1.45x`, `Legs 1.18x`, `Torso 1.0x`, `Arms 0.90x`) in `src/server/survival/DevVehicleService.luau`.
2. Update `processVehicleImpact` and `impactReportRemote` to accept the exact overlapped limb name (`DevVehicleController.luau` sends `hitLimbName`) and apply regional limb damage via `LimbHealthService.ApplyLimbDamage` starting at `speed >= 12.0` (respecting `ZoneService.IsPvpAllowed`).
3. Add dedicated per-wheel tire run-over (`kelindes`) detection in `DevVehicleService.luau` `Heartbeat` across all 4 pickup wheels + 2 attached trailer wheels (`speed >= 5.0`), dealing heavy crush damage directly to the exact crushed limb (`0.55s` cooldown) with a victim toast.
4. Route monster bumper impacts (`speed >= 8.0`) & tire run-overs (`speed >= 5.0`) through `MonsterComponentService.ApplyHit` (tear power, armor pierce, weakpoint damage, driver attribution).
5. Add frame-0 client knockback prediction in `DevVehicleController.luau` so impacts feel instantaneous with zero round-trip ghosting.
6. Rebuild via `rojo sourcemap` + `rojo build` and run static Luau guardrails.

### Files
- `src/server/survival/DevVehicleService.luau`
- `src/client/survival/DevVehicleController.luau`

### Result
- Added `VALID_LIMB_MULT` (`Head 1.45x`, `Legs 1.18x`, `Torso 1.0x`, `Arms 0.90x`) and `resolveHitLimb` in `DevVehicleService.luau`; updated `processVehicleImpact` and `impactReportRemote` to apply exact limb damage starting at `speed >= 12.0` (respecting `ZoneService.IsPvpAllowed`).
- Added per-wheel tire run-over crush check (`kelindes`) across all 4 pickup wheels + 2 attached trailer wheels (`speed >= 5.0`, `0.55s` cooldown), dealing heavy regional crush damage + victim toast.
- Wired `MonsterComponentService.ApplyHit` on both monster bumper hits (`speed >= 8.0`, fallback `hum:TakeDamage`) and monster tire run-overs (`speed >= 5.0`) attributed to the active driver.
- Added frame-0 client knockback velocity prediction in `DevVehicleController.luau` (forwarding `limbHitName`, skipping SafeShelter players) so impacts feel realtime on the driver screen.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), and `ALL_GUARDRAILS_PASS=True` across both files. Live Studio `F5` combat test awaits user verification.

## [gemini] 2026-12-30 - Boost 4x4 Low-Range Torque & Hill-Climb Grip from Standstill [DONE]
### Goal
1. Boost `MaxDriveAccel` (`52.0 -> 82.0`), `ReverseAccel` (`58.0 -> 84.0`), and `TireMu` (`1.00 -> 1.35`) in `src/shared/survival/VehicleConfig.luau`.
2. Boost low-speed launch multiplier (`0.45 -> 0.85` fwd / `0.75` rev), extend `hillAssist` to `planar < 28.0` at `1.15x` gravity compensation, and lift `lowSpeedCrawl` `longCap` to `limit` in `src/client/survival/DevVehicleController.luau` so the pickup climbs steep slopes cleanly from a full stop.
3. Rebuild via `rojo sourcemap` + `rojo build` and run static Luau guardrails.

### Files
- `src/shared/survival/VehicleConfig.luau`
- `src/client/survival/DevVehicleController.luau`

### Result
- Raised `MaxDriveAccel` (`52 -> 82`), `ReverseAccel` (`58 -> 84`), and `TireMu` (`1.00 -> 1.35`) in `VehicleConfig.luau`.
- Boosted low-speed launch boost (`0.85` fwd / `0.75` rev), extended `hillAssist` (`planar < 28.0`, `1.15x` gravity compensation), tightened braking flip threshold (`3.5 -> 1.5`), and lifted `lowSpeedCrawl` `longCap` to full `limit` in `DevVehicleController.luau`.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), and `ALL_GUARDRAILS_PASS=True` across both files. Live Studio `F5` hill-climb test awaits user verification.

## [gemini] 2026-12-30 - Fix Truck Bouncing Backward on Low-Speed Monster/NPC/Player Bumps [DONE]
### Goal
1. Increase `chassis.CustomPhysicalProperties` density (`0.85 -> 4.5`) and set elasticity to `0.0` in `DevVehicleService.luau` so the heavy 4x4 never bounces off characters.
2. Lower vehicle impact detection threshold from `12.0 -> 2.5 studs/s` in `DevVehicleService.luau` (`processVehicleImpact`, `impactReportRemote`, `Heartbeat` sweep) and `DevVehicleController.luau` (client bumper sweep).
3. Scale low-speed (`2.5..11.9 studs/s`) bumps as a gentle stumble/shove with zero damage (keeping lethal/heavy launch at `>= 22..24 studs/s`), so the victim always gets pushed aside while the truck keeps rolling smoothly.
4. Rebuild via `rojo sourcemap` + `rojo build` and run static Luau guardrails.

### Files
- `src/server/survival/DevVehicleService.luau`
- `src/client/survival/DevVehicleController.luau`

### Result
- Increased `chassis.CustomPhysicalProperties` density from `0.85` to `4.5` and set elasticity to `0.0` in `DevVehicleService.luau` so the truck never recoils off humanoids.
- Lowered bumper impact detection threshold from `12.0` to `2.5 studs/s` across `DevVehicleService.luau` (`processVehicleImpact`, `impactReportRemote`, `Heartbeat` sweep) and `DevVehicleController.luau` (client bumper sweep).
- Scaled slow bumps (`2.5..11.9 studs/s`) as gentle `Stumble`/shoves (`0.45s` cooldown, zero damage), while keeping heavy launches & damage at `>= 22..24 studs/s`.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), and `ALL_GUARDRAILS_PASS=True` across both files. Live Studio `F5` slow-bump test awaits user verification.

## [gemini] 2026-12-30 - Compact Minimal Vehicle HUD (62% Smaller) & Wider Outer Drive-By Camera [DONE]
### Goal
1. Redesign `hudCard` in `src/client/survival/DevVehicleController.luau` from bulky `420x208` down to a sleek minimal **`316x104`** strip (~62% smaller!) with speedometer (`KM/H | GEAR`), compact 2x2 PUBG seat grid (`DRV`/`FR`/`RL`/`RR` with `OCC` occupied state), compact `ALL`/`PTY`/`FRD` access toggle, and `EXIT [E]` button.
2. Push passenger drive-by camera significantly further outward & higher so the truck cab/roof luggage never blocks aiming (`SmoothCameraController.luau`: `±4.25 -> ±3.85` right, `+1.65 -> +1.75` up, `+2.0 -> +1.4` dist; `ShdWaistHudClient.luau`: `±4.1, 1.6, 0` armed / `±2.2, 0.85, 0` unarmed).
3. Rebuild via `rojo sourcemap` + `rojo build`, run static Luau guardrails, and verify live in Roblox Studio MCP `screen_capture`.

### Files
- `src/client/survival/DevVehicleController.luau`
- `src/client/SmoothCameraController.luau`
- `src/client/ui/ShdWaistHudClient.luau`

### Result
- Shrunk `hudCard` in `DevVehicleController.luau` from `420x208` to **`316x104`** (~62% smaller area): left telemetry (`KM/H · gear`, surface %, `SEATS x/4` / `BRAKE` / `CARGO`), center compact 2x2 PUBG seat grid (`DRV`/`FR`/`RL`/`RR`, orange active, muted-red `OCC` when taken), right stacked `ALL`/`PARTY`/`FRIEND` + `EXIT [E]`, zero bulky hint banner.
- Pushed drive-by camera wider & higher in `SmoothCameraController.luau` (`±4.25 -> ±3.85`, `+1.65 -> +1.75`, `+2.0 -> +1.4` dist) and `ShdWaistHudClient.luau` (`±4.1, 1.6, 0` armed, `±2.2, 0.85, 0` unarmed).
- Visually verified live in Roblox Studio MCP `screen_capture` (`CompactHUD_WiderCam_FR_2`): sleek `316x104` HUD sits cleanly above weapon strip with zero overlap, and the camera crosshair clears the roof rack cleanly on the right side.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), and static guardrails (`DevVehicleController.luau` & `SmoothCameraController.luau` `PASS=True`; `ShdWaistHudClient.luau` pre-existing regex `-1` verified balanced `depth=0`).

## [gemini] 2026-12-30 - Fix Moving SwitchSeat Self-Hit Ragdoll & Aim Arm Pointing Down [DONE]
### Goal
1. Fix Driver -> Passenger while driving triggering self-hit ragdoll (`DevVehicleService.luau` & `DevVehicleController.luau`):
   - Add `switchGraceUntil` map (`0.65s` grace window during & after `SwitchSeat`).
   - Keep `char` riding at `targetSeat.CFrame` right before `targetSeat:Sit(hum)`, and delay clearing `switchingChars[char]` by `0.25s` after seating.
   - Skip `switchingChars[m]` / `switchGraceUntil[m]` / `IsInVehicle == true` in `processVehicleImpact`, the server `Heartbeat` sweep & ragdoll auto-eject failsafe, and the client bumper sweep.
2. Fix drive-by aiming arm pointing down (`DevVehicleController.luau`):
   - Switch `DevDriveByAimR` from `Enum.IKControlType.LookAt` (which rotates `RightHand` `-Z` downward) to `Enum.IKControlType.Position`, targeting `rUpper.Position + aimDir * 2.2 + Vector3.new(0, 0.30, 0)` so the shooting arm extends straight toward the camera crosshair.
3. Rebuild via `rojo sourcemap` + `rojo build`, run static Luau guardrails, and live-inspect/playtest in Roblox Studio via MCP.

### Files
- `src/server/survival/DevVehicleService.luau`
- `src/client/survival/DevVehicleController.luau`

### Result
- Added `switchGraceUntil` (`0.65s`), seat-frame pivot alignment + velocity inheritance during `SwitchSeat`, delayed `switchingChars` clear (`0.25s`), and self-hit guards in `processVehicleImpact`, server `Heartbeat` sweep/auto-eject, and client bumper sweep so moving seat switches never trigger self-hit ragdoll.
- Switched `DevDriveByAimR` from `IKControlType.LookAt` to `IKControlType.Position` (`SmoothTime = 0.03`, target `rUpper.Position + aimDir * 2.2 + Vector3.new(0, 0.30, 0)`), verified live in Roblox Studio MCP playtest (prior `armY = -0.64` fixed to `armY = +0.12`, `armDotTarget = 0.982`, `barrelDotTarget = 0.993` at level aim; raised `+0.12 -> +0.30` so barrel sits dead-level).
- Visually verified R15 gate guards, 4 `SeatPrompt_*` door prompts, 2x2 PUBG seat grid HUD (`FR (YOU)`, `ACCESS: ALL`, `EXIT [E]`, `SEATS: 1 / 4`), and clean console via Studio MCP `screen_capture`. Note: Assistant `execute_luau` runs in its own module VM so spawning via Dev Console in the real Client VM is needed to verify `SwitchSeat` end-to-end.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), and `ALL_GUARDRAILS_PASS=True` across both files.

## [gemini] 2026-12-30 - Replace Seat Picker Popup with 4 Direct Per-Door Seat Prompts [DONE]
### Goal
1. Replace the `OpenSeatPicker` popup flow in `DevVehicleService.luau` with 4 direct per-door `ProximityPrompt`s (`SeatPrompt_DRV`, `SeatPrompt_FR`, `SeatPrompt_RL`, `SeatPrompt_RR`), each anchored at its own door (`±3.6`, `Z = -0.58 / 2.35`, `MaxActivationDistance = 7.5`).
2. Each prompt immediately sits the player in that exact seat (if unoccupied & access allowed) and disables itself whenever that seat is occupied.
3. Remove `VehicleSeatPickerGui` / `OpenSeatPicker` from `DevVehicleController.luau` (keeping the in-vehicle 2x2 PUBG seat grid, `[C]` cycle, `OCCUPIED` state, `[E]` exit, and `EXIT [E]` button!).
4. Hide all `SeatPrompt_*` prompts locally while `IsInVehicle == true` in `ShdPromptClient.luau`.
5. Rebuild via `rojo sourcemap` + `rojo build` and run static Luau guardrails.

### Files
- `src/server/survival/DevVehicleService.luau`
- `src/client/survival/DevVehicleController.luau`
- `src/client/ui/ShdPromptClient.luau`

### Result
- Replaced `PickupEnterPrompt` / `PickupPassengerPrompt` + `OpenSeatPicker` in `DevVehicleService.luau` with 4 direct per-door prompts (`SeatPrompt_DRV`, `SeatPrompt_FR`, `SeatPrompt_RL`, `SeatPrompt_RR`, `MaxActivationDistance = 7.5`). Pressing `[E]` at a door immediately sits the player into that exact seat (auto-hidden when occupied).
- Removed `VehicleSeatPickerGui` popup from `DevVehicleController.luau` while keeping the in-vehicle 2x2 PUBG seat grid, `OCCUPIED` state, `[C]` cycle, `[E]` exit, and `EXIT [E]` button.
- Updated `ShdPromptClient.luau` to hide all `SeatPrompt_*` prompts locally while `IsInVehicle == true`.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), and `ALL_GUARDRAILS_PASS=True` across all 3 files. Live Studio `F5` playtest awaits user verification.

## [gemini] 2026-12-30 - Fix Passenger Exit Bug + Add 2x2 Seat Picker on Vehicle Entry [DONE]
### Goal
1. Fix passenger exit bug permanently:
   - In `DevVehicleController.luau`: handle `KeyCode.E` exit even if `gameProcessed == true` (when not typing in a `TextBox`), send `ExitSeat` with `rig.PickupModel` fallback, remove conflicting client-side `hrp.CFrame` teleport + premature `hum.Sit = false` (let server authoritative `placeCharacterAtExitSide` handle exit teleport & GTA bail-out roll cleanly!), and add a clickable **`EXIT [E]`** button inside the vehicle HUD.
   - In `DevVehicleService.luau`: harden `ExitSeat` lookup so it scans `activeByPickupModel` by `seatObj.Occupant == hum` / `arg1` `pickupModel` if `hum.SeatPart` already cleared.
2. Add **2x2 PUBG-style Seat Picker on entry**:
   - In `DevVehicleService.luau`: change both `PickupEnterPrompt` and `PickupPassengerPrompt` to open the seat picker (`seatActionRemote:FireClient(player, "OpenSeatPicker", pickupModel)`) and add server-authoritative `"EnterSeat"` handler (`1..4`, distance check `<= 22`, access mode check, seat unoccupied check, `NetworkOwner` if driver).
   - In `DevVehicleController.luau`: build compact `VehicleSeatPickerGui` (2x2 front `DRV`/`FR` + rear `RL`/`RR`, `116x44` tap targets, live `OCCUPIED` state, hotkeys `1`/`2`/`3`/`4`, `ESC` / `CANCEL`, auto-close if walking > `22` studs away).
3. Rebuild via `rojo sourcemap` + `rojo build` and run static Luau guardrails.

### Files
- `src/server/survival/DevVehicleService.luau`
- `src/client/survival/DevVehicleController.luau`

### Result
- Fixed passenger & driver exit permanently: `DevVehicleController.luau` handles `[E]` even when `gameProcessed == true` (only skipping `TextBox` focus), sends `ExitSeat` with `rig.PickupModel`, removes conflicting client-side teleport, and adds a clickable **`EXIT [E]`** button (`138x44px`); `DevVehicleService.luau` scans `activeByPickupModel` / `arg1` by `seatObj.Occupant == hum` so exit requests never drop.
- Replaced blind Driver/Passenger entry with a **2x2 PUBG-style Seat Picker** (`VehicleSeatPickerGui`): both `[E]` prompts open the picker (`Enter / Pick Seat`), allowing click or hotkeys `[1] DRV`, `[2] FR`, `[3] RL`, `[4] RR` with live **`OCCUPIED`** check, distance/access validation server-side (`EnterSeat`), `ESC`/`CANCEL`, and auto-close when walking > `22` studs away.
- Destroyed `pickerGui` cleanly in `DevVehicleController:Destroy()`.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), and `ALL_GUARDRAILS_PASS=True` across both files. Live Studio 2-player playtest awaits user verification.

## [gemini] 2026-12-30 - Drive-By Aim Arm Tracking, Ragdoll Auto-Eject Failsafe, & GTA Bail-Out Roll + Vehicle Coasting [DONE]
### Goal
1. Track the camera aim direction with the passenger's right shooting arm (`DevVehicleController.luau` `IKControl` `DevDriveByAimR`, `Type = LookAt`, clamped forward cone; throttled `"AimSync"` -> `DriveByAimDir` attribute in `DevVehicleService.luau` so other players also see your aim!).
2. Add ragdoll/downed auto-eject failsafe in `DevVehicleService.luau` Heartbeat (`0.15s`): if any seated occupant enters `FullRagdoll`, `IsDowned`, `IsMortallyDying`, `IsAgonyCurl`, or `Health <= 0`, detach weld and teleport them straight out their seat's door.
3. Add GTA-style moving bail-out roll in `DevVehicleService.luau`: exiting a vehicle moving `>= 22 studs/s` inherits `~62%` horizontal velocity + outward door push + small upward pop, enters `FullRagdoll`, fires `impactLaunchRemote`, and auto-recovers after `1.1..2.6s` (unless dead/downed).
4. Let an abandoned moving vehicle keep coasting/rolling naturally (`DevVehicleController.luau` `isOwnerParked`: only engage `handbrake` when `flatSpeed < 8.0 studs/s`, and pass `handbrake` state to `stepTrailerPhysics`).
5. Rebuild via `rojo sourcemap` + `rojo build` and run static Luau guardrails.

### Files
- `src/server/survival/DevVehicleService.luau`
- `src/client/survival/DevVehicleController.luau`

### Result
- Added `AimSync` remote command in `DevVehicleService.luau` (`DriveByAimDir` attribute) and `DevDriveByAimR` `IKControl` (`Type = LookAt`) + `DriveByAimTargetAtt` in `DevVehicleController.luau` so passengers' right gun arms track the camera aim direction for both local and remote viewers.
- Added `0.15s` ragdoll/downed auto-eject failsafe in `DevVehicleService.luau` Heartbeat: ejects any seated occupant entering `FullRagdoll`, `IsDowned`, `IsMortallyDying`, `IsAgonyCurl`, or `Health <= 0` cleanly out their seat's door.
- Added GTA moving bail-out roll inside `placeCharacterAtExitSide` (`flatSpeed >= 22 studs/s`): inherits `62%` car momentum + outward door pop (`7.5`) + lift (`6.5`), switches to `FullRagdoll`, launches client instantly via `impactLaunchRemote`, and auto-recovers after `1.1..2.6s` unless downed/dead.
- Changed `isOwnerParked` in `DevVehicleController.luau` so moving driverless vehicles coast naturally (`handbrake = curFlatSpeed < 8.0`) instead of slamming brakes immediately, including trailer parking brake sync.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), and `ALL_GUARDRAILS_PASS=True` across both files. Live Studio `F5` playtest awaits user verification.

## [gemini] 2026-12-30 - GTA Over-the-Shoulder Drive-By Camera Offset & Vehicle Raycast Exclude [DONE]
### Goal
1. Update `_stepShoulderCamera` in `src/client/SmoothCameraController.luau`:
   - When `IsVehiclePassenger == true`, push the shoulder camera out to the passenger's **outer window side** (`RL` left `-2.95`, `FR`/`RR` right `+2.95`), raise it slightly (`+1.05..+1.20` studs) to clear the door sill/roof, and pull distance back slightly (`+1.6` studs hip / `+1.2` studs ADS) so aiming is completely unobstructed.
   - Exclude the occupied vehicle assembly from `sideHit`/`backHit` camera raycasts so the cab roof/pillars never slam the camera into the player's torso.
2. Update `src/client/ui/ShdWaistHudClient.luau` so when `IsVehiclePassenger == true` (outside `SmoothCameraController` shoulder mode), `humNow.CameraOffset` shifts cleanly to the outer shoulder (`±2.75, 0.9, 0`) instead of lerping back to `Vector3.zero`.
3. Rebuild via `rojo sourcemap` + `rojo build` and run static Luau guardrails.

### Files
- `src/client/SmoothCameraController.luau`
- `src/client/ui/ShdWaistHudClient.luau`

### Result
- Updated `_stepShoulderCamera` in `SmoothCameraController.luau`: when `IsVehiclePassenger == true`, shifts camera out the occupied window side (`RL`: `-2.95 -> -2.65`, `FR`/`RR`: `+2.95 -> +2.65`), raises pivot (`+1.05 -> +1.20`), pulls back (`+1.6 -> +1.2` studs), and excludes the vehicle assembly from `sideHit`/`backHit` raycasts via a temporary `RaycastParams` copy.
- Updated `ShdWaistHudClient.luau` to preserve outer-shoulder `CameraOffset` (`±2.75, 0.9, 0` with tool, `±1.15, 0.35, 0` unarmed) while `IsVehiclePassenger == true`.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), and static guardrails (`SmoothCameraController.luau` `PASS=True`; `ShdWaistHudClient.luau` `strict=True`, `0 Motor6D`, `0 .C0/.C1`, `0 MaxTorque = 0`, `0 HumanoidRootPart.Anchored = true`, `0` em dash, per-line paren depth `0` — raw regex `-1` came from pre-existing string/comment combo). Live Studio `F5` check awaits user verification.

## [gemini] 2026-12-30 - Weapon-Aware Drive-By Pose (2-Hand Long Guns vs 1-Hand Door Grab) & Compact Readable NPC Dialogue [DONE]
### Goal
1. Update `stepAllPassengerDriveByPoses` in `src/client/survival/DevVehicleController.luau`:
   - Detect equipped weapon type via `Tool:GetAttribute("WeaponId")` / `Tool.Name`.
   - **Long guns** (`BlockSMG`, `BlockShotgun`, `FrontierRifle`, `HeavySniper`, etc.): disable `DevDriveByGripL` so **both hands stay on the weapon**, lean slightly higher & wider (`Root` up `+0.48`, out `+1.28`) with squared torso (`Waist` twist `-sideSign * 34 deg`) so the barrel clears the window sill cleanly.
   - **Pistols / 1-hand tools** (`BlockPistol`, sidearms): keep GTA 1-hand lean-out with `LeftHand` grabbing the door frame via `IKControl`.
2. Shrink `ShdNpcShoulderDialogue3D` in `src/client/ShelterStoreClient.client.luau` to a compact, crisp, readable sweet spot (`DIALOG_CANVAS 480x200`, `BaseSizeStuds 2.1x0.88`, `planeH 0.30..0.36 * halfH` PC / `0.36..0.42 * halfH` Mobile, max width `0.66 * halfW`, bumped internal font contrast/size so it stays sharp on both 720p and 1080p).
3. Rebuild via `rojo sourcemap` + `rojo build` and run static Luau guardrails.

### Files
- `src/client/survival/DevVehicleController.luau`
- `src/client/ShelterStoreClient.client.luau`

### Result
- Added `isTwoHandedFirearm` in `DevVehicleController.luau`: long guns (`SMG`, `Shotgun`, `Rifle`, `Sniper`, `Carbine`, `DMR`, `Heavy`) lean higher/wider with `DevDriveByGripL` disabled so both hands stay locked on the firearm; pistols/1-hand tools keep GTA 1-hand lean with `LeftHand` grabbing the door frame.
- Resized `ShdNpcShoulderDialogue3D` in `ShelterStoreClient.client.luau` (`480x200`, `BaseSizeStuds 2.1x0.88`, `planeH 0.30..0.36 * halfH` PC / `0.36..0.42 * halfH` Mobile, max width `0.66 * halfW` PC / `0.78 * halfW` Mobile) while keeping internal quote at `22px`, header `16px`, and buttons `48px` tall (`17px`) for sharp readability.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), and `ALL_GUARDRAILS_PASS=True` across both files. Live Studio `F5` visual check awaits user verification.

## [gemini] 2026-12-30 - GTA-Style Drive-By Lean-Out Animation & Door-Frame Grip IK [DONE]
### Goal
1. Create per-seat door-frame/window-sill `Attachment` anchors (`FR`, `RL`, `RR`) on `PickupChassis` inside `DevVehicleController.luau`.
2. Add smooth all-client `stepPassengerDriveByPoses` running in `PreSimulation` for every seated passenger (`sIdx = 2..4`):
   - When holding a `Tool`/firearm, blend smoothly into a GTA-style lean-out pose via AJU `AnimationConstraint.Transform` (`Root` shifts/rolls out the window, `Waist` twists/tilts outward, `Neck` stabilizes upright along sightline, hips/knees stay bent inside the seat).
   - Clamp the non-weapon support hand (`LeftHand`) onto the car door frame via `IKControl` (`Weight` smoothly blended with lean).
   - Add subtle camera-pitch tracking on `Waist` for the local passenger while aiming.
3. Clean up `IKControl` and reset joint `Transform`s automatically on unequip, exit, seat switch, or vehicle removal.
4. Rebuild via `rojo sourcemap` + `rojo build` and run static Luau guardrails.

### Files
- `src/client/survival/DevVehicleController.luau`

### Result
- Added client-side door-frame grip `Attachment`s (`DriveByGripAtt_2`/`_3`/`_4`) on `PickupChassis` for `FR`, `RL`, and `RR`.
- Added `stepAllPassengerDriveByPoses` in `PreSimulation` covering **all** passengers across **all** tracked vehicles: smooth exponential lean blend when holding a `Tool` (AJU `AnimationConstraint.Transform` on `Root`, `Waist`, `Neck`, hips/knees), subtle local camera pitch tracking, and `IKControl` (`DevDriveByGripL`) clamping `LeftHand` onto the door frame while `RightHand` stays free to aim and shoot.
- Ensured automatic one-time cleanup via `clearDriveByForChar` on exit, seat switch, or vehicle removal without interfering with on-foot animations.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), and `ALL_GUARDRAILS_PASS=True`. Live Studio 2-player visual check awaits user verification.

## [gemini] 2026-12-30 - Fix Passenger->Driver Switch, Hide Vehicle Prompts While Seated, Occupied Seat Check & 2x2 PUBG Seat Grid [DONE]
### Goal
1. Fix Passenger -> Driver switch losing driving controls (`DevVehicleService.luau` waits cleanly for `Seated(false)` release, sets `NetworkOwner` before `targetSeat:Sit(hum)`, verifies occupancy; `DevVehicleController.luau` adds direct `W/S/A/D` + Arrow fallback when `VehicleSeat.ThrottleFloat`/`SteerFloat` lags).
2. Hide vehicle `[E]` prompts (`PickupEnterPrompt`, `PickupPassengerPrompt`, `TrailerHitchPrompt`, `TrailerCargoPrompt`) locally while `IsInVehicle == true` in `ShdPromptClient.luau`, and guard server `enterPrompt`/`passPrompt` triggers when `tHum.SeatPart ~= nil`.
3. Add live occupancy check in `DevVehicleController.luau`: occupied seats show **`OCCUPIED`** and become non-clickable (`Active = false`), empty seats show seat code, your seat highlights orange.
4. Upgrade the 4-seat UI from a 1x4 strip to a **2x2 PUBG-style cabin grid** (`DRV`/`FR` front row, `RL`/`RR` rear row, `116x44` tap targets, subtle front hood bar, readable `>= 12px` text).
5. Rebuild via `rojo sourcemap` + `rojo build` and run static Luau guardrails.

### Files
- `src/server/survival/DevVehicleService.luau`
- `src/client/survival/DevVehicleController.luau`
- `src/client/ui/ShdPromptClient.luau`

### Result
- Fixed Passenger -> Driver switch in `DevVehicleService.luau` (`hum:ChangeState(GettingUp)`, `task.delay(0.06)`, `SetNetworkOwner` before `targetSeat:Sit(hum)`, `hum.Sit = true`) and guarded `enterPrompt`/`passPrompt` triggers against `tHum.SeatPart ~= nil`.
- Added direct `W/S/A/D` + Arrow key fallback in `DevVehicleController.luau` when `VehicleSeat.ThrottleFloat`/`SteerFloat` lags right after switching seats.
- Hid `PickupEnterPrompt`, `PickupPassengerPrompt`, `TrailerHitchPrompt`, and `TrailerCargoPrompt` locally in `ShdPromptClient.luau` whenever `IsInVehicle == true`.
- Upgraded the seat UI to a **2x2 PUBG-style cabin grid** (`DRV`/`FR` front row, `RL`/`RR` rear row, `116x44` tap targets, front hood indicator, live `SEATS: X / 4` count) with explicit **`OCCUPIED`** muted-red non-clickable state when taken by another player.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), and `ALL_GUARDRAILS_PASS=True` across all 3 files. Live Studio 2-player playtest awaits user verification.

## [gemini] 2026-12-30 - Fix Vehicle Exit Stuck Bug (Disable Roof Collision & Guaranteed Exit Teleport) [DONE]
### Goal
1. Set `ColRoof` and fallback `CabRoof` `CanCollide = false` in `DevVehicleService.luau` so players never get trapped inside the top of the vehicle.
2. Upgrade `placeCharacterAtExitSide` to clear vehicle width (`±6.6`), check wall clearance across preferred side / opposite side / behind tailgate, ground cleanly via downward raycast, use `char:PivotTo`, and zero torso/HRP velocity.
3. Run `placeCharacterAtExitSide` on **all** exits (including Spacebar/Jump-out) inside the `Occupant` listener while keeping `DRIVER_COLLISION_GROUP` active until after teleport (guarding `SwitchSeat` via `switchingChars`).
4. Rebuild via `rojo sourcemap` + `rojo build` and run static Luau guardrails.

### Files
- `src/server/survival/DevVehicleService.luau`

### Result
- Set `ColRoof` and fallback `CabRoof` `CanCollide = false` so players never pinch against the cab ceiling.
- Upgraded `placeCharacterAtExitSide` to test preferred door (`±6.6` studs), opposite door, and behind-tailgate fallbacks via horizontal wall raycast, ground with downward raycast, use `char:PivotTo`, zero HRP/torso velocities, and trigger `GettingUp`.
- Unified exit teleport inside `sObj:GetPropertyChangedSignal("Occupant")` (guarded by `switchingChars` during `SwitchSeat`) so exiting via `[E]`, UI `ExitSeat`, `ExitVehicle`, or `Space` jump-out all teleport cleanly before restoring `"Default"` collision group (`0.15s` delay).
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), and `ALL_GUARDRAILS_PASS=True`. Live Studio `F5` retest awaits user verification.

## [gemini] 2026-12-30 - Lock Fixed Per-NPC Appearances (Remove Boot Randomization) [DONE]
### Goal
1. Replace `os.clock()`-seeded random hair/face/skin selection with fixed, character-appropriate appearance fields (`HairId`, `FaceId`, `SkinTone`) defined once per NPC in `ShelterStoreConfig.luau` (all 9 shopkeepers) and `HubPopulatorService.luau` (all 10 guards/referees).
2. Remove `pickFromPool` and `seed` randomness from `ShelterStoreService.luau` and `HubPopulatorService.luau`.
3. Rebuild via `rojo sourcemap` + `rojo build` and run static Luau guardrails.

### Files
- `src/shared/survival/ShelterStoreConfig.luau`
- `src/server/survival/ShelterStoreService.luau`
- `src/server/survival/HubPopulatorService.luau`

### Result
- Added fixed `SkinTone`, `HairId`, and `FaceId` to all 9 Shelter shopkeepers in `ShelterStoreConfig.luau` and all 10 guard/referee NPCs in `HubPopulatorService.luau` (matched to each character's role and name).
- Removed `pickFromPool` and `os.clock()` seeding in `ShelterStoreService.luau` and `HubPopulatorService.luau` so appearances stay identical across every server restart.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), and `ALL_GUARDRAILS_PASS=True` across all 3 files. Live Studio `F5` visual check awaits user verification.

## [gemini] 2026-12-30 - Upgrade Gate/Duel NPCs to R15 & Implement Duel Ring PvP, Scoreboard, TP Out, Win/Lose UI & NPC Announcer [DONE]
### Goal
1. Upgrade all gate guard, patrol, outlaw, and duel ring referee NPCs in `HubPopulatorService.luau` from blocky weld-parts to standard R15 (`CreateHumanoidModelFromDescriptionAsync` + fallback), reusing `ShelterStoreConfig` random free hair/face/skin tones, role-matched tactical outfit accents, looping idle animation `rbxassetid://109188277848034`, `InvulnerableNpc = true`, `CanQuery = false`, `MaxHealth = math.huge`, `Dead` disabled, and `AlignPosition`/`AlignOrientation` pinning.
2. Enable real PvP inside both duel rings (`SafeShelterSparringPit` and `SmugglerFightPit`) even inside Safe Shelter and between same-party members (`ZoneService`, `RigUtils`, `BountyCrimeService`, `Wounds`, `DuelClient`, `FreeFlowTargetClient`), while pausing Safe Shelter passive regen inside the ring and preventing Wanted Level crime penalties.
3. Implement duel match end logic in `HubPopulatorService.luau`: detect loser before permanent death (`IsDowned`, `IsMortallyDying`, `IsAgonyCurl`, `Vitality <= 12`, or `Health <= 15`), restore both fighters cleanly, track per-ring pair score (`X - X`), teleport loser immediately out to the ring entrance (`ExitCFrame`), show overhead NPC speech bubble announcing `"Pemenangnya adalah @<username> dengan skor <winner> - <loser>!"` + nearby `SurvivalToast`, and trigger `DuelEvent` `"DuelRingResult"`.
4. Render crisp `"YOU WIN"` / `"YOU LOSE"` result banner UI in `DuelClient/init.luau` (with score `X - X`, opponent `@nickname`, unlock Lock-On on match end).
5. Rebuild via `rojo sourcemap` + `rojo build` and run static Luau guardrails.

### Files
- `src/shared/RigUtils.luau`
- `src/server/survival/ZoneService.luau`
- `src/server/survival/BountyCrimeService.luau`
- `src/server/WeaponService/Wounds.luau`
- `src/server/survival/HubPopulatorService.luau`
- `src/client/survival/DuelClient/init.luau`
- `src/client/survival/FreeFlowTargetClient.luau`

### Result
- Upgraded all 10 `GUARD_SPECS` NPCs (gate guards, patrols, outlaws, `Instructor Hadi`, `Gora`) in `HubPopulatorService.luau` to standard R15 with random verified hair/face/skin, role tactical vest/belt/patch (plus referee shoulder stripes), looping idle animation `rbxassetid://109188277848034`, `InvulnerableNpc = true`, `CanQuery = false`, `MaxHealth = math.huge`, `Dead` disabled, and `AlignPosition`/`AlignOrientation` pinning. Nudged `Instructor Hadi` clear of the Sparring Pit exit doorway.
- Enabled full PvP inside both duel rings (even inside `SafeShelter` and between same-party members) across `ZoneService.luau`, `RigUtils.luau`, `BountyCrimeService.luau` (no Wanted Level), `Wounds.luau`, `DuelClient/init.luau`, and `FreeFlowTargetClient.luau`; paused Safe Shelter passive regen inside the ring.
- Added duel ring Heartbeat loop in `HubPopulatorService.luau`: updates `InDuelRingId`, catches defeat before death/bleedout, tracks per-ring pair score (`X - X`), restores both fighters (`ActiveWalk`, `ResetCharacterHealth`, stamina `100`), immediately teleports loser out to `ExitCFrame`, displays referee overhead speech bubble `"Pemenangnya adalah @<username> dengan skor X - X!"` + nearby `SurvivalToast`, and fires `DuelEvent` `"DuelRingResult"`.
- Added crisp `"YOU WIN"` / `"YOU LOSE"` result banner UI in `DuelClient/init.luau` with score, opponent `@nickname`, and automatic Lock-On release.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), and `ALL_GUARDRAILS_PASS=True` across all 7 files. Live Studio 2-player playtest awaits user verification.

## [gemini] 2026-12-30 - Fix ZoneService.IsPvpAllowed Nil Crash from DevVehicleService [DONE]
### Goal
1. Guard `ZoneService.IsPvpAllowed` against nil `attackerChar`/`victimChar` before calling `:GetAttribute(...)`.
2. Fix `DevVehicleService.processVehicleImpact` calling `ZoneService.IsPvpAllowed(targetPlayer)` (wrong arity & type) to pass `(driverChar, targetModel)`.
3. Exclude all occupants in `entry.Seats` inside `DevVehicleService.processVehicleImpact` and the server Heartbeat sweep so 4-seater passengers are never hit by their own vehicle.
4. Rebuild via `rojo sourcemap` + `rojo build` and run static Luau guardrails.

### Files
- `src/server/survival/ZoneService.luau`
- `src/server/survival/DevVehicleService.luau`

### Result
- Added nil check for `attackerChar` and `victimChar` at the top of `ZoneService.IsPvpAllowed`.
- Updated `DevVehicleService.processVehicleImpact` to pass `(driverChar, targetModel)` (derived from `entry.Seat.Occupant.Parent`, falling back to `entry.Owner.Character`, failing safe to `false` if no attacker `Model` exists).
- Updated both `processVehicleImpact` and the Heartbeat sweep exclude list in `DevVehicleService.luau` to iterate `entry.Seats` instead of checking only the old `PassengerSeat` child name.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), and `ALL_GUARDRAILS_PASS=True` across both files. Live Studio `F5` retest awaits user verification.

## [gemini] 2026-12-30 - Squad Far Profile Marker + Red Downed Highlight, Pause Carry/Revive Bleed, Downed Control Layer & Carrier FootIK Filter [DONE]
### Goal
1. Update `src/client/survival/PartyHudClient.luau`: show a clean compact **circular avatar portrait + HP bar** for squadmates farther than `45` studs, and highlight downed squadmates in **RED** (marker stroke/bar + pulsing red `Highlight` on their character model).
2. Update `src/server/LimbHealthService/init.luau`: pause downed bleedout HP drain completely (`continue`) while `SurvivalBeingCarriedBy` or `SurvivalBeingTreatedBy` is active.
3. Update `src/client/survival/DownedActionWheelClient.luau`: publish `ShdDownedMenuOpen = mobileWheel.Root.Visible or desktopWheel.Root.Visible` (previously missed PC `desktopWheel`), and guard conflicting controls (`F` flashlight, `Shift`/`Ctrl`/`2xWASD` dodge, `Z`/`X` stance) in `ShoulderLightClient.luau`, `QuickDodgeClient.luau`, `src/client/init.client.luau`, and `src/shared/AlsController/init.luau`.
4. Update `src/shared/ProceduralFootIK/init.luau` and `src/shared/ProceduralFootIK/TerrainFootIK.luau`: dynamically exclude any dragged/carried character (`SurvivalBeingCarriedBy ~= ""` when `SurvivalIsCarrying == true`) from the carrier's Foot IK `RayParams`.
5. Verify with `rojo sourcemap`, `rojo build`, and static Luau guardrails.

### Files
- `src/client/survival/PartyHudClient.luau`
- `src/server/LimbHealthService/init.luau`
- `src/client/survival/DownedActionWheelClient.luau`
- `src/client/survival/ShoulderLightClient.luau`
- `src/client/survival/QuickDodgeClient.luau`
- `src/client/init.client.luau`
- `src/shared/AlsController/init.luau`
- `src/shared/ProceduralFootIK/init.luau`
- `src/shared/ProceduralFootIK/TerrainFootIK.luau`

### Result
- Added far-distance circular avatar profile + HP bar marker (`> 45 studs`) and red downed body `Highlight` (`AlwaysOnTop`) + red strokes/bars in `PartyHudClient.luau` (cleaned up on revive/remove).
- Paused bleedout HP drain completely during active drag/carry (`SurvivalBeingCarriedBy`) or active revive (`SurvivalBeingTreatedBy`) in `LimbHealthService/init.luau`.
- Fixed `DownedActionWheelClient.luau` so `ShdDownedMenuOpen` covers both PC `desktopWheel` and Mobile `mobileWheel`, and gated conflicting `F`/`Shift`/`Ctrl`/`2xWASD`/`Z`/`X` actions in `ShoulderLightClient.luau`, `QuickDodgeClient.luau`, `src/client/init.client.luau`, and `src/shared/AlsController/init.luau`.
- Added throttled (`0.25s`) carry exclude filtering in `ProceduralFootIK/init.luau` and `TerrainFootIK.luau` (checking `Players`, `SurvivalCarryingTarget`, and top-level `Workspace` models without full descendant scans) so carrier feet never step onto the dragged body.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), and `ALL_GUARDRAILS_PASS=True` across all 9 files. Live Studio 2-player playtest awaits user verification.

## [gemini] 2026-12-30 - Vehicle Overhaul: Layered Controls, 4-Seater + Seat Switch UI, Drive-By Shooting, Access Modes & All-Client Wheel/Suspension Sync [DONE]
### Goal
1. Expand `src/shared/survival/VehicleConfig.luau` with 4-seater `SeatDefs` (`DRV`, `FR`, `RL`, `RR`), `AccessModes` (`All`, `Party`, `Friends`), `VehicleSeatAction` remote, and `AccessMode`/`SteerAngleRad` attributes.
2. Upgrade `src/server/survival/DevVehicleService.luau` to spawn all 4 seats (`DriverSeat`, `PassengerSeat_FR/RL/RR`), add a right-side `PickupPassengerPrompt`, enforce `All`/`Party`/`Friends` access server-side (using `PartyService` + cached `IsFriendsWith`), handle `VehicleSeatAction` (`SwitchSeat`, `SetAccessMode`, `ExitSeat`, `SteerSync`), and cleanly reset seated passenger/driver collision groups & mass.
3. Upgrade `src/client/survival/DevVehicleController.luau`:
   - Track **all** vehicles in `allRigs` (not just the owner's) and run a per-client ground-raycast wheel/suspension/spin/steer visual solver + replicated `VehicleSteerAngleRad` so **no other player ever sees a floating or frozen vehicle**.
   - Publish layered attributes `IsInVehicle`, `IsDrivingVehicle`, `IsVehiclePassenger`, `VehicleSeatIndex` on `LocalPlayer` and `Character`.
   - Add clickable **4-seat switcher UI** (`DRV`, `FR`, `RL`, `RR`), `[C]` next-seat hotkey, and owner **`ACCESS: ALL / PARTY / FRIENDS`** toggle button (shifted cleanly above the weapon strip for passengers so drive-by shooting stays unobstructed).
4. Gate on-foot controls while `IsInVehicle == true` in `QuickDodgeClient.luau` (`Shift`/`Ctrl`/`2x WASD`), `ShoulderLightClient.luau` (`F`), `src/client/init.client.luau` (`Z`/`X`), and `src/shared/AlsController/init.luau` (`Z`/`X`/`LeftShift`), while leaving Passenger drive-by guns (`1-6`, `LMB`, `RMB`, `R`) enabled.
5. Verify with `rojo sourcemap`, `rojo build`, and static Luau guardrails.

### Files
- `src/shared/survival/VehicleConfig.luau`
- `src/server/survival/DevVehicleService.luau`
- `src/client/survival/DevVehicleController.luau`
- `src/client/survival/QuickDodgeClient.luau`
- `src/client/survival/ShoulderLightClient.luau`
- `src/client/init.client.luau`
- `src/shared/AlsController/init.luau`

### Result
- Added 4-seater `SeatDefs` (`DRV`, `FR`, `RL`, `RR`), `AccessModes` (`All`/`Party`/`Friends`), `VehicleSeatAction` remote, and `AccessMode`/`SteerAngleRad` attributes in `VehicleConfig.luau`.
- Upgraded `DevVehicleService.luau` with 4 real seats, right-side `PickupPassengerPrompt`, server-authoritative `All`/`Party`/`Friends` access control (`PartyService` + cached `IsFriendsWith`), `SwitchSeat`/`SetAccessMode`/`ExitSeat`/`SteerSync` remote handlers, per-side exit placement, and clean occupant mass/collision cleanup.
- Upgraded `DevVehicleController.luau`: replaced single-rig owner-only filter with `allRigs` + `stepObserverWheelVisuals` (every client raycasts and spins/steers every vehicle's wheels + steering wheel from replicated `VehicleSteerAngleRad`, eliminating floating/frozen vehicles for other players); published `IsInVehicle`/`IsDrivingVehicle`/`IsVehiclePassenger`/`VehicleSeatIndex`; added clickable 4-seat switcher UI + `[C]` next-seat hotkey + owner `ACCESS` toggle; preserved weapon strip & `[R]` reload for Passenger drive-by shooting (HUD shifted above weapon strip).
- Gated Sprint/Dodge (`QuickDodgeClient.luau`), Flashlight (`ShoulderLightClient.luau`), and Crouch/Prone (`init.client.luau`, `AlsController/init.luau`) behind `IsInVehicle`/`IsDrivingVehicle`/`SeatPart ~= nil`.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), and `ALL_GUARDRAILS_PASS=True` across all 7 files. Live Studio 2-player playtest awaits user verification.

## [gemini] 2026-12-30 - Make Shelter Shopkeeper NPCs Completely Unhittable & Invulnerable [DONE]
### Goal
1. Mark all Safe Shelter shopkeeper NPCs in `src/server/survival/ShelterStoreService.luau` with `InvulnerableNpc = true`, `CanQuery = false` (so bullets/melee raycasts/Focus Scan pass straight through), `BreakJointsOnDeath = false`, and `Dead` state disabled.
2. Guard all central combat/damage chokepoints against `InvulnerableNpc == true` / `ShelterNpcShopId ~= nil`:
   - `ZoneService.IsPvpAllowed` (covers `PistolService`, `MeleeService`, `DuelCombatService`, `DownedInteractionService`)
   - `LimbHealthService.ApplyLimbDamage`
   - `DevVehicleService` (`processVehicleImpact`, prevents ram/ragdoll/launch)
   - `WeaponService/CombatHandlers` & `WeaponService/SkillHandlers`
   - `ThrowableService` (`hurt`)
3. Verify with `rojo sourcemap`, `rojo build`, and static Luau guardrails.

### Files
- `src/server/survival/ShelterStoreService.luau`
- `src/server/survival/ZoneService.luau`
- `src/server/LimbHealthService/init.luau`
- `src/server/survival/DevVehicleService.luau`
- `src/server/WeaponService/CombatHandlers.luau`
- `src/server/WeaponService/SkillHandlers.luau`
- `src/server/survival/ThrowableService.luau`

### Result
- Marked all 9 Shelter shopkeeper NPCs `InvulnerableNpc = true`, `CanQuery = false`, `MaxHealth = math.huge`, `Health = math.huge`, `BreakJointsOnDeath = false`, and `Dead` state disabled.
- Added `InvulnerableNpc` / `ShelterNpcShopId` early-return guards in `ZoneService.IsPvpAllowed`, `LimbHealthService.ApplyLimbDamage`, `DevVehicleService.processVehicleImpact`, `WeaponService/CombatHandlers` (both damage & delayed impact), `WeaponService/SkillHandlers`, and `ThrowableService.hurt`.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), and `ALL_GUARDRAILS_PASS=True` across all 7 files. Live Studio `F5` hit/shoot/ram immunity test awaits user verification.

## [gemini] 2026-12-30 - Upgrade Shelter NPCs to Standard R15 (Random Hair/Face, Role Outfit, Idle Anim) & Single-Specialty Buy/Sell Stores [DONE]
### Goal
1. Upgrade `src/server/survival/ShelterStoreService.luau` to spawn standard **R15** NPCs (`CreateHumanoidModelFromDescriptionAsync` with fallback) featuring randomized verified free Roblox faces & hair, role-matched outfits/colors, a looping R15 idle animation (`rbxassetid://109188277848034`), and non-anchored `AlignPosition`/`AlignOrientation` pinning.
2. Add `MedicalService.TryConsumeItem(player, itemId, amount): boolean` in `src/server/survival/MedicalService.luau` so medical vendors can safely buy back spare Bandages, Splints, and Medkits from players.
3. Convert `src/shared/survival/ShelterStoreConfig.luau` and `src/client/ShelterStoreClient.client.luau` from a 6-tab bar per NPC into **1 dedicated specialty store per NPC** (`StoreSectionTitle`, single-view grid, no multi-category tabs) stocking role-specific items + crafting materials AND role-specific **player sell-to-NPC buyback** items (`IsSellItem`, `SellPriceGold`).
4. Verify with `rojo sourcemap`, `rojo build`, stock ID integrity check, and static Luau guardrails.

### Files
- `src/server/survival/MedicalService.luau`
- `src/shared/survival/ShelterStoreConfig.luau`
- `src/server/survival/ShelterStoreService.luau`
- `src/client/ShelterStoreClient.client.luau`

### Result
- Upgraded all 9 Safe Shelter shopkeeper NPCs in `ShelterStoreService.luau` to standard **R15** (`CreateHumanoidModelFromDescriptionAsync` -> `CreateHumanoidModelFromDescription` -> blockout fallback), randomized across verified free Roblox hairs (`7`), faces (`6`), and skin tones (`5`), dressed with role-matched colors & chest accents (`Medic` red cross, `Smith` leather apron, `Ordnance` blast vest, `Quartermaster`/`Armory`/`Warden` tac rig, `Broker` belt/tag), and playing looping R15 idle animation `rbxassetid://109188277848034` (pinned via `AlignPosition`/`AlignOrientation`, never anchoring `HRP`).
- Added `MedicalService.TryConsumeItem(player, itemId, amount): boolean` for safe medical buybacks (`SellBandages`, `SellSplints`, `SellMedkit`).
- Converted all 9 stores (`40` items total, `75` NPC stock refs, `0` missing IDs) to **single-specialty views** with zero multi-category tab bars (`StoreSectionTitle` header + `BUY & SELL` badge): each vendor sells matching tools + crafting materials and buys back matching player items (emerald `SELL` buttons).
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), `MISSING=`, and `ALL_GUARDRAILS_PASS=True` across all 4 files (`ShelterStoreClient.client.luau` raw `paren=-2` is solely from pre-existing `-- 1)`/`-- 2)` header comments). Live Studio `F5` playtest awaits user verification.

## [gemini] 2026-12-30 - Expand NPC Store Variety (31 Real Items, 6 Categories & Unique Per-Vendor Stock) [DONE]
### Goal
1. Expand `src/shared/survival/ShelterStoreConfig.luau` from 13 identical items / 5 categories to **31 real items / 6 categories** (adding `WEAPONS` plus ammo crates, hunt kits, individual medical packs, Stage 1/2 refined materials, and city scrap selling), and assign each of the 9 Safe Shelter NPCs a distinct curated `StockIds` roster.
2. Implement server-authoritative purchase handlers in `src/server/survival/ShelterStoreService.luau` for all new items (validating vendor stock ownership, preventing duplicate weapon purchases, and returning `OwnedWeapons` in `OpenDialogue`/`PurchaseResult`).
3. Update `src/client/ShelterStoreClient.client.luau` to display only the active NPC's curated `StockIds`, hide empty category tabs for that vendor, and show `OWNED` badges on already-owned weapons.
4. Verify with `rojo sourcemap`, `rojo build`, and static Luau guardrails.

### Files
- `src/shared/survival/ShelterStoreConfig.luau`
- `src/server/survival/ShelterStoreService.luau`
- `src/client/ShelterStoreClient.client.luau`

### Result
- Expanded `ShelterStoreConfig.luau` to **31 real working items across 6 categories** (`ALL`, `WEAPONS`, `AMMO`, `GADGET`, `MEDICAL`, `MARKET`) and gave all 9 NPCs curated role-specific `StockIds` (`72` total refs, `0` missing IDs).
- Implemented full server handlers in `ShelterStoreService.luau` (5 unlockable weapons with duplicate guard, `.50 BMG` & bulk ammo crates, hunter/breacher kits, bandage/splint/medkit/trauma packs, powder/resin/molten alloy/weapon blank packs, `SellCityScrap`), enforced per-NPC `StockIds` server-side, and sent `OwnedWeapons` in `OpenDialogue`/`PurchaseResult`.
- Updated `ShelterStoreClient.client.luau` to filter by active NPC `StockIds`, hide empty category tabs per vendor, and display emerald `OWNED` buttons for already-owned weapons.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), `MISSING=0`, and `ALL_GUARDRAILS_PASS=True` (`ShelterStoreClient.client.luau` raw `paren=-2` is solely from pre-existing `-- 1)`/`-- 2)` header comments). Live Studio `F5` playtest awaits user verification.

## [gemini] 2026-12-30 - Boost UI Text Readability (Fix Tab Menu Holo Canvas Shrink & Raise Sub-12px Fonts) [DONE]
### Goal
1. Fix the root cause of unreadable `[Tab]` menu text in `src/client/ui/limb/ShdTerminalHolo.luau` (`CANVAS_HEIGHT 900 -> 660`, expanded screen area `0.34..0.96 x 0.105..0.95`, gentler `-8 deg` yaw) and set `ContentScale = 1.0` in `LimbHudPcLayout.luau` and `LimbHudMobileLayout.luau` (~60% larger crisp rendered text on 720p).
2. Raise sub-12px `TextSize` values across `[Tab]` menu (`LimbHUD.luau`, `LimbHudPcLayout.luau`, `LimbHudMobileLayout.luau`, `ShdMasteryWeb.luau`) and core HUDs (`ShdWaistHudClient.luau`, `MissionTracker.client.luau`, `ShdWeaponStripPcLayout.luau`, `ShdWeaponStripClient.luau`, `ShdTacticalMapClient.luau`).
3. Fix the double-encoded UTF-8 symbols (`Â°`, `Â·`, `â–²`, `â-†`) noticed in `ShdTacticalMapClient.luau`.
4. Verify with `rojo sourcemap`, `rojo build`, and static Luau guardrails.

### Files
- `src/client/ui/limb/ShdTerminalHolo.luau`
- `src/client/ui/limb/LimbHudPcLayout.luau`
- `src/client/ui/limb/LimbHudMobileLayout.luau`
- `src/client/ui/limb/ShdMasteryWeb.luau`
- `src/client/LimbHUD.luau`
- `src/client/ui/ShdWaistHudClient.luau`
- `src/client/MissionTracker.client.luau`
- `src/client/ui/weapons/ShdWeaponStripPcLayout.luau`
- `src/client/ui/ShdWeaponStripClient.luau`
- `src/client/ui/ShdTacticalMapClient.luau`

### Result
- Fixed the triple-shrink killing `[Tab]` menu readability: `ShdTerminalHolo.luau` (`CANVAS_HEIGHT 900 -> 660`, bounds `0.34..0.96 x 0.105..0.95`, yaw `-12 -> -8 deg`), `LimbHudPcLayout.luau` (`ContentScale 0.9 -> 1.0`, raised nav/sidebar sizes), and `LimbHudMobileLayout.luau` (`ContentScale 0.92 -> 1.0`, raised tab labels). Effective `[Tab]` font scale on 720p jumped from `~0.57x` to `~0.92x` (+61%).
- Raised all sub-12px `TextSize` values across `LimbHUD.luau` (12 labels -> `12-13px`), `ShdMasteryWeb.luau` (3 -> `12-13px`), `ShdWaistHudClient.luau` (keybinds `10-11 -> 11-13px`, panel widened to `220x366`), `MissionTracker.client.luau` (6 -> `12-13px`), `ShdWeaponStripPcLayout.luau` (`8-10 -> 9-11px`), `ShdWeaponStripClient.luau` (`7-10 -> 9-12px`), and `ShdTacticalMapClient.luau` (20 -> `10-13px`, plus replaced corrupted UTF-8 mojibake with `\u{00B0}`, `\u{00B7}`, `\u{25B2}`, `\u{25C6}`).
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), and `ALL_GUARDRAILS_PASS=True` across all 10 files. Live Studio `F5` visual check awaits user verification. Note: `WorkbenchClient.luau` (9 small labels), `TutorialHud.client.luau` (7), and `ShdWeaponStripMobileLayout.luau` (13) can be bumped next if needed.

## [gemini] 2026-12-30 - Replace Observer Stick-Figure Billboard with Fixed 3D Skeleton Loading UI Hologram [DONE]
### Goal
1. Replace the camera-facing `BillboardGui` stick-figure `"BODY SCAN"` display in `src/client/ui/TerminalScanObserverClient.luau` with a fixed world-space 3D hologram `Part` + double-sided `SurfaceGui` (`Front` facing the player opening the menu, `Back` translucent glass view for observers in front of them) anchored relative to the player's `HumanoidRootPart` (never rotating toward the viewer's camera).
2. Build an authentic **skeleton loading UI** layout (top tab bar pills, left card thumbnail + text lines, right grid placeholder blocks, bottom progress track) with a smooth sweeping `UIGradient` shimmer animation and zero stick-figure lines or placeholder jargon.
3. Verify with `rojo sourcemap`, `rojo build`, and static Luau guardrails.

### Files
- `src/client/ui/TerminalScanObserverClient.luau`

### Result
- Replaced `BillboardGui` stick-figure `"BODY SCAN"` (`LIMB MAP / LINK ACTIVE`) with a fixed world-space double-sided 3D hologram (`ShdClientTerminalHolos`, `PANEL_OFFSET_LOCAL = (0, 0.92, -2.95)`, tilted `+10 deg` upward toward the menu-opening player, zero camera billboarding, zero welds on character rig).
- Built an authentic shimmering skeleton loading UI (`UIGradient.Offset` sweep across tab pills, left profile/item card, 2x2 module cards, and bottom loading track) rendered on both `Front` and translucent `Back` `SurfaceGui` faces.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), and `ALL_GUARDRAILS_PASS=True`. Live Studio 2-player / observer visual test awaits user verification.

## [gemini] 2026-12-30 - Tune 3D NPC Dialogue Size to Goldilocks Sweet Spot [DONE]
### Goal
1. Trim the oversized `ShdNpcShoulderDialogue3D` height and vertical empty gap in `src/client/ShelterStoreClient.client.luau` (`DIALOG_CANVAS 560x232`, `planeH 0.40..0.48 * halfH` PC / `0.48..0.58 * halfH` Mobile, `localX` offset beside the NPC shoulder clear of the nameplate).
2. Verify with `rojo sourcemap`, `rojo build`, and static Luau guardrails.

### Files
- `src/client/ShelterStoreClient.client.luau`

### Result
- Tuned `ShdNpcShoulderDialogue3D` in `ShelterStoreClient.client.luau` to a compact readable middle ground: `DIALOG_CANVAS 560x232` (`BaseSizeStuds 2.7x1.12`), `dlgQuote` height `96` (`TextSize 21`, `LineHeight 1.2`), button row `50px`, `planeH` `0.40..0.48 * halfH` (PC) / `0.46..0.56 * halfH` (Mobile), max width `0.92 * halfW`, and shifted `localX` right (`+ planeW * 0.68`) clear of the NPC nameplate.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), and static guardrails (`ALL_GUARDRAILS_PASS=True`; raw `paren=-2` is solely from pre-existing `-- 1)`/`-- 2)` comments). Live Studio `F5` check awaits user verification.

## [gemini] 2026-12-30 - Fix NPC OPEN STORE Click Blocking (Hide ShdPrompt While Store/Dialogue Open & SurfaceGui Input Hardening) [DONE]
### Goal
1. Fix `src/client/ui/ShdPromptClient.luau`: hide active `ShdPrompt` `BillboardGui` (`gui.Enabled = false`, `card.Active = false`) whenever `localPlayer:GetAttribute("ShdStoreOpen") == true` so its `AlwaysOnTop = true` clickable `TextButton` can never intercept mouse clicks over `ShdNpcShoulderDialogue3D` or `ShdQuartermasterStore3D`.
2. Fix `src/client/ShelterStoreClient.client.luau`:
   - Publish `ShdStoreOpen` (`true`/`false`) on `LocalPlayer` and locally disable the active NPC's `ShelterNpcTalkPrompt` while `mode ~= "Closed"` (re-enabling cleanly in `closeAll()` / NPC swap).
   - Set explicit `Active = true` / `ZIndex` layering on `dlgCard`, `dlgBtnRow` buttons, `storeShell`, and `closeStoreBtn`.
   - Connect `MouseButton1Click` alongside `Activated` with a small debounce on dialogue/store buttons, prevent redundant `OpenDialogue` from closing an open `Store`, and add `[1]`/`[Enter]` shortcut to open the Store from Dialogue.
3. Verify with `rojo sourcemap`, `rojo build`, and static Luau guardrails.

### Files
- `src/client/ui/ShdPromptClient.luau`
- `src/client/ShelterStoreClient.client.luau`

### Result
- Updated `src/client/ui/ShdPromptClient.luau` to hide & deactivate active `ShdPrompt` `BillboardGui`s whenever `localPlayer:GetAttribute("ShdStoreOpen") == true` (disconnecting cleanly on `PromptHidden`).
- Updated `src/client/ShelterStoreClient.client.luau`: published `ShdStoreOpen` (`true`/`false`), disabled active `ShelterNpcTalkPrompt` locally while Dialogue/Store is open (re-enabled in `closeAll()`), set explicit `Active = true` & `ZIndex` hierarchy on dialogue/store frames & buttons, wired `Activated` + `MouseButton1Click` with `0.18s` debounce via `bindHoloButton`, guarded `openDialogueForShop` against resetting an already-open `Store`, and added `[1]`/`[Enter]` shortcut in Dialogue.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), and static guardrails (`ALL_GUARDRAILS_PASS=True`; `ShelterStoreClient.client.luau` raw `paren=-2` is solely from pre-existing `-- 1)`/`-- 2)` header comments). Live Studio `F5` playtest awaits user verification.

## [gemini] 2026-12-30 - Reset All DataStore Saves (v4 Scope + SCHEMA_VERSION 3) [DONE]
### Goal
1. Bump `STUDIO_SCOPE`, `LIVE_SCOPE`, and `MOCK_SCOPE` in `src/server/survival/PlayerProfileService.luau` from `v3` to `v4` (`Studio_v4`, `Live_v4`, `Mock_v4`) so all player saves start completely fresh (and `SurvivalIsFirstJoin` triggers cleanly).
2. Upgrade `SCHEMA_VERSION` from `2` to `3`.
3. Verify with `rojo sourcemap`, `rojo build`, and static Luau guardrails.

### Files
- `src/server/survival/PlayerProfileService.luau`

### Result
- Bumped `PlayerProfileService.luau` `STUDIO_SCOPE -> "Studio_v4"`, `LIVE_SCOPE -> "Live_v4"`, `MOCK_SCOPE -> "Mock_v4"`, and `SCHEMA_VERSION -> 3` (all other modules share this single profile DataStore; `PartyService` only uses ephemeral `MemoryStoreHashMap`).
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), and `ALL_GUARDRAILS_PASS=True`. Live Studio `F5` fresh-join test awaits user verification.

## [gemini] 2026-12-30 - Hide OPEN TUTORIAL Button Once Tutorial Is Completed [DONE]
### Goal
1. Hide `SafeShelterTutorialBtn` (`OPEN TUTORIAL`) in `src/client/TutorialHud.client.luau` whenever `currentState.TutorialCompleted == true`.
2. Update the `DismissWelcome` toast message in `src/server/survival/TutorialService.luau` so it no longer tells players to click `OPEN TUTORIAL` after dismissing it.
3. Verify with `rojo sourcemap`, `rojo build`, and static Luau guardrails.

### Files
- `src/client/TutorialHud.client.luau`
- `src/server/survival/TutorialService.luau`

### Result
- Updated `src/client/TutorialHud.client.luau` so `replayBtn.Visible` checks `not (currentState.TutorialCompleted or localPlayer:GetAttribute("SurvivalTutorialCompleted") == true)` and reacts to `SurvivalTutorialCompleted` changes.
- Updated `DismissWelcome` toast in `src/server/survival/TutorialService.luau` so it no longer directs players to click `OPEN TUTORIAL`.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), and `ALL_GUARDRAILS_PASS=True`. Live Studio `F5` playtest awaits user verification.

## [gemini] 2026-12-30 - Enlarge 3D NPC Dialogue UI & Add Per-Stage Map Unlock to Dev Console [DONE]
### Goal
1. Enlarge and sharpen the 3D AR NPC dialogue panel in `src/client/ShelterStoreClient.client.luau` (`DIALOG_CANVAS 560x290`, larger readable typography & buttons, `planeH` ~`56%-76%` of `halfH` with zoom-out floor `0.85`, narrow-screen width clamp, and lifted offset clear of the `[E]` ProximityPrompt).
2. Add `MissionService.DevSetUnlockedRing(player, targetRing)` in `src/server/survival/MissionService.luau` to cleanly set `UnlockedRings` (`0..3`), sync `CompletedMissions`/`ActiveMissionId`, push unlock banner/attribute (`SurvivalUnlockedRings`), and persist via `notifyChanged`.
3. Wire `SetUnlockedMapRing` command in `src/server/survival/SurvivalBootstrap.luau` under the existing `DevAccessConfig.IsAuthorizedUserId` guard.
4. Add a `MAP` tab to `src/client/ui/DevToolsConsoleClient.luau` with live-synced per-stage unlock controls (`Ring 1`, `Ring 2`, `Ring 3`, `Unlock All`, `Reset Locks`).
5. Verify with `rojo sourcemap`, `rojo build`, and static Luau guardrails.

### Files
- `src/client/ShelterStoreClient.client.luau`
- `src/server/survival/MissionService.luau`
- `src/server/survival/SurvivalBootstrap.luau`
- `src/client/ui/DevToolsConsoleClient.luau`

### Result
- Enlarged `ShdNpcShoulderDialogue3D` in `ShelterStoreClient.client.luau`: `DIALOG_CANVAS 440x224 -> 560x290`, `BaseSizeStuds 2.2x1.12 -> 3.1x1.6`, header `13 -> 16`, quote `17 -> 23` (`LineHeight = 1.25`), button row height `48 -> 58` (`TextSize 14 -> 17`), `planeH` `0.56..0.74` (PC) / `0.62..0.80` (Mobile) of `halfH` with zoom-out floor `0.85`, narrow-screen width clamp, and lifted offset clear of `[E]` ProximityPrompt.
- Added `MissionService.DevSetUnlockedRing(player, targetRing)` (`0..3`), keeping `CompletedMissions`, `ActiveMissionId`, `SurvivalUnlockedRings`, unlock banner, and profile persistence in sync.
- Added `SetUnlockedMapRing` dev command in `SurvivalBootstrap.luau` (protected by `DevAccessConfig.IsAuthorizedUserId`).
- Added `MAP` tab in `DevToolsConsoleClient.luau` with `Ring 1: Perimeter`, `Ring 2: Lawless Frontier`, `Ring 3: Ground Zero + Finale`, and `Reset Map Locks` plus live `R1/R2/R3: OPEN` state synced from `SurvivalUnlockedRings`.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), and static guardrails (`ALL_CODE_PARENS_BALANCED=True`; pre-existing `-- 1)`/`-- 2)` header comments in `ShelterStoreClient.client.luau` account for raw count `-2`). Live Studio `F5` playtest awaits user verification.

## [gemini] 2026-12-30 - Fix Tutorial Spotlight Misalignment, PC Weapon Strip Target, Armor Tab Pointer & Combat Scrim [DONE]
### Goal
1. Fix `TutorialConfig.luau` `Stage5_CombatDuel` targeting mobile-only `ShdWeaponStripMobileHUD` on PC (causing the floating fallback box above `CLEAVER / 1 / 2`) by targeting PC `ShdWeaponSelectorGui` -> `FixedWeaponStrip` with Mobile fallback `ShdWeaponStripMobileHUD` -> `FixedWeaponStrip` (and fix fallback coordinates).
2. Fix `TutorialConfig.luau` `TerminalTabGuides.Body.DirectUiTargetName` (`ArmorBodyPane` -> `ArmorLoadoutPane`, matching `LimbHUD.luau:792`) and explicitly set `Stage7_ReadyDeploy.SpotlightElementName = "MinimapContainer"`.
3. Fix `TutorialHud.client.luau` coordinate math in both `resolveSpotlightRectForParams` (`targetObj.AbsolutePosition - spotlightLayer.AbsolutePosition`) and `updateDirectUiPointer` (`pos - hostGui.AbsolutePosition`) so highlights align 1:1 regardless of `IgnoreGuiInset` / `ScreenInsets` / topbar height, initialize spotlight rect immediately on open (avoiding 1-frame jump), drop the 52% screen-dimming scrim on `Stage5_CombatDuel` once a weapon is equipped, and clean leftover Indonesian strings.
4. Verify with `rojo sourcemap`, `rojo build`, and static Luau guardrails.

### Files
- `src/shared/survival/TutorialConfig.luau`
- `src/client/TutorialHud.client.luau`

### Result
- Fixed `TutorialConfig.luau`: `Stage5_CombatDuel` now targets PC `ShdWeaponSelectorGui` -> `FixedWeaponStrip` with Mobile alt `ShdWeaponStripMobileHUD` -> `FixedWeaponStrip` (fallback `0.50, 0.94`, `260x56`); fixed `TerminalTabGuides.Body.DirectUiTargetName` (`ArmorBodyPane` -> `ArmorLoadoutPane`); explicitly set `Stage7_ReadyDeploy.SpotlightElementName = "MinimapContainer"`.
- Fixed `TutorialHud.client.luau`: converted `AbsolutePosition` into target container coordinates via subtraction (`targetObj.AbsolutePosition - spotlightLayer.AbsolutePosition` and `pos - hostGui.AbsolutePosition`) and removed unused `GuiService` import; initialized `applySpotlightLayout` immediately in `renderTutorialHud` to prevent 1-frame jump; hid full-screen scrim on `Stage5_CombatDuel` once a weapon is equipped (switching tag to `"SWITCH WEAPON [1-3]"` and reacting to `Tool` equip/unequip); translated 2 stray Indonesian labels (`"Visit the Medical Station"`, `"ARRIVED! (%dm)"`).
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), and static guardrails (`ALL_GUARDRAILS_PASS=True`). Live Studio `F5` playtest awaits user verification (no Studio instance was connected to MCP).

## [gemini] 2026-12-30 - Fix Stumble/Ragdoll Physics Explosion (Exclude ShoulderLampArm, Clamp Beta AngularStrength <= 1.0, Damp Root) [DONE]
### Goal
1. Exclude non-R15 cosmetic `AnimationConstraint` hierarchies (specifically `SHDShoulderLampArm_Root/Elbow/Head` under `UpperTorso.ArmLower/ArmUpper/LampHead`) from both `RigAndJoints.luau:_registerConstraint` and `SoftLimitRig.luau:collect` so shoulder lamp parts are never turned non-kinematic (`MaxForce = 0`) or `CanCollide = true` inside `UpperTorso` during `Stumble` / `FullRagdoll`.
2. Clamp Beta `AnimationConstraint` `AngularStrength` and `AngularDamping` to `<= 1.0` inside `RigAndJoints.luau:_writeConstraintTuning` for non-kinematic joints so legacy `SoftLimit` multipliers (`1.8x`) never push `LowerLimbs.AngularStrength` past the 60 Hz stability ceiling (`1.325 > 1.0`) during `Stumble`.
3. Tune `SoftLimitRig.luau` `rootAc` non-kinematic damping (`MaxTorque = 600`, Beta `AngularStrength = 0.9`, `AngularDamping = 1.0`) so `HumanoidRootPart` tracks `LowerTorso` cleanly without phantom HRP spinning (`hrpAV = 21.7 rad/s -> 0.00 rad/s`) while the ragdoll body is resting on the floor.
4. Verify live in Roblox Studio Play mode (both `LocalPlayer` with shoulder lamp intact and `Mr_MirAcle72 (NPC)` in `Stumble` + `FullRagdoll`) plus `rojo sourcemap`, `rojo build`, and static Luau guardrails.

### Files
- `src/shared/ActiveRagdollController/RigAndJoints.luau`, `RecoveryAndSim.luau`
- `src/shared/ActiveRagdollController/SoftLimitRig.luau`

### Result
- Excluded non-direct-child cosmetic sub-parts (`limbPart.Parent ~= self.Character`) from `RigAndJoints.luau:_registerConstraint` and `SoftLimitRig.luau:collect` (cutting collected SoftLimit joints from `17` with 3 `SHDShoulderLampArm_*` joints down to exact `14` R15 joints, keeping `LampHead.CanCollide = false`).
- Clamped Beta `AngularStrength`, `AngularDamping`, `LinearStrength`, and `LinearDamping` to `<= 1.0` on active non-kinematic joints in `RigAndJoints.luau:_writeConstraintTuning` (eliminating `LowerLimbs.AngularStrength = 1.325` solver instability spikes in `Stumble`).
- Tuned `SoftLimitRig.luau` `rootAc` to `IsKinematic = false, MaxForce = 100000, MaxTorque = 600, AngularStrength = 0.9, AngularDamping = 1.0`, eliminating phantom HRP spin (`21.7 -> 0.00 rad/s`).
- Verified live in Roblox Studio Play mode telemetry: `LocalPlayer` `Stumble` stayed `Running` (`maxAvY = 2.34`, `maxNonKinAS = 1.000`, zero launch/spin), `LocalPlayer` `FullRagdoll` settled to `ltAV = (0.0, 0.0, 0.0)` in `0.5s` (with `hrpAV = (0.00, 0.00, 0.00)` after `MaxTorque = 600`), and `Mr_MirAcle72 (NPC)` shot `Stumble` + `FullRagdoll` stayed clean (`NPC_STUMBLE_MAX_AVY = 2.80`, settled cleanly).
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), and `ALL_GUARDRAILS_PASS=True`.

## [gemini] 2026-12-30 - Fix Uncontrollable Stumble Spinning (AutoRotate Conflict, Stuck CatchStep & NPC MoveTo) [DONE]
### Goal
1. Fix `InjuryAndStumble.luau` (`_stepLimpMotion` & `_stepDrunkStumbleMotion`) forcing `humanoid.AutoRotate = true` every frame during `IsCatchStepping`, `DuelLocked`, and firearm aiming (which used non-existent `"ShdFirearmEquipped"` / wrong `"DuelLockedOn"` attributes and caused a violent spin feedback loop in every Stumble).
2. Fix `LocomotionAndBalance.luau` (`_stepEuphoriaCatchAndDrift` & `_stepWallBrace`): add a hard timeout (`CatchStepHoldTimer <= -0.22`) so `IsCatchStepping` never stays permanently stuck, respect external `AutoRotate` owners on exit, suppress random `IdleStagger` while aiming a firearm or during NPC pain pause, and use normalized Beta gains in `_stepWallBrace`.
3. Fix `ActiveRagdollController/init.luau` (`TriggerMicroStaggerStep`): avoid hijacking `LocalPlayer` `Humanoid:Move` while actively steering WASD.
4. Fix `NpcWanderService.luau`: replace `npcHumanoid:MoveTo(rootPart.Position)` during `beingTreated`/`inPainStumble` with `npcHumanoid:Move(Vector3.zero, false)` (outside active `CatchStep`) so shot NPCs never spin in place chasing their own displaced root.
5. Verify with `rojo sourcemap`, `rojo build`, and static Luau guardrails.

### Files
- `src/shared/ActiveRagdollController/InjuryAndStumble.luau`
- `src/shared/ActiveRagdollController/LocomotionAndBalance.luau`
- `src/shared/ActiveRagdollController/init.luau`
- `src/server/NpcWanderService.luau`

### Result
- Fixed `InjuryAndStumble.luau` (`_stepLimpMotion` & `_stepDrunkStumbleMotion`) so `humanoid.AutoRotate` is only restored to `OriginalAutoRotate` when `IsCatchStepping`, `DuelLocked` / `SurvivalDuelLockedOn`, `WasHoldingFirearm`, `WeaponAimPitch`, and `AlsOwnsAutoRotate` are all inactive, breaking the spin feedback loop during Stumble.
- Fixed `LocomotionAndBalance.luau`: added `-0.22s` hard timeout to `IsCatchStepping`, respected external `AutoRotate` owners on CatchStep exit, suppressed random `IdleStagger` while aiming a firearm or during NPC pain pause, and normalized `_stepWallBrace` Beta damping (`0.78` / `0.90`).
- Fixed `ActiveRagdollController/init.luau` (`TriggerMicroStaggerStep`) to skip overriding `Humanoid:Move` while `LocalPlayer` is actively steering WASD.
- Fixed `NpcWanderService.luau` to stop via `npcHumanoid:Move(Vector3.zero, false)` instead of `npcHumanoid:MoveTo(rootPart.Position)` during `beingTreated` / `inPainStumble`.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), and `ALL_GUARDRAILS_PASS=True` across all 4 files. Live Studio `F5` stumble & shooting test awaits user verification.

## [gemini] 2026-12-30 - Fix Jump/Space Lock After Despawning Occupied Vehicle [DONE]
### Goal
1. Fix `src/client/survival/DevVehicleController.luau` so despawning or removing the tracked vehicle while seated always unbinds `DevVehicleHandbrakeSink` (`Space`), clears `IsDrivingVehicle` on player/character, removes driver IK/pose, hides the driving HUD/cargo modal, and re-enables `Enum.HumanoidStateType.Jumping` (respecting prone/crawl/limp state).
2. Add safety cleanup in `Workspace.ChildRemoved`, `RunService.PreSimulation` when `PickupChassis` is detached, and `localPlayer.CharacterRemoving`.
3. Verify with `rojo sourcemap`, `rojo build`, and static Luau guardrails.

### Files
- `src/client/survival/DevVehicleController.luau`

### Result
- Added `boundHum` tracking and cleanup calls in `Workspace.ChildRemoved`, `localPlayer.CharacterRemoving`, and `RunService.PreSimulation` (when `rig` or `rig.PickupChassis.Parent` is missing while `handbrakeBound` is true).
- `setDrivingControlsBound(hum, false)` now unbinds `DevVehicleHandbrakeSink`, clears `IsDrivingVehicle` on both player and character, cleans driver IK/pose, and re-enables `Enum.HumanoidStateType.Jumping` (skipping re-enable if prone, crawling, or limping).
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), and `ALL_GUARDRAILS_PASS=True`. Live Studio `F5` check awaits user verification (no Studio connected to MCP).

## [gemini] 2026-12-30 - Upload LootTrailer 3D Models & PBR Maps and Mount in DevVehicleService [DONE]
### Goal
1. Upload `LootTrailer_Body.glb` (Model), `LootTrailer_Wheel.glb` (Model), `LootTrailer_Albedo_512.png` (Decal), and 1K 4-map PBR atlas (`LootTrailer_Atlas_Color/Normal/Metalness/Roughness.png` as Image) via official Roblox Open Cloud Assets v1 API.
2. Register all uploaded asset IDs in `src/shared/WeaponAssets.luau`, `src/shared/PbrSurfaceAppearances.model.json`, and `src/server/survival/CloudModelLoader.luau`.
3. Update `src/server/survival/DevVehicleService.luau` to preload and mount 3D `LootTrailer_Body` (with `CFrame.Angles(0, math.pi, 0)` Open Cloud Z-mirror compensation, invisible exterior wall colliders, tailgate prompt anchor, and fallback blockout) and 3D `LootTrailer_Wheel` (generalizing `buildWheelVisual` to accept `cloudWheelKey: string?`).
4. Verify with `rojo sourcemap`, `rojo build`, static Luau guardrails, and live Studio asset alignment check if connected.

### Files
- `src/shared/WeaponAssets.luau`
- `src/shared/PbrSurfaceAppearances.model.json`
- `src/server/survival/CloudModelLoader.luau`
- `src/server/survival/DevVehicleService.luau`

### Result
- Uploaded all 7 LootTrailer assets via Open Cloud Assets v1 API: `LootTrailer_Body` (`122395558665106`), `LootTrailer_Wheel` (`82071339920239`), `LootTrailer_AlbedoDecal` (`95040773812718`), `LootTrailer_AlbedoImage` (`136930240735823`), `LootTrailer_NormalImage` (`80013686508118`), `LootTrailer_MetalnessImage` (`103604162719687`), `LootTrailer_RoughnessImage` (`91836116797892`).
- Registered Batch 13 IDs in `src/shared/WeaponAssets.luau`, added 4-map `LootTrailer` `SurfaceAppearance` in `src/shared/PbrSurfaceAppearances.model.json`, and mapped `LootTrailer` / `LootTrailer_Body` / `LootTrailer_Wheel` / `LootTrailer_AlbedoDecal` in `src/server/survival/CloudModelLoader.luau`.
- Updated `src/server/survival/DevVehicleService.luau` to preload and mount 3D `LootTrailer_Body` (with 180 deg Y Z-mirror compensation, flush brake lights, invisible perimeter colliders, and fallback blockout) and generalized `buildWheelVisual` to mount `Pickup4x4_Wheel` and `LootTrailer_Wheel`.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), `JSON_VALID=True`, and `ALL_GUARDRAILS_PASS=True`. Live Studio `F5` spawn & driving check awaits user playtest (Studio not connected to MCP).

## [gemini] 2026-12-30 - Fix LootTrailer Cargo Bay Intrusion & Wheel Triangle Budget [DONE]
### Goal
1. Fix `SlopedArmoredFrontWall` in `Python-Scripts/Weapons-gen/Trailer/build_loot_trailer.py` (`yu = 5.22`, coplanar with `yb = 5.22`) so the convex hull back bulkhead stays strictly outside `CARGO_MAX[1] = 5.20` (`cargo_volume_intrusions = 0`, `cargo_bay_clear = true`) while keeping solid lower prow thickness and exact bounding box `7.0 x 3.4 x 14.8`.
2. Optimize `build_wheel` in `Python-Scripts/Weapons-gen/Trailer/build_loot_trailer.py` from `1366` triangles into the `650..1000` contract (`wheel_tris_650_1000 = true`) while preserving exact `1.1 x 3.3 x 3.3` dimensions, 12 beadlock bolts, 6 hex spokes, 6 lug nuts, and chunky staggered tread lugs.
3. Re-run Blender 5.2 headless to regenerate `.blend`, `.glb`, textures, `LootTrailer_metrics.json`, and `preview_loot_trailer.png`, then visually inspect the turnaround render and verify all 6 contract checks pass.

### Files
- `Python-Scripts/Weapons-gen/Trailer/build_loot_trailer.py`

### Result
- Set `yu = 5.22` (`== yb`) in `front_wall()` so the convex hull rear face stays strictly vertical at `y = 5.22` (clear of `CARGO_MAX[1] = 5.20`), dropping `cargo_volume_intrusions` from `4` to `0` (`cargo_bay_clear = true`) while giving the lower front prow full thickness and anchoring the tow-chain mounts cleanly.
- Optimized `build_wheel()` (`16`-segment 6-station tire carcass, `N = 12` chunky staggered tread pairs omitting the buried underside quad inside the carcass, `4`-sided beadlock bolt heads) from `1366` to `974` triangles (`wheel_tris_650_1000 = true`, exact `1.1 x 3.3 x 3.3` bounds).
- Verified with Blender 5.2.1 LTS headless (`exit 0`), all `6/6` checks `true` in `LootTrailer_metrics.json` (`body = 4078` tris, `wheel = 974` tris, `cargo_volume_intrusions = 0`, `wheel_min_gap_studs_over_travel = 0.05`), and visual inspection of `preview_loot_trailer.png`.

## [gemini] 2026-12-30 - Fix Floating/Overlapping Hub Props (SafeShelter Sparring Pit & SmugglerCamp) [DONE]
### Goal
1. Fix `HubPopulatorService.luau` `groundAt()` to raycast against `Workspace.Terrain` (`Include`) instead of arbitrary canopy roofs so hub structures never spawn on top of tents.
2. Relocate colliding props & matching Guard NPCs in `Area_SafeShelter` (`SafeShelterSparringPit`, `SafeMarket_*`, `Campfire_SafeCourtyard`, `Instructor Hadi`) and `Area_SmugglerCamp` (`SmugglerFightPit`, `SmugglerBountyBoard`, `SmugglerStall_*`, `Campfire_SmugglerSouth`, `Gora`) to verified open flat terrain lots with zero overlap.
3. Add `HubLayoutVersion = 2` check so outdated studio-baked hub folders auto-rebuild, run `BuildInEditor()` in Studio Edit mode, verify `0 overlaps` & flat terrain grounding, and run `rojo sourcemap` / `rojo build` / Luau guardrails.

### Files
- `src/server/survival/HubPopulatorService.luau`

### Result
- Updated `groundAt()` in `HubPopulatorService.luau` to raycast directly against `Workspace.Terrain` (`Include`) first so props/NPCs never land on top of canopies or crates.
- Relocated `SafeShelterSparringPit` (`(48, 2766)`), `Instructor Hadi` (`(33, 2766)`), `SafeMarket_*`, `Campfire_SafeCourtyard` (`(-16, 2808)`), `SmugglerFightPit` (`(2196, 518)`), `Gora` (`(2182, 524)`), `SmugglerBountyBoard`, `SmugglerStall_*`, and `Campfire_SmugglerSouth` (`(2172, 518)`) onto verified flat open terrain lots, and added `HubLayoutVersion = 2` auto-rebuild guard.
- Rebuilt both hubs directly in Roblox Studio Edit mode via `BuildInEditor()`: verified `18/18` props cleanly grounded (`dY` `-0.42..+0.30`, `SafeShelterSparringPit dY = 0.00`, `SmugglerFightPit dY = -0.01`) and `TOTAL_OVERLAPS=0`.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), and static Luau guardrails (`strict=True`, `0 Motor6D`, `0 .C0/.C1`, `0 MaxTorque = 0`, `0 HumanoidRootPart.Anchored = true`, `0` em dash). Stop & restart Play (`F5`) in Studio to see the updated Edit-mode hub layout in playtest.

## [gemini] 2026-12-30 - Universal Auto Get-Up When Ragdolled Too Long [DONE]
### Goal
1. Extend `ActiveRagdollController:_stepAutoFallRecovery` in `RecoveryAndSim.luau` so ANY living, non-downed/non-carried `FullRagdoll` (including manual `N`, vehicle impact, bullet/knockback, and server-triggered ragdoll) automatically stands back up after settling on the floor, instead of only `IsAutoFallRagdoll`.
2. Add `ManualAutoRecoverDelay` (`3.5s`) and anti-stuck `MaxRagdollDuration` (`7.5s`) tuning to `RagdollConfig.OverLean` (`RagdollConfig.luau`), plus `RagdollElapsed` and `RagdollSettledElapsed` trackers in `Types.luau` and `init.luau`.
3. Preserve all survival exclusions (`IsDead`, `IsMortallyDying`, `IsAgonyCurling`, `BeingCarriedBy`, `BeingTreatedBy`, `Health <= 0`) and sync auto recovery to server via `OnAutoModeChanged`.
4. Verify with `rojo sourcemap`, `rojo build`, and static Luau guardrails.

### Files
- `src/shared/RagdollConfig.luau`
- `src/shared/ActiveRagdollController/Types.luau`
- `src/shared/ActiveRagdollController/init.luau`
- `src/shared/ActiveRagdollController/RecoveryAndSim.luau`

### Result
- Added `ManualAutoRecoverDelay = 3.5` and `MaxRagdollDuration = 7.5` to `RagdollConfig.OverLean` (`RagdollConfig.luau`).
- Added `RagdollElapsed` and `RagdollSettledElapsed` trackers to `Types.luau` and `init.luau` (reset on entering/exiting `FullRagdoll`).
- Upgraded `RecoveryAndSim.luau:_stepAutoFallRecovery` to cover all living `FullRagdoll` causes (manual `N`, vehicle ram, bullet/knockback, balance collapse, NPCs) while strictly respecting `IsDead`, `IsMortallyDying`, `IsAgonyCurling`, `BeingCarriedBy`, `BeingTreatedBy`, and `Health <= 0`, with an anti-stuck slope jitter fallback and automatic server sync via `OnAutoModeChanged`.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), and `ALL_GUARDRAILS_PASS=True` across all 4 files. Live Studio `F5` playtest awaits user verification.

## [gemini] 2026-12-30 - Adapt SoftLimit + Muscle Active Ragdoll into ActiveRagdollController [DONE]
### Goal
1. Port the SoftLimit + Muscle active ragdoll modules (`SoftLimitConfig.luau`, `SoftLimit.luau`, `Muscle.luau`, `SoftLimitRig.luau`) from `Physic-Ragdoll-test` into `src/shared/ActiveRagdollController/` without introducing `GetUp`, `Stumble/Stagger`, `Balance`, or `Reflex`.
2. Integrate the SoftLimit + Muscle `RunService.PreSimulation` loop into `ActiveRagdollController`'s `FullRagdoll` state:
   - Pair `AnimationConstraint` + `<JointName>BallSocket` (with attachment fallback), compute clamped NBP (`+-2 deg` pad inside twist bounds), multiply `BallSocketConstraint.MaxFrictionTorque` by `1.4`, set limb `IsKinematic = false, MaxForce = 0`, keep `HumanoidRootPart.CanCollide = false` (`Massless` untouched), and set `Root` `IsKinematic = false, MaxForce = 100000, MaxTorque = 2` (non-zero guardrail compliant).
   - Restore all original properties cleanly via `saved` and reset `Transform = CFrame.identity` on exit/recovery/destroy, syncing `HumanoidRootPart.CFrame` to `LowerTorso.CFrame` right before restoring kinematic `Root` to avoid pop.
   - Auto-map `Manual` / `Impact` / `Dead` muscle profiles (with 0.35s smooth decay on `Dead`) and preserve compatibility with `HitReactionController` (agony/writhe pose overlays, `LimbSevered`, and drag-carry).
3. Verify with `rojo sourcemap`, `rojo build`, and static Luau guardrails.

### Files
- `src/shared/ActiveRagdollController/SoftLimitConfig.luau` (new)
- `src/shared/ActiveRagdollController/SoftLimit.luau` (new)
- `src/shared/ActiveRagdollController/Muscle.luau` (new)
- `src/shared/ActiveRagdollController/SoftLimitRig.luau` (new)
- `src/shared/ActiveRagdollController/Types.luau`
- `src/shared/ActiveRagdollController/init.luau`
- `src/shared/ActiveRagdollController/RigAndJoints.luau`, `RecoveryAndSim.luau`
- `src/shared/ActiveRagdollController/RecoveryAndSim.luau`
- `src/shared/ActiveRagdollController/BlenderCombatLayer.luau`
- `src/client/init.client.luau`

### Result
- Created `SoftLimitConfig.luau`, `SoftLimit.luau`, `Muscle.luau`, and `SoftLimitRig.luau` inside `src/shared/ActiveRagdollController/` with exact SoftLimit + Muscle parameters, `tan()` soft-limit curve, NBP twist clamping, `1.4x` `BallSocketConstraint.MaxFrictionTorque`, asymmetric attack/release smoothing, and zero `GetUp`/`Stumble`/`StaggerDriver`/`Balance`/`Reflex` dependencies.
- Integrated enter/step/exit lifecycle into `ActiveRagdollController` (`FullRagdoll` state) with automatic `Manual`/`Impact`/`Dead` muscle mode mapping (plus 0.35s smoothstep death fade), non-zero `Root` `MaxTorque = 2` (`MaxForce = 100000`), `HitReactionController` agony/writhe pose preservation, `LimbSevered` & drag-carry safety, and clean `saved` property restore + `HRP = LowerTorso` sync before floor recovery.
- Wired manual ragdoll hotkey (`N`) in `src/client/init.client.luau` to pass `"Manual"` muscle mode.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (`Test-map.rbxl`, exit `0`), `EXCLUDED_DEPS_IN_NEW_MODULES=0`, and `ALL_GUARDRAILS_PASS=True` across all 10 files. Live Roblox Studio `F5` playtest awaits user verification.

## [gemini] 2026-12-30 - Slightly Stiffen Pickup 4x4 Modal Suspension [DONE]
### Goal
1. Nudge Pickup 4x4 modal suspension frequencies and damping ratios in `src/shared/survival/VehicleConfig.luau` slightly firmer so entering the driver seat feels less soft/saggy while keeping the offroad 4x4 ride alive and ZOH-stable at >= 20 FPS (clamped safely below 20 FPS).
2. Verify with `rojo sourcemap`, `rojo build`, and static Luau guardrails.

### Files
- `src/shared/survival/VehicleConfig.luau`

### Result
- Updated `VehicleConfig.Pickup` modal tuning: `HeaveFreq 10.8 -> 11.8`, `HeaveDamping 0.78 -> 0.84`, `RollFreq 10.2 -> 11.6`, `RollDamping 0.84 -> 0.88`, `PitchFreq 10.0 -> 11.0`, `PitchDamping 0.82 -> 0.86`.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), and static Luau guardrails (`strict=True`, `0 Motor6D`, `0 .C0/.C1`, `0 MaxTorque = 0`, `0 HumanoidRootPart.Anchored = true`, `0` em dash, balanced `()`/`{}`). Live Studio `F5` feel test awaits user check.

## [gemini] 2026-12-30 - Fix Leftward Driver Lean & Stiffen Pickup 4x4 Modal Suspension [DONE]
### Goal
1. Eliminate static leftward lean when sitting in the off-center `DriverSeat` (`X = -1.35`) by saving each seated driver's per-part `Massless` flag and temporarily setting `Massless = true` while seated in `DevVehicleService.luau` (restored on exit and despawn).
2. Stiffen Pickup 4x4 modal suspension in `VehicleConfig.luau` (`HeaveFreq = 14.5`, `RollFreq = 15.2`, `PitchFreq = 13.8`, `HeaveDamping = 0.88`, `RollDamping = 0.90`, `PitchDamping = 0.88`, `RollArm = 0.28`) so the truck rides firmer on straightaways and corners with zero mushy sway while staying ZOH-stable via `0.65 / dt`.
3. Verify with `rojo sourcemap`, `rojo build`, and static Luau guardrails.

### Result
- Added `setCharacterMasslessForSeat` in `DevVehicleService.luau`: saves exact original `Massless` per `BasePart` and applies `Massless = true` before `seat:Sit(tHum)` and in `Occupant` listener, restoring exact values on exit and `DespawnPlayerVehicle` so the off-center `DriverSeat` (`X = -1.35`) no longer pulls `AssemblyCenterOfMass` leftward.
- Stiffened `VehicleConfig.Pickup` modal suspension (`HeaveFreq = 14.5`, `RollFreq = 15.2`, `PitchFreq = 13.8`, `HeaveDamping = 0.88`, `RollDamping = 0.90`, `PitchDamping = 0.88`, `RollArm = 0.28`), reducing static sag from `~1.41` to `~0.93` studs and increasing roll resistance while remaining ZOH-stable across 15..240 FPS.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), and `ALL_GUARDRAILS_PASS=True`. Live Studio `F5` driving test awaits user verification.

## [gemini] 2026-12-30 - Fix Delayed Vehicle Impact Ragdoll & Launch (Monsters, NPCs, Bandits, Players) [DONE]
### Goal
1. Add `VehicleImpactReport` remote in `VehicleConfig.luau` and instant client-side swept bumper detection with speed lookahead in `DevVehicleController.luau` (`PreSimulation`) so impacts fire immediately on contact instead of waiting for server replication + 25 Hz polling.
2. Add optional `immediate: boolean?` flag to `MonsterAiService.LaunchRadial` (`MonsterAiService/init.luau`) to switch monsters straight into `FullRagdoll` and apply launch velocity immediately without the 150ms `task.delay`.
3. Extract validated `processVehicleImpact` in `DevVehicleService.luau` for both instant client reports and faster server Heartbeat fallback (with speed lookahead), immediately switching hit NPCs/Bandits into `Physics` state on `FullRagdoll` and setting `AssemblyLinearVelocity` directly so `Running` friction never stalls frame-0 knockback.
4. Verify with `rojo sourcemap`, `rojo build`, and static Luau guardrails.

### Result
- Added `VehicleImpactReport` remote in `VehicleConfig.luau`.
- Added optional `immediate: boolean?` to `MonsterAiService.LaunchRadial`: immediately invokes `MonsterRigBuilder.SetPhysicsMode(rig, "FullRagdoll", ...)` and applies `AssemblyLinearVelocity` (+ `task.defer` re-apply) with zero 150ms delay when rammed by a vehicle (`ThrowableService` keeps existing delay behavior).
- Refactored `DevVehicleService.luau` with shared validated `processVehicleImpact` (strict occupancy/distance/speed/cooldown checks, frame-0 `ChangeState(Physics)` + `AssemblyLinearVelocity` for NPCs/Bandits) plus per-frame Heartbeat fallback with speed lookahead.
- Updated `DevVehicleController.luau` with instant `PreSimulation` swept bumper detection + speed lookahead reporting directly to `VehicleImpactReport`, and immediate `AssemblyLinearVelocity` launch (+ `ChangeState(Physics)` at `>= 48.0`) on hit player clients.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), and `ALL_GUARDRAILS_PASS=True`. Live Studio `F5` ram test awaits user verification.

## [gemini] 2026-12-30 - Fix DevVehicleService sendCargoSnapshot Nil Clone & Eliminate Brief Post-Getup Stiff Gap [DONE]
### Goal
1. Fix `DevVehicleService.luau:285` crashing with `invalid argument #1 to 'clone' (table expected, got nil)` by reading `snap.UnsecuredLoot` and `snap.MonsterLoot` (with `{}` fallback) to match `BackpackService.GetSnapshot`.
2. Eliminate the ~0.4-0.5s stiff gap after ragdoll get-up by finishing `ActiveWalk` recovery for `LocalPlayer` right at `t >= 0.76` (when the character is already fully upright at `standHeight` / `rotStand`) and handing straight off to `AlsController` with smooth 0.14s crossfade.
3. Verify with `rojo sourcemap`, `rojo build`, and static Luau guardrails.

### Result
- Fixed `DevVehicleService.luau` `sendCargoSnapshot` field names from `snap.UnsecuredMaterials`/`snap.SecuredMaterials` to `snap.UnsecuredLoot or {}` / `snap.MonsterLoot or {}`.
- Updated `RecoveryAndSim.luau:_stepRecovery` with `finishThreshold = 0.76` for `IsLocalPlayer and not bothBroken and targetMode == "ActiveWalk"` (plus velocity zeroing on finish) so `AlsController` resumes immediately when the character reaches upright stance instead of holding `CFrame.identity` through `t = 0.76..1.00`.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), and `ALL_GUARDRAILS_PASS=True`. Live Studio `F5` playtest awaits user verification.

## [gemini] 2026-12-30 - Fix Post-Ragdoll Get-Up Stiff Character (No Animations, Crouch/Prone Blocked) [DONE]
### Goal
1. Fix `ActiveRagdollController:_setAnimateScriptEnabled(true)` (`src/shared/ActiveRagdollController/RigAndJoints.luau`) killing all `Shared.AlsController` `Idle`/`Movement` tracks at `t = 0.76` and `t = 1.00` of every floor recovery.
2. Publish `ActiveRagdollRecovering` attribute from `ActiveRagdollController` (`init.luau`, `RecoveryAndSim.luau`) and check it in `isRagdollBlockingAls` (`src/shared/AlsController/init.luau`) so `AlsController` stays cleanly paused until floor recovery finishes instead of unpausing mid-get-up.
3. Harden `AlsController/AnimationRig.luau` (`setPaused(false)` restarts tracks even if still fading out from `Stop(0.10)`) and `AlsController/ClipMixer.luau` (revive any stopped track whose target weight exceeds `minWeight`, including `Crouch_*` and `Prone_*`).
4. Fix `InjuryAndStumble.luau` clearing `ActiveIsCrawling` attribute when standing up from healed crawl, and fix `src/client/init.client.luau` `Z` handler prioritizing local player wakeup over a focused NPC.
5. Verify with `rojo sourcemap`, `rojo build`, and static Luau guardrails.

### Result
- Fixed root cause in `RigAndJoints.luau:_setAnimateScriptEnabled`: when `self.IsLocalPlayer and self.Character:GetAttribute("ALSStance") ~= nil`, only `Core` tracks are stopped (leaving `Shared.AlsController`'s `Idle`/`Movement` tracks alive).
- Added `ActiveRagdollRecovering` attribute lifecycle in `ActiveRagdollController/init.luau` and `RecoveryAndSim.luau`, checked by `isRagdollBlockingAls` in `AlsController/init.luau` so `AlsController` stays paused throughout floor recovery and resumes cleanly at `t >= 1.0`.
- Hardened `AlsController/AnimationRig.luau:setPaused(false)` (replays tracks when `not tr.IsPlaying or tr.WeightTarget <= 0.0001`, preserving `-0.85` speed on `Walk_Bwd`) and `AlsController/ClipMixer.luau` (revives stopped target tracks at `1.0` for static keys or `clipSpeed` for moving keys).
- Synced `ActiveIsCrawling = false` in `InjuryAndStumble.luau` when starting animated stand-up from healed crawl, and prioritized local player wakeup on `Z` over a focused NPC in `src/client/init.client.luau`.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), and `ALL_GUARDRAILS_PASS=True`. Live Roblox Studio `F5` playtest pending user verification (no Studio MCP instance connected).

## [gemini] 2026-12-29 - Fix Pickup 4x4 + Trailer Roll Hopping (ZOH-Stable Modal Suspension) & Seated ActiveRagdoll Exemption [DONE]
### Goal
1. Replace the naive coupled 4-corner spring + unclamped ARB subtraction in `DevVehicleController.luau` with an exact Hadamard Heave/Roll/Pitch/Warp modal suspension solver using true rigid-body roll/pitch inertia and Zero-Order-Hold (`0.65 / dt`) stability caps so the Pickup 4x4 and Loot Trailer feel firm vertically (zero mushiness) while remaining 100% stable from 15 FPS to 240 FPS with zero negative pull-down forces.
2. Tune `VehicleConfig.luau` modal suspension frequencies, damping ratios, `RollArm = 0.38`, and low-speed banked-slope reverse grip reserve so reversing + steering on tilted hills holds its line cleanly.
3. Apply `DevVehicleDriver` collision group before `seat:Sit(tHum)` in `DevVehicleService.luau` for zero entry collision impulse, fix `WheelGripL`/`WheelGripR` attachment parenting before `WorldCFrame`, and lower `DriverSeat`/`PassengerSeat` slightly inside the cab roofline.
4. Exempt seated/driving characters (`hum.Sit`, `hum.SeatPart ~= nil`, `IsDrivingVehicle == true`) in `ActiveRagdollController/RecoveryAndSim.luau` and `SmoothCameraController.luau` so `Over-lean -> FullRagdoll` and camera root-rotations never fire on a driver.
5. Verify live in Roblox Studio Play mode (empty + seated + trailer telemetry) plus `rojo sourcemap`, `rojo build`, and static Luau guardrails.

### Result
- Diagnosed root cause via live Studio telemetry (`dt = 0.0667s` at 15 FPS): naive 4-corner `SpringRate = 25` + `AntiRollRatio = 0.55` against thin chassis roll inertia (`I_roll = 4.04 * m`) pushed roll frequency to `26.3 rad/s` (`omega^2 * dt^2 = 3.08 > 2.0`), causing exponential roll hopping + negative pull-down ARB forces (`-3211 N`), compounded by `ActiveRagdollController:_evaluateOverLean` firing `FullRagdoll` on the seated driver and `WheelGripL`/`WheelGripR` setting `WorldCFrame` before `.Parent`.
- Implemented exact orthogonal Hadamard Heave/Roll/Pitch/Warp modal suspension solver with ZOH `0.65 / dt` cap in `DevVehicleController.luau` (for both Pickup and Loot Trailer) and modal tuning in `VehicleConfig.luau`.
- Fixed pre-sit collision group assignment, `WheelGripL`/`WheelGripR` parent-before-WorldCFrame, and cab seat height (`Y = 1.02`) in `DevVehicleService.luau`.
- Exempted seated/driving characters in `ActiveRagdollController/RecoveryAndSim.luau` and `SmoothCameraController.luau`.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), `ALL_GUARDRAILS_PASS=True`, and live Studio Play mode telemetry at 15 FPS (`upY = 0.9984`, `velMag = 0.0001`, `angVelMag = 0.000006`, `clientDistL/R = 0.27 studs`, `Mode = ActiveWalk`, weapon strip hidden).

## [gemini] 2026-12-29 - True 4-Wheel Physics Forces & Free-Yaw Upright Stabilizer for Pickup 4x4 + Trailer [DONE]
### Goal
1. Upgrade `DevVehicleService.luau` so the Pickup 4x4 uses `PrimaryAxisOnly = true` on its `+Y` up-axis (`AlignOrientation` controls Pitch & Roll only, leaving Yaw 100% free to real Newtonian physics) and mounts 4 dedicated horizontal `VectorForce` actuators at each wheel corner (`FL/FR/RL/RR` at `Y = 0` midplane so zero rollover torque is induced), plus 2 wheel-axle `VectorForce` actuators on the Loot Trailer.
2. Refactor `DevVehicleController.luau` to compute real per-wheel tire contact velocities, front-wheel Ackermann steering angles, Pacejka-style friction circle traction (Asphalt vs Offroad/Mud), dynamic weight transfer, true rear-axle pivot turning radius, understeer, handbrake oversteer/drift + counter-steer, and natural self-straightening trailer tracking.
3. Preserve all existing features: 3D Open Cloud `Pickup4x4_Body`/`Pickup4x4_Wheel` + PBR, `[E]` get in/out instant teleport, `[Space]` handbrake `ContextActionService` sink, `[E]` detach/attach trailer, `[L]` lights, `[E]` tailgate cargo stash, and Dev-only gating.
4. Verify with `rojo sourcemap`, `rojo build`, and static Luau guardrails.

### Result
- Upgraded `DevVehicleService.luau` with `PickupUprightAtt` + `PrimaryAxisOnly = true` `AlignOrientation` (Pitch & Roll only, 360-deg free Yaw), 4 midplane `WheelForce_FL/FR/RL/RR` actuators on Pickup, and 2 midplane `WheelForce_TL/TR` actuators on Trailer.
- Refactored `DevVehicleController.luau` to true per-wheel Newtonian tire contact forces, true inner/outer Ackermann steering geometry, friction circle grip budget, dynamic weight transfer, rear-wheel-only `[Space]` handbrake lockup for counter-steerable drifting, and natural caster trailer self-straightening.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), and `ALL_GUARDRAILS_PASS=True`.

## [gemini] 2026-12-29 - Global Save Data Reset (v3 Scope) & First-Join-Only Tutorial Rule [DONE]
### Goal
1. Bump DataStore scopes in `src/server/survival/PlayerProfileService.luau` from `v2` (`Studio_v2`/`Live_v2`/`Mock_v2`) to `v3` (`Studio_v3`/`Live_v3`/`Mock_v3`, `SCHEMA_VERSION = 2`) to perform a clean global reset of all player save data.
2. Publish `SurvivalIsFirstJoin` attribute (`loadedDoc == nil`) from `PlayerProfileService.luau` before setting `SurvivalProfileLoaded = true`.
3. Enforce strict first-join-only onboarding in `src/server/survival/TutorialService.luau`: wait for `SurvivalProfileLoaded == true` and only auto-show the welcome/tutorial when `SurvivalIsFirstJoin == true` (never re-triggering on any subsequent join).
4. Verify with `rojo sourcemap`, `rojo build`, and static Luau guardrails.

### Result
- Bumped `PlayerProfileService.luau` DataStore scopes to `Studio_v3` / `Live_v3` / `Mock_v3` (`SCHEMA_VERSION = 2`) for a clean global save data wipe, and published `SurvivalIsFirstJoin = (loadedDoc == nil)`.
- Updated `TutorialService.luau` to wait for `SurvivalProfileLoaded == true` (up to 10s) and strictly gate auto-welcome/tutorial behind `SurvivalIsFirstJoin == true`.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), and `GUARDRAILS=PASS`.

## [gemini] 2026-12-29 - Phase 2: Dev-Only Post-Apocalyptic Pickup 4x4 + Articulated Loot Trailer (Realistic Physics) [DONE]
### Goal
1. Create `src/shared/survival/VehicleConfig.luau` with realistic tuning parameters for the Post-Apocalyptic Pickup 4x4 (Hilux/Triton style): 4-wheel raycast spring-damper suspension, anti-roll bar, surface-dependent tire grip (Asphalt vs Offroad), speed-sensitive Ackermann steering, 5-speed torque curve, and 2-wheel articulated trailer parameters.
2. Create `src/server/survival/DevVehicleService.luau` (strictly gated to Studio / `DevAccessConfig.IsAuthorizedUserId`): builds the Pickup 4x4 (double-cab, bullbar, roof rack, snorkel, rollbar, brake/headlights, 4 animated offroad wheels via `RigidConstraint`) + articulated `BallSocketConstraint` Loot Trailer with dynamic 3D cargo props, network ownership handoff, and server-authoritative Trailer Cargo Stash integrated with `BackpackService`.
3. Create `src/client/survival/DevVehicleController.luau`: `RunService.PreSimulation` raycast suspension & tire friction physics solver for both Pickup (4 wheels) and Trailer (2 wheels), brake light & headlight `[L]` toggle, compact speedometer/gear/traction HUD, and clean Trailer Cargo transfer UI (`[E]` at tailgate).
4. Add `Spawn Pickup 4x4 + Trailer` and `Despawn Vehicle` actions in `src/client/ui/DevToolsConsoleClient.luau` (`[F8]`) and wire remotes/services in `SurvivalBootstrap.luau` & `SurvivalClientBootstrap.luau`.
5. Verify with `rojo sourcemap`, `rojo build`, and static Luau guardrails (0 `Motor6D`, 0 `.C0/.C1`, 0 anchored HRP).

### Result
- Created `src/shared/survival/VehicleConfig.luau`, `src/server/survival/DevVehicleService.luau`, and `src/client/survival/DevVehicleController.luau`.
- Added Dev-only `Spawn Pickup 4x4 + Loot Trailer` & `Despawn Dev Vehicle + Trailer` commands to `DevToolsConsoleClient.luau` (`[F8]` -> `PLR`) and wired them in `SurvivalBootstrap.luau` & `SurvivalClientBootstrap.luau`.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), `ALL_GUARDRAILS_PASS=True`, and live Rojo sync into Roblox Studio (`HasVehicleConfig=true`, `HasDevVehicleService=true`, `HasDevVehicleController=true`).

## [gemini] 2026-12-29 - Patch BlockPistol 3D Model & 1K PBR Maps with ServicePistol9mm [DONE]
### Goal
1. Upload `ServicePistol9mm.glb` and its 1K 4-map PBR textures (`BaseColor`, `Normal`, `Metallic`, `Roughness`, plus `Albedo_512` Decal fallback) via Roblox Open Cloud Assets API.
2. Register `ServicePistol9mm` PBR preset in `src/shared/WeaponAssets.luau`, `src/shared/PbrSurfaceAppearances.model.json`, and `src/server/survival/CloudModelLoader.luau`, pointing `BlockPistol` to the new `ServicePistol9mm` model and PBR family.
3. Upgrade `tryAttachCustomFirearmMesh` in `src/server/PistolService/WeaponBuilder.luau` so multi-part firearm meshes (`ServicePistol9mm` 9 parts) scale, center, and orient accurately to `ServicePistol9mm_metrics.json` (`boundsSize = [0.34, 1.2142, 1.68]`, `MuzzlePoint = (0, 0.54, -1.32)`, `tool.Grip = (0, -0.22, -0.18)`).
4. Verify with `rojo sourcemap`, `rojo build`, static Luau guardrails, and live Roblox Studio inspection of the built `BlockPistol` tool.

### Result
- Uploaded `ServicePistol9mm.glb` (`90104122073451`), `ServicePistol9mm_Albedo_512.png` Decal (`82476550034094`), and 1K 4-map PBR Images (`Albedo: 133533062293402`, `Normal: 87889026056334`, `Metalness: 123441973279000`, `Roughness: 121283634668526`) via Roblox Open Cloud Assets API.
- Registered `ServicePistol9mm` and pointed `BlockPistol` to the new model & PBR family in `src/shared/WeaponAssets.luau`, `src/shared/PbrSurfaceAppearances.model.json`, and `src/server/survival/CloudModelLoader.luau`.
- Updated `CUSTOM_FIREARM_SPECS.BlockPistol` (`TargetLengthStuds = 1.680`, `MeshOffsetFromHandle = (0, 0.0849, -0.48)`, `MuzzleFromHandle = (0, 0.54, -1.32)`) and fixed multi-part firearm alignment in `src/server/PistolService/WeaponBuilder.luau` to compute combined bounding-box centering & uniform scaling across all 13 sub-meshes.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), `JSON_VALID=True`, static Luau guardrails (`strict=True`, `0 Motor6D`, `0 .C0/.C1`, `0 MaxTorque = 0`, `0 HumanoidRootPart.Anchored = true`, `0` em dash), and live Roblox Studio `InsertService:LoadAsset(90104122073451)` alignment verification (`OUT_MIN = (-0.1700, -0.5222, -1.3200)`, `OUT_MAX = (0.1700, 0.6920, 0.3600)`, exact 1:1 match with `ServicePistol9mm_metrics.json`).

## [gemini] 2026-12-29 - Phase 1: Living SafeShelter & SmugglerCamp Hubs (Markets, Campfires, Bounty Boards, Duel Rings, Guards, Ambient Audio) [DONE]
### Goal
1. Create `src/server/survival/HubPopulatorService.luau` to populate `Area_SafeShelter` and `Area_SmugglerCamp` with market stalls, flickering campfires (with passive warmth/stamina recovery), live `BountyCrimeService`-linked bounty boards, interactive Duel Rings (non-lethal Sparring Pit in SafeShelter + Underground Fight Club in SmugglerCamp), and AJU-safe Guard NPCs (`AlignPosition`/`AlignOrientation`, 0 anchored HRP) with `[E]` dialogue prompts.
2. Add `BountyCrimeService.GetActiveBounties()` in `src/server/survival/BountyCrimeService.luau` so hub bounty boards display real-time Wanted/Outlaw targets and bounty Gold.
3. Create `src/client/survival/HubAmbientAudioClient.luau` for spatial campfire crackle, hub ambience, and smooth campfire light flicker.
4. Wire both services into `src/server/survival/SurvivalBootstrap.luau` and `src/client/survival/SurvivalClientBootstrap.luau`, rebuild hub props in Roblox Studio, and verify with `rojo sourcemap`, `rojo build`, and static Luau guardrails.

### Result
- Created `src/server/survival/HubPopulatorService.luau` (`SafeShelter`: 6 market stalls, 2 campfires, live Bounty Board, legal Sparring Pit, 6 Guard NPCs; `SmugglerCamp`: 4 black-market stalls, 2 campfires/burn barrels, Outlaw Bounty Ledger, Underground Fight Pit, 4 Outlaw Guard NPCs) and populated static props directly in Roblox Studio (`SafePropsModels = 10`, `SmugglerPropsModels = 8`).
- Added `BountyCrimeService.GetActiveBounties()` in `src/server/survival/BountyCrimeService.luau`.
- Created `src/client/survival/HubAmbientAudioClient.luau` for spatial campfire crackle, hub ambient bed, and smooth distance-culled campfire light flicker.
- Wired both services into `SurvivalBootstrap.luau` and `SurvivalClientBootstrap.luau`.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), and `ALL_GUARDRAILS_PASS=True`.

## [gemini] 2026-12-29 - Fix Jakarta Tollway Flyover Gap/Floating Piers & Resolve [G] Medic/Grenade Keybind Overlap [DONE]
### Goal
1. Fix the broken East Flyover spline (`#1..#11` and `#423..#432`) in `src/shared/survival/HighwaySplineData.luau` where the elevated bridge plunged into the valley (`Y = -18`) leaving 7-stud gaps and a 44-69 stud vertical cliff.
2. Update `src/server/survival/HighwayBuilderService.luau` to use 3D slope-compensated deck lengths, ground all `TollwayElevated_PierT` and `Overpass_CrossGirder_TPier` pillars into the terrain with concrete column extensions (0 floating piers), and rebuild `Area_JakartaTollway` in Studio.
3. Align all Splint UI/HUD/Sign labels (`ShdWaistHudPcLayout.luau`, `ShdWaistVitals.luau`, `LimbHudPcLayout.luau`, `ShdWaistHudClient.luau`, `SandboxWorldBuilder.luau`) from `[G]` to `[T]` so `[G]` belongs exclusively to throwables/grenades and `[T]` belongs to Splint.
4. Verify with `rojo sourcemap`, `rojo build`, static guardrails, and live Studio inspection.

### Result
- Fixed East Flyover elevation & pitch profiles (`#1..#11` & `#423..#432`) in `HighwaySplineData.luau` so both lanes bridge the valley smoothly without gaps or cliff drops.
- Added 3D slope length compensation (`seg.Length / math.max(0.5, math.cos(seg.PitchRad))`) and `groundPierModelToTerrain` concrete column extension + footing plinth in `HighwayBuilderService.luau`, plus raised `Overpass_CrossGirder_TPier` to `Y = 64.0` with grounded pier extension.
- Rebuilt `Area_JakartaTollway` in Roblox Studio Edit mode: `TotalPiers = 41`, `ExtendedPiers = 41`, `FloatingPiersRemaining = 0`, `EastFlyoverGaps = 0`.
- Updated all remaining Splint HUD/prompt/sign labels from `[G]` to `[T]` (`ShdWaistHudPcLayout.luau`, `ShdWaistVitals.luau`, `LimbHudPcLayout.luau`, `ShdWaistHudClient.luau`, `SandboxWorldBuilder.luau`) so `[T]` is Splint and `[G]` is exclusively Throwables/Grenades.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), and `ALL_GUARDRAILS_PASS=True`.

## [gemini] 2026-12-29 - Fix Warden Aris NPC Blocked by Mission Board in Wall Warden HQ [DONE]
### Goal
1. Reposition `Warden Aris` in `src/shared/survival/ShelterStoreConfig.luau` to stand clearly in the open front-right interior of `Shop_WallWardenHQ` (`X = -185.0, Z = 3095.5, YawDeg = 18.0`) facing the front doorway.
2. Offset `OutlawBountyBoard` in `Shop_WallWardenHQ` (`src/server/survival/SandboxWorldBuilder.luau`) to `LocalOffset = Vector3.new(-3.2, 0, 4.5)` so the giant board sits neatly along the back-left side instead of blocking the center of the shop.
3. Verify with `rojo sourcemap` and `rojo build`.

### Result
- Repositioned `Warden Aris` (`X = -185.0, Z = 3095.5, YawDeg = 18.0`) and shifted `OutlawBountyBoard` (`LocalOffset = (-3.2, 0, 4.5)`) so the NPC stands completely unobstructed facing the front entrance.
- Verified `rojo sourcemap` (exit `0`) and `rojo build` (exit `0`).

## [gemini] 2026-12-29 - Faster Loading Terminal Typing + Rendering Trees Gate Before 100% [DONE]
### Goal
1. Speed up the terminal typewriter transition in `src/replicatedFirst/LoadingScreen.client.luau` using frame-paced multi-char stepping with adaptive queue catch-up so terminal output stays synchronized with every loading phase.
2. Publish tree/foliage readiness attributes from `src/client/survival/ProceduralFoliageClient.luau` (`SurvivalFoliageReady`, `SurvivalFoliageLoaded`, `SurvivalFoliageTotal`, with accelerated chunk streaming while loading) and `src/client/survival/ForestCullingClient.luau` (`SurvivalForestCullingReady`).
3. Add a `Rendering trees...` stage in `src/replicatedFirst/LoadingScreen.client.luau` before 100% so the loading screen waits until nearby trees & foliage finish rendering (with safe fallback timeout) before reaching 100% and fading out.
4. Verify with `rojo sourcemap`, `rojo build`, and static Luau guardrails.

### Result
- Upgraded `appendLoadingLog` in `src/replicatedFirst/LoadingScreen.client.luau` to frame-paced multi-character typing (`5` chars/frame idle, `10`..`18` chars/frame when queued) + `waitForTerminalCatchUp(0.35)` before fadeout.
- Published `SurvivalFoliageReady`/`SurvivalFoliageLoaded`/`SurvivalFoliageTotal` in `src/client/survival/ProceduralFoliageClient.luau` (with boosted chunk streaming while `BeyondTheWallLoading == true`) and `SurvivalForestCullingReady` in `src/client/survival/ForestCullingClient.luau`.
- Added Stage 5 `Rendering trees...` (`84%` -> `95%`) in `LoadingScreen.client.luau` waiting for server forest version, forest culling init, and nearby foliage chunks before reaching `100%` (`Ready`).
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), and `ALL_GUARDRAILS_PASS=True`.

## [gemini] 2026-12-29 - Full English Localization & Remove UI Gibberish (SHD/ISAC/JAKSEL/Slash Clutter) [DONE]
### Goal
1. Translate all remaining Indonesian UI, tutorial, combat, and system strings across `src/` into clean, natural English.
2. Remove nonsensical tactical gibberish (`SHD RADAR // JAKSEL`, `ISAC // ARMOR_TRIAGE`, `ISAC_EVADE`, `// SHD SECTOR NODE`, `SHD`, `//` separator clutter) across Minimap, HUD, Tutorial, Workbench, Missions, and World signage.
3. Verify with `rojo sourcemap`, `rojo build`, static Luau guardrails, and a post-edit Indonesian/gibberish string scan.

### Result
- Translated all Indonesian UI, onboarding/tutorial, duel callout, drag-drop, kick/warning, and highway sign copy across 30 Luau files into clean English.
- Stripped nonsensical `SHD RADAR // JAKSEL`, `ISAC // ARMOR_TRIAGE`, `ISAC_EVADE`, `ISAC // 00m`, `// SHD SECTOR NODE`, `SHD` prefixes, and `//` slash clutter across Minimap, Tactical Map, Limb HUD, Monster HUD, Waist HUD, Party HUD, Reticle, Missions, Workbench, and Ending Cinematic.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), static Luau guardrails (`ALL_GUARDRAILS_PASS=True` across all 30 files), and post-edit string audit (`LEFTOVER_HITS=0`).

## [gemini] 2026-12-29 - Complete Crafting & Upgrade 3D Tutorial + Fix Workbench Instant Auto-Close Bug [DONE]
### Goal
1. Sync `ShdWorkbenchOpen` and `SelectedWorkbenchCategory` attributes on `LocalPlayer` inside `src/client/survival/WorkbenchClient.luau`, and fix the critical `isOtherModalOpen` bug where `WorkbenchClient` saw its own `ShdTerminalOpen = true` and instantly closed `ShdArtisanWorkbenchGui` on the next frame after pressing `[E]`.
2. Add `WorkbenchCategoryGuides` covering all 7 crafting modes (`special`, `weapons`, `ammo`, `gadgets`, `upgrades`, `smelt`, `mold`) in `src/shared/survival/TutorialConfig.luau`, with bottom-center card placement so `WbLeftRail` (left), 3D weapon preview (center), and `WbRightCard` (right) stay 100% unobstructed.
3. Wire `SelectedWorkbenchCategory` & `ShdWorkbenchOpen` listeners in `src/client/TutorialHud.client.luau` so opening Workbench / Smelter / Molding Press or clicking `[1] SPECIAL` .. `[5] UPGRADE 3D` immediately updates the Coach Card & 1:1 Direct In-UI Pointer.
4. Verify with `rojo sourcemap`, `rojo build`, static Luau guardrails, and live Studio `F5` screenshots with the Crafting Workbench ACTUALLY OPEN (`[1] SPECIAL` and `[5] UPGRADE 3D`).

### Result
- Fixed root-cause bug in `WorkbenchClient.luau` (`isOtherModalOpen` now ignores `ShdTerminalOpen` when `ShdWorkbenchOpen == true`), so pressing `[E]` at the Artisan Workbench, Smelter, or Molding Press reliably opens and stays open.
- Added `WorkbenchCategoryGuides` (all 7 crafting/refinery/upgrade tabs) and `BottomCenter` workbench card anchor in `TutorialConfig.luau` and `TutorialHud.client.luau`.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), static Luau guardrails (`ALL_GUARDRAILS_PASS=True`), and live F5 Studio playtest screenshots confirming both `[1] SPECIAL` and `[5] UPGRADE 3D` open cleanly with the Tutorial Coach Card visible at Bottom-Center.

## [gemini] 2026-12-29 - Complete In-UI Tutorial Guides for ALL Screens (Armor, Inventory, Stats, Mastery, Squad, Settings, 3-Step Crafting, 2-Step Map) [DONE]
### Goal
1. Wire `SelectedTerminalTab`, `SelectedInventoryBagTab`, and `InventoryBagTabBar` in `src/client/LimbHUD.luau`, plus `TacticalMapWaypointBtn` in `src/client/ui/ShdTacticalMapClient.luau`.
2. Add full tab-aware tutorial guides (`TerminalTabGuides`, `InventoryBagGuides`) + 3-part Crafting walkthrough (`CategoryTabs` -> `WbLeftRail` -> `PrimaryForgeActionBtn`) + 2-part Map walkthrough (`TopFilterRibbon` -> `TacticalMapWaypointBtn`) in `src/shared/survival/TutorialConfig.luau`.
3. Update `src/client/TutorialHud.client.luau` so switching ANY tab in Menu Karakter (`ARMOR`, `INVENTORY` + sub-tabs `Weapons`/`Loot`/`Items`, `STATS`, `MASTERY` + 5 classes, `SQUAD`, `SETTINGS`) or opening Workbench / Map immediately updates both the Coach Card and the 1:1 Direct In-UI Pointer highlight & bouncing arrow!
4. Verify with `rojo sourcemap`, `rojo build`, static Luau guardrails, and live Studio `F5` screenshots across Inventory, Crafting Workbench, and Map!

### Result
- Wired `SelectedTerminalTab`, `SelectedInventoryBagTab`, `InventoryBagTabBar` (`LimbHUD.luau`), and `TacticalMapWaypointBtn` (`ShdTacticalMapClient.luau`).
- Added complete tab-aware guides (`TerminalTabGuides`, `InventoryBagGuides`, `MasteryClassGuides`) + 3-step Crafting Workbench walkthrough + 2-step Tactical Map walkthrough in `TutorialConfig.luau` and `TutorialHud.client.luau` (including `GuiService:GetGuiInset()` alignment for `IgnoreGuiInset=true` ScreenGuis and context-aware close labels `TUTUP [M]`/`[E]`/`[TAB]`).
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), static Luau guardrails (`ALL_GUARDRAILS_PASS=True`), and live F5 Studio screenshot verifying exact 3D SurfaceGui highlight on `RESERVE WEAPONS | MONSTER LOOT | MEDS & ITEMS`.

## [gemini] 2026-12-29 - Direct In-UI SurfaceGui Highlight + Pointer Arrows & Dynamic Per-Class Mastery Explanations [DONE]
### Goal
1. Name key interactive elements in `src/client/ui/limb/ShdMasteryWeb.luau` (`MasteryTrackTabs`, `MasteryTrackBtn_*`, `MasteryRespecBtn`, `MasteryInspectorPanel`, `MasteryUnlockActionBtn`) and sync `SelectedMasteryTrack` attribute on `LocalPlayer` whenever a class tab is selected.
2. Add `MasteryClassGuides` (detailed explanations for `Breaker`, `Medic`, `Scout`, `Warden`, `Artisan`) and direct UI target names to `src/shared/survival/TutorialConfig.luau`.
3. Upgrade `src/client/TutorialHud.client.luau` to attach a real pulsing orange border + bouncing `"KLIK DI SINI"` arrow directly onto the actual `GuiObject` inside `SurfaceGui`/`ScreenGui` (100% exact 3D perspective & pixel alignment, zero screen-ratio guesswork) and dynamically display the selected class's full guide whenever the player clicks `BRE`, `MED`, `SCO`, `WAR`, or `ART`.
4. Verify with `rojo sourcemap`, `rojo build`, static Luau guardrails, and live Studio `F5` screenshot.

### Result
- Named key interactive nodes in `src/client/ui/limb/ShdMasteryWeb.luau` and synced `SelectedMasteryTrack` on `LocalPlayer`.
- Added `MasteryClassGuides` for all 5 classes (`Breaker`, `Medic`, `Scout`, `Warden`, `Artisan`) and `DirectUiTargetName` mappings in `src/shared/survival/TutorialConfig.luau`.
- Upgraded `src/client/TutorialHud.client.luau` with `updateDirectUiPointer` (parents pulsing orange border + bouncing `"KLIK CLASS DI SINI"` arrow directly into the target's host `SurfaceGui`/`ScreenGui` with exact tight child bounding box) and live `SelectedMasteryTrack` listener.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), static Luau guardrails (`ALL_GUARDRAILS_PASS=True`), and live F5 Studio screenshot confirming exact 3D perspective-aligned highlight tightly hugging all 5 Mastery class buttons.

## [gemini] 2026-12-29 - Clean Natural Tutorial Copy (Zero Jargon) + Detailed 3-Part Mastery System Walkthrough [DONE]
### Goal
1. Strip all robotic/cringey jargon (`SHD ONBOARDING`, `SHD Terminal Aktif`, `PANEL SHD TERMINAL`, `AGEN BARU TERDETEKSI`, `//`) from `src/shared/survival/TutorialConfig.luau` and `src/client/TutorialHud.client.luau`, replacing with clear, natural Indonesian copy.
2. Add a detailed 3-part interactive in-menu walkthrough (`ModalSteps`) for the Mastery system inside Menu Karakter (`[Tab]`): (1) 5 Mastery Tracks (`BRE/MED/SCO/WAR/ART`), (2) Skill Tree nodes, MP & Track Level prerequisites, and (3) Detail Panel, Keystone slots (`KS 0/2`), `RESPEC MP`, and `STATS (+5 SP)`.
3. Verify with `rojo sourcemap`, `rojo build`, static Luau guardrails, and live Roblox Studio `F5` playtest screenshot.

### Result
- Removed all jargon across `TutorialConfig.luau` and `TutorialHud.client.luau`, replaced with clean natural Indonesian copy, expanded description height (`88px`), and added a 3-part interactive Mastery walkthrough (`ModalSteps` with `SEBELUMNYA` / `LANJUT (2/3 -> 3/3)`).
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), static Luau guardrails (`ALL_GUARDRAILS_PASS=True`), and live F5 Studio playtest screenshot showing the spotlight aligned exactly over `BRE | MED | SCO | WAR | ART` with zero clipped text.

## [gemini] 2026-12-29 - Real In-Game Tutorial Screenshot Assets + In-Modal Coaching (SHD Terminal, Workbench, Tactical Map) [DONE]
### Goal
1. Upload 7 real 16:9 in-game screenshots captured from Roblox Studio F5 (`assets/ui/tutorial_screenshots/`) to Roblox Open Cloud as `Image` assets and wire every `ScreenshotAssetId` in `src/shared/survival/TutorialConfig.luau`.
2. Upgrade `src/client/TutorialHud.client.luau` (`DisplayOrder = 45`) so the Tutorial Coach Card and pulsing orange Spotlight Ring stay visible and guide the player INSIDE modal screens (SHD 3D Character Terminal `[Tab]`, Artisan Workbench `[E]`, and 4K Tactical Map `[M]`) without dimming/blocking clicks, and advance Step 2 after closing the Terminal rather than hiding the coach.
3. Verify with `rojo sourcemap`, `rojo build`, static Luau guardrails, and live Roblox Studio `F5` screenshot verification inside the SHD Terminal!

### Result
- Captured, center-cropped to 16:9 (`800x450` PNG), and uploaded all 7 real in-game tutorial screenshots via official Roblox Open Cloud Assets v1 (`--type Image`): Stage 1 (`107173387885880`), Stage 2 (`82755575821023`), Stage 3 (`111132074467513`), Stage 4 (`123189249166853`), Stage 5 (`88643808106563`), Stage 6 (`136847716693824`), Stage 7 (`80430440129309`), saved in `assets/ui/tutorial_screenshots/manifest.json` and wired into `src/shared/survival/TutorialConfig.luau`.
- Upgraded `src/client/TutorialHud.client.luau` (`DisplayOrder = 45`) with `ModalCoachOverride` support so the Coach Card and non-blocking pulsing orange Spotlight Ring stay active inside SHD Terminal `[Tab]`, Artisan Workbench `[E]`, and 4K Tactical Map `[M]`.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), static Luau guardrails (`ALL_GUARDRAILS_PASS=True`), and live Roblox Studio `F5` playtest screenshots confirming real Open Cloud images inside the Coach Card and pixel-aligned spotlight over `STATS +5 SP | MASTERY 3 MP` inside the SHD Terminal.

## [gemini] 2026-12-29 - Complete Flowing Onboarding Tutorial (Welcome Popup + 7-Step Mechanics Tour + 3D Path Tracker) [DONE]
### Goal
1. Upgrade `src/shared/survival/TutorialConfig.luau` with a complete, flowing 7-step onboarding tour covering all core mechanics (Medical Triage, SHD Terminal & Perks, 3-Stage Crafting Forge, Locomotion/Quick Dodge & North Gate, Melee/Firearms/For Honor Duel, Focus Scan & Monster Hunting/Salvage, and Tactical Map & Deploy) with exact Safe Shelter / Ring 1 3D target coordinates, arrival radii, and welcome modal copy.
2. Upgrade `src/server/survival/TutorialService.luau` so every newly joined player (`TutorialCompleted == false`) automatically receives the Welcome Popup (`WelcomePending = true`), supports client-reported arrival/interaction events (`StepReached`, `StartTutorial`, `DismissWelcome`), and awards completion cleanly.
3. Upgrade `src/client/TutorialHud.client.luau` with:
   - Immediate SHD Welcome Popup modal on join (`Halo, Selamat Datang di Beyond the Wall!`) with 44px `MULAI TUTORIAL` & `LEWATI` buttons.
   - True 3D Ground-Hugging Path Tracker (`PathfindingService` + terrain-snapped animated orange `Beam` trail + floating directional chevron nodes + pulsing 3D ground beacon ring + distance `BillboardGui`).
   - Clear non-blocking floating coach card with step progress, keycap hint, auto-arrival detection, and `HIDE`/`SHOW` toggle.
4. Verify with `rojo sourcemap`, `rojo build`, static Luau guardrails, and live Roblox Studio `F5` playtest with screenshots via MCP.

### Result
- Upgraded `src/shared/survival/TutorialConfig.luau`, `src/server/survival/TutorialService.luau`, and `src/client/TutorialHud.client.luau` with immediate new-player Welcome Popup, 7 flowing mechanics steps, and a true 3D ground-hugging `PathfindingService` + raycast-snapped glowing orange trail with chevrons, destination beacon ring, pillar, and live distance `BillboardGui`.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), static Luau guardrails (`ALL_GUARDRAILS_PASS=True` across all 3 files), and live Roblox Studio `F5` playtest via MCP with 5 screenshots captured across Welcome Popup, Step 1 Triage 3D Trail, Step 3 Crafting Card, Step 4 Long 3D Path Tracker to North Gate, and Step 7 Tactical Map Spotlight & Deploy.

## [gemini] 2026-12-29 - Standardize All Weapon Recipes to 3-Stage Processed Materials [DONE]
### Goal
1. Update all remaining `[2] Firearms & Blades` recipes in `src/shared/survival/WorkbenchConfig.luau` (`Craft_TacticalCombatKnife`, `Craft_TacticalHatchet`, `Craft_BlockSMG`, `Craft_BlockShotgun`, `Craft_FrontierRifle`, `Craft_HeavySniper`) so every weapon requires processed Stage 1/2 materials (`DistilledBioResin_R1`, `MoltenScrapAlloy_R2`, `RefinedBioPolymer_R2`, `MoldedWeaponBlank_R2`, `StabilizedReactorCell_R2`) instead of raw scrap.
2. Verify with `rojo sourcemap`, `rojo build`, and static Luau guardrails.

### Result
- Updated all 6 remaining weapon recipes in `src/shared/survival/WorkbenchConfig.luau` to follow the 3-stage Smelt/Distill -> Mold Casting -> Forge pipeline with progressive tiers from `TacticalCombatKnife` to `HeavySniper`.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), and static Luau guardrails (`GUARDRAILS_PASS=True`).

## [gemini] 2026-12-29 - Import ScrapGreatHammer 3D Model + PBR Maps & Add Workbench Crafting Recipe [DONE]
### Goal
1. Upload `ScrapGreatHammer.glb`, `ScrapGreatHammer_Albedo_512.png` (Decal), and 4-map 1K PBR textures (`Albedo`, `Normal`, `Metallic`, `Roughness`) via Roblox Open Cloud Assets API.
2. Register `ScrapGreatHammer` in `src/shared/WeaponAssets.luau`, `src/shared/PbrSurfaceAppearances.model.json`, and `src/server/survival/CloudModelLoader.luau`.
3. Add `ScrapGreatHammer` melee preset (`BladeLengthStuds = 4.6`, high `TearPower`, heavy knockback) in `src/shared/survival/MeleeConfig.luau`, 3D tool builder & grip/attachment metrics in `src/server/survival/MeleeService/WeaponBuilder.luau`, preload/preview in `src/server/survival/MeleeService/init.luau`, and melee blade checks in `src/server/LimbHealthService/init.luau` & `src/shared/HitReactionController/TraumaHelpers.luau`.
4. Add `ScrapGreatHammer` to `src/shared/survival/BackpackConfig.luau`, Workbench crafting recipe (`Craft_ScrapGreatHammer`) in `src/shared/survival/WorkbenchConfig.luau`, and SHD UI mappings in `src/client/ui/ShdUiTheme.luau`, `src/client/ui/ShdWeaponStripClient.luau`, and `src/client/survival/WorkbenchClient.luau`.
5. Verify with `rojo sourcemap`, `rojo build`, and static Luau guardrails.

### Result
- Uploaded `ScrapGreatHammer.glb` (`74135745250975`), `ScrapGreatHammer_Albedo_512.png` Decal (`86149891390196`), and 1K 4-map PBR Images (`Albedo: 120255456272841`, `Normal: 86817922627419`, `Metalness: 117132224673365`, `Roughness: 130384342358058`) via official Roblox Open Cloud Assets API.
- Registered assets in `src/shared/WeaponAssets.luau`, `src/shared/PbrSurfaceAppearances.model.json`, and `src/server/survival/CloudModelLoader.luau`.
- Wired `ScrapGreatHammer` melee stats (`BladeLengthStuds = 4.6`, `LimbDamage = 24`, `VitalityDamage = 12`, `TearPower = 38`, `RangeStuds = 8.4`, `KnockbackSpeed = 10.5`) in `src/shared/survival/MeleeConfig.luau`, 3D tool builder & grip alignment from `ScrapGreatHammer_metrics.json` in `src/server/survival/MeleeService/WeaponBuilder.luau`, preload/preview in `src/server/survival/MeleeService/init.luau`, and melee checks in `src/server/LimbHealthService/init.luau` & `src/shared/HitReactionController/TraumaHelpers.luau`.
- Added `ScrapGreatHammer` to `src/shared/survival/BackpackConfig.luau`, Workbench crafting recipe `Craft_ScrapGreatHammer` following the 3-stage processed material pipeline (`2x MoldedWeaponBlank_R2`, `1x MoltenScrapAlloy_R2`, `1x RefinedBioPolymer_R2`, `+85 Artisan XP`) in `src/shared/survival/WorkbenchConfig.luau`, and SHD UI (`ShdUiTheme.luau`, `ShdWeaponStripClient.luau`, `WorkbenchClient.luau`).
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), `JSON_VALID=True`, and `ALL_GUARDRAILS_PASS=True` across all 12 Luau files. Live Studio `F5` playtest awaits user verification.

## [gemini] 2026-12-29 - Standing Shelter Shopkeeper NPCs, 3D AR Shoulder Dialogue, 3D AR Quartermaster Store (Option 1 + Qty Stepper), & Waist HUD Max-Size Clamp [DONE]
### Goal
1. Create `src/shared/survival/ShelterStoreConfig.luau` defining 9 standing Shelter Shopkeeper NPCs (names, roles, coordinates, greetings, intel quotes) and a rich, varied 13-item store catalog (Ammo, Suppressor Kit, Stormburst EMP Bomb, Acid Vial, Decoy Can, Free Meds, Full Limb Surgery, Emergency Scrap Bundle, Propellant & Alloy Pack, Clear Wanted Amnesty, Bank Loot, Sell Trophy, Patrol Stipend) with `x1`/`x2`/`x3` quantity support.
2. Create `src/server/survival/ShelterStoreService.luau` spawning 9 stationary Shopkeeper NPCs (pinned via `AlignPosition` + `AlignOrientation` without anchoring `HumanoidRootPart`) with `[E]` talk prompts and authoritative purchase/service validation, and add `BountyCrimeService.ClearWantedBounty` + wire into `SurvivalBootstrap.luau`.
3. Create `src/client/ShelterStoreClient.client.luau` using `ShdHoloPlane3D`:
   - Initial **3D AR Shoulder Dialogue** tethered to the NPC's shoulder with max-size clamp so it never oversizes on zoom-out (`OPEN STORE`, `ASK INTEL`, `LEAVE`).
   - Full **3D AR Quartermaster Store Terminal** (Option 1 grid + Option 3 `x1`/`x2`/`x3` qty stepper, category tabs, live Gold wallet, dynamic NPC dialogue reactions).
4. Clamp `ShdWaistHudClient.luau` max size on camera zoom-out so the 3D Waist HUD never looks oversized when zoomed far out.
5. Verify with `rojo sourcemap`, `rojo build`, and static Luau guardrails.

### Result
- Created `src/shared/survival/ShelterStoreConfig.luau`, `src/server/survival/ShelterStoreService.luau`, and `src/client/ShelterStoreClient.client.luau`; added `BountyCrimeService.ClearWantedBounty`, wired `ShelterStoreService.Start` in `SurvivalBootstrap.luau`, and clamped `ShdWaistHudClient.luau` max 3D plane size on camera zoom-out.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), and static Luau guardrails (`ALL_GUARDRAILS_PASS=True` across all 6 files). Live Studio `F5` / Roblox Client test awaits user verification.

## [gemini] 2026-12-29 - Polish Tactical Map Icons, Add 9 Safe Shelter Shop Markers, & Align Inspector UI/UX to SHD Theme (Option 1) [DONE]
### Goal
1. Add all 9 Safe Shelter shops & stations to `POIS` in `src/client/ui/ShdTacticalMapClient.luau` with a dedicated `SHOP` (`SHELTER SHOPS`) filter category.
2. Replace generic circular dot markers across all POIs with polished Option 1 **SHD Tactical Badges** (rounded obsidian badges with crisp colored borders, unique geometric glyphs per `IconKind`, hover/selected states, and zoom-adaptive anti-overlap labels), plus upgraded Minimap mini-badges.
3. Polish `FloatingLeftInspector` layout to match `ShdUiTheme` / Inventory UI consistency (`13-14px` readable copy, crisp borders, separated info card, and `44px` tap-target buttons).
4. Verify with `rojo sourcemap`, `rojo build`, and static Luau guardrails.

### Result
- Added all 9 Safe Shelter shops (`Munitions Shop`, `Tactical Ordnance`, `Salvage & Trophy Exchange`, `West Triage Clinic`, `South Apothecary`, `West Weaponsmith`, `Central Market Forge`, `SHD Tactical Armory`, `Wall Warden HQ`) to `POIS` with a dedicated `SHOP` (`SHOPS`) filter tab.
- Replaced generic 16px dots across all Big Map POIs with Option 1 SHD Tactical Badges (`buildShdTacticalGlyph` rendering unique geometric glyphs per icon kind inside `26x26`/`32x32` rounded obsidian badges with hover/selected halos and zoom-adaptive anti-overlap labels), and upgraded Minimap blips to crisp mini badges (`+`, `$`, `A`, `B`, `F`, `P`, `W`).
- Polished `FloatingLeftInspector` to match `ShdUiTheme` / Inventory UI (`304x258` desktop, crisp border + 4px left accent, `13-14px` body text, separated `SERVICES` / `LOOT` card, and `44px` `SET WAYPOINT [F]` & `CLEAR` buttons).
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), valid UTF-8, and static Luau guardrails (`strict=True`, `0 Motor6D`, `0 .C0/.C1`, `0 MaxTorque = 0`, `0 HumanoidRootPart.Anchored = true`, `0` em dash). Live Studio `F5` / Roblox Client test awaits user verification.

## [gemini] 2026-12-29 - Material Source Tooltips + Messy Scattered Scrap Piles (Random Loot & Spawn Rules) [DONE]
### Goal
1. Update `OriginHint` in `src/shared/survival/BackpackConfig.luau` for all scrap materials so tooltips clearly explain where every crafting material drops.
2. Add an interactive floating hover tooltip (plus mobile tap-to-expand badge `[?]`) for crafting materials in `src/client/survival/WorkbenchClient.luau`, and surface `OriginHint` in `src/client/ui/limb/ShdInventoryView.luau` and `src/client/LimbHUD.luau`.
3. Overhaul `src/server/survival/SalvageScoutService.luau`:
   - Replace boxy salvage crates with procedural **messy scattered scrap metal piles** (7-11 randomized rusted pipes, bent metal plates, broken girders, and hardware parts per pile).
   - Randomize loot contents per search (1-3 randomized drops across scrap & rare bonus pools).
   - Scatter piles randomly across the map with strict spawn rules: **never underwater / near water level**, **never in/near Ring 3 Volcanic Ground Zero or lava/basalt**, and **never inside Safe Shelter**. Also purge any prebuilt crates in forbidden zones and upgrade valid prebuilt crates to messy scrap piles.
4. Verify with `rojo sourcemap`, `rojo build`, and static Luau guardrails.

### Result
- Updated scrap material `OriginHint` entries in `src/shared/survival/BackpackConfig.luau`.
- Added floating hover `MaterialSourceTooltip` (auto viewport-clamped, Tier/Kind/Owned/Sell/Where-to-get/Description) + `[?]` badge + mobile tap-to-expand in `src/client/survival/WorkbenchClient.luau`, and surfaced material drop sources in `src/client/ui/limb/ShdInventoryView.luau` and `src/client/LimbHUD.luau`.
- Overhauled `src/server/survival/SalvageScoutService.luau`: replaced boxy crates with `buildMessyScrapPileVisual` (8-12 randomized rusted girders, pipes, bent plates, and hardware scraps per pile, `CanCollide=false`), randomized loot contents (`rollRandomizedScrapBundle` yielding 1-3 randomized drops), and enforced `isForbiddenScrapPosition` across 36 randomly scattered Ring 1 & Ring 2 piles plus legacy prebuilt cleanup (strictly excluding Safe Shelter, underwater/water level + 4.5s, and Ring 3 Volcanic crater/lava/basalt).
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), and static Luau guardrails (`ALL_GUARDRAILS_PASS=True` across all 5 files). Live Studio `F5` / Roblox Client playtest awaits user verification.

## [gemini] 2026-12-29 - Redesign Tutorial HUD to Option 1 (SHD Tactical Spotlight Coach) [DONE]
### Goal
1. Upgrade `src/shared/survival/TutorialConfig.luau` with per-stage example screenshot slots (`ScreenshotAssetId`, `ScreenshotCaption`), action keycap metadata, dynamic `PlayerGui` spotlight targets (`SpotlightGuiName`, `SpotlightElementName`, fallback anchor), and 3D world guide keywords.
2. Redesign `src/client/TutorialHud.client.luau` based on approved Option 1 (`SHD Tactical Spotlight Coach`):
   - 4-panel non-blocking dark scrim cutout + pulsing orange spotlight ring + directional arrow tag tracking real HUD elements (`ShdWeaponStripMobileHUD`, `ShdExtractionGadgetHud`, `ShdArtisanWorkbenchGui`, `ShdTacticalMinimapHUD`).
   - 3D world directional guide (`Beam` + floating marker) pointing to nearby Training Raider, Monster, or Artisan Workbench when present.
   - Floating popup card with 16:9 example screenshot slot (with built-in tactical visual diagram fallback when `ScreenshotAssetId` is empty), keycap action bar, minimize/expand toggle, step progress bar, and 44px action buttons (Desktop & Mobile responsive).
3. Verify with `rojo sourcemap`, `rojo build`, and static Luau guardrails.

### Result
- Upgraded `src/shared/survival/TutorialConfig.luau` with `ScreenshotAssetId`, `ScreenshotCaption`, `DiagramKind`, `ActionKeyBadge`, `ActionHintText`, `SpotlightGuiName`/`SpotlightElementName` (plus alt/fallback rects), `WorldGuideKeyword`, and `ReadyStage` (Step 4 Tactical Map & Deploy).
- Redesigned `src/client/TutorialHud.client.luau` into Option 1 (`SHD Tactical Spotlight Coach`): 4-panel non-blocking dark scrim cutout (`Active = false` so highlighted HUD buttons remain clickable), pulsing spotlight ring with auto-flipping pointer arrow tag, 3D orange guide `Beam` + floating distance marker to Training Raider / Monster / Artisan Workbench, floating popup card with 16:9 screenshot frame (with tactical diagram fallback), `HIDE` / `SHOW POPUP` minimize pill (auto-minimizes when spawning a combat target), and 44px tap targets.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), and static Luau guardrails (`ALL_GUARDRAILS_PASS=True` across both files). Live Studio `F5` / Roblox Client playtest awaits user verification.

## [gemini] 2026-12-29 - Global Player Data Reset (Bump DataStore Scopes to v2) [DONE]
### Goal
1. Bump `STUDIO_SCOPE`, `LIVE_SCOPE`, and `MOCK_SCOPE` in `src/server/survival/PlayerProfileService.luau` from `v1` to `v2` (`Studio_v2`, `Live_v2`, `Mock_v2`) so every player starts cleanly with fresh starter profile data after publish without destroying legacy `v1` records.
2. Verify with `rojo sourcemap`, `rojo build`, and static Luau guardrails.

### Result
- Bumped `STUDIO_SCOPE` (`Studio_v2`), `LIVE_SCOPE` (`Live_v2`), and `MOCK_SCOPE` (`Mock_v2`) in `src/server/survival/PlayerProfileService.luau` (the sole `DataStoreService` store in the codebase).
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), and static Luau guardrails (`strict=True`, `0 Motor6D`, `0 .C0/.C1`, `0 MaxTorque = 0`, `0 HumanoidRootPart.Anchored = true`, `0` em dash). Live publish & join test awaits user verification.

## [gemini] 2026-12-29 - Fix Published Live Server Stuck at Loading Profile & Last Position [DONE]
### Goal
1. Fix server startup crash in `src/server/survival/SurvivalBootstrap.luau` where `MasteryService.OnProfileChanged(...)` threw `attempt to call a nil value` before `PlayerProfileService.Start(survivalRemotes)` could run, leaving `SurvivalProfileLoaded` unset and stalling `LoadingScreen.client.luau` at Stage 2 (`Loading profile & last position...`).
2. Replace with `MasteryService.RegisterProfileChangedCallback(...)` to match `MasteryService.luau`.
3. Verify with `rojo sourcemap`, `rojo build`, and static Luau guardrails.

### Result
- Fixed `src/server/survival/SurvivalBootstrap.luau` line 312 from `MasteryService.OnProfileChanged(...)` to `MasteryService.RegisterProfileChangedCallback(...)` so `SurvivalBootstrap.Start` completes and starts `PlayerProfileService.Start(survivalRemotes)`.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), and static Luau guardrails (`strict=True`, `0 Motor6D`, `0 .C0/.C1`, `0 MaxTorque = 0`, `0 HumanoidRootPart.Anchored = true`, `0` em dash). Live Roblox publish & join test awaits user verification.

## [gemini] 2026-12-29 - Fix F Flashlight Aim (Shoulder Lamp Rig Only, Decouple UpperTorso/Head/Root) [DONE]
### Goal
1. Remove `HeadIK` (`SHDFlashlightHeadIK`) and `stepTorsoAimPreSimulation` (`UpperTorso.Waist` / `LowerTorso.Root` twist & pitch) from `src/client/survival/ShoulderLightClient.luau` so the player's UpperTorso, LowerTorso, and Head never rotate toward the camera when the F flashlight is active.
2. Drive only the shoulder lamp rig's `SHD_LAMP_ARM_IK_TARGET` orientation (and `SHDShoulderLightAttachment` aligned to `LampLens`/`LampHead`) toward the smoothed camera aim direction.
3. Verify with `rojo sourcemap`, `rojo build`, and static Luau guardrails.

### Result
- Removed `SHDFlashlightHeadIK` (`HeadIK` + `HeadTarget`) and `stepTorsoAimPreSimulation` (`UpperTorso.Waist` and `LowerTorso.Root` twist/pitch) from `src/client/survival/ShoulderLightClient.luau`.
- Updated `stepShoulderLightAim` to orient `SHD_LAMP_ARM_IK_TARGET` in `UpperTorso` local space toward `smoothedDir` so only the shoulder lamp arm rig rotates to follow the camera, and aligned `SHDShoulderLightAttachment` origin to `LampLens.Position`.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), and static Luau guardrails (`ALL_GUARDRAILS_PASS=True`). Live Studio `F5` playtest awaits user verification.

## [gemini] 2026-12-29 - Fase 4: Ground Zero Finale Ending (Extraction Beacon, Apex Boss, Helicopter Evac Cinematic, & Post-Game Summary) [DONE]
### Goal
1. Create `src/shared/survival/EndingConfig.luau` with Ground Zero Beacon coordinates, finale phase constants, reward values (`+500` Breaker & `+500` Scout XP, `WALL BREAKER` title), and remote helpers.
2. Create `src/server/survival/EndingService.luau` building the physical Ground Zero Extraction Beacon (terrain-snapped with sky beam & `ProximityPrompt` gated by `UnlockedRings >= 3`), running the `Idle -> BossFight (Apex CinderGoliath) -> ExtractionIncoming (animated SHD Extraction Helicopter descent) -> CinematicEnding (liftoff + persistent EndingCompleted reward)` state machine without anchoring player `HumanoidRootPart`.
3. Wire `EndingService.Start()` into `src/server/survival/SurvivalBootstrap.luau`.
4. Create standalone `src/client/EndingCinematic.client.luau` driving the crimson Apex alert, radio transmission ticker, widescreen letterbox cinematic camera tracking the helicopter liftoff, dramatic `BEYOND THE WALL` title reveal, and Post-Game Summary card with 44px `CONTINUE FREE ROAM` button.
5. Verify with `rojo sourcemap`, `rojo build`, and static Luau guardrails.

### Result
- Created `src/shared/survival/EndingConfig.luau` and `src/server/survival/EndingService.luau` building the terrain-snapped `GroundZeroExtractionBeacon` (sky beam + `ProximityPrompt` unlocked after Ring 3 clearance), spawning Apex `CinderGoliath`, launching an animated tactical `ShdExtractionHeli` (spinning main/tail rotors + searchlights) upon boss defeat, and persisting `EndingCompleted` + awarding `WALL BREAKER` title & `+1000` Mastery XP (`+500` Breaker / `+500` Scout).
- Wired `EndingService` into `src/server/survival/SurvivalBootstrap.luau` and created standalone `src/client/EndingCinematic.client.luau` with crimson/emerald finale alert banners, widescreen letterbox bars, ember color grade, sweeping crane-orbit `Scriptable` camera tracking helicopter liftoff, timed radio transmissions, `BEYOND THE WALL` gong title reveal, and Post-Game Summary overlay with 44px `CONTINUE FREE ROAM` button.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), and static Luau guardrails (`ALL_GUARDRAILS_PASS=True` across all 4 files). Live Studio `F5` playtest awaits user verification.

## [gemini] 2026-12-29 - Fase 3: Separate Tutorial Place Mode (3 Interactive Stages: Combat, Monster, Crafting) + READY Teleport to Main Map [DONE]
### Goal
1. Create `src/shared/survival/TutorialConfig.luau` with configurable `MainPlaceId`, `TutorialPlaceId`, `ForceTutorialModeInStudio`, `AutoRedirectNewPlayersToTutorial`, 3 interactive stages (`Stage1_CombatDuel`, `Stage2_MonsterHunt`, `Stage3_Crafting`), and remote helpers.
2. Create `src/server/survival/TutorialService.luau` handling:
   - Automatic new-player redirect to `TutorialPlaceId` (when configured & `TutorialCompleted == false`) and Safe Shelter replay entry (with seamless local Studio simulation when `TutorialPlaceId == 0`).
   - 3-stage progression tracking, training target spawners (Bandit / Stalker Monster), and `READY` deploy handler that marks `TutorialCompleted = true` in `MissionService` (DataStore) and teleports to `MainPlaceId` via `TeleportService:TeleportAsync`.
3. Wire `TutorialService` into `src/server/survival/SurvivalBootstrap.luau` (connecting XP/craft/combat progress).
4. Create standalone SHD-styled `src/client/TutorialHud.client.luau` with 3-step progress bar, stage instructions, 44px `READY - DEPLOY` button, and Safe Shelter `TUTORIAL` replay button.
5. Verify with `rojo sourcemap`, `rojo build`, and static Luau guardrails.

### Result
- Created `src/shared/survival/TutorialConfig.luau` and `src/server/survival/TutorialService.luau` supporting both separate-Place Tutorial (`MainPlaceId`/`TutorialPlaceId` + `TeleportService:TeleportAsync` + `Workspace:GetAttribute("IsTutorialPlace")`) and zero-error local Studio simulation, with 3 interactive stages (Combat/Duel, Monster Hunt/Focus Scan, Workbench/Crafting), training target spawning, and persistent `TutorialCompleted` save via `MissionService`.
- Wired `TutorialService` into `src/server/survival/SurvivalBootstrap.luau` and created standalone SHD-styled `src/client/TutorialHud.client.luau` with 3-step progress pills, 44px `SPAWN TARGET` / `READY - DEPLOY` buttons, and Safe Shelter `TRAINING GROUND` replay button.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), and static Luau guardrails (`ALL_GUARDRAILS_PASS=True` across all 4 files). Live Studio `F5` playtest awaits user verification.

## [gemini] 2026-12-29 - Fase 2: Sequential Map Lock/Blur (Ring 1 -> 2 -> 3), Mission System, & Organic City-District Map Borders [DONE]
### Goal
1. Create `src/shared/survival/MissionConfig.luau` & `src/server/survival/MissionService.luau` for sequential Zone-Unlock Missions (`SafeShelter` open -> `M1_Ring1Recon` unlocks Ring 1 -> `M2_Ring2Frontier` unlocks Ring 2 -> `M3_Ring3GroundZero` unlocks Ring 3 & prepares Phase 4 Finale), plus persistent `TutorialCompleted` / `EndingCompleted` flags.
2. Wire `MasteryService.SetXpListener` + `ZoneChanged` tracking into `MissionService`, persist mission & map-unlock state in `PlayerProfileService.luau`, and start `MissionService` in `SurvivalBootstrap.luau`.
3. Upgrade `src/client/ui/ShdTacticalMapClient.luau`:
   - Replace straight horizontal Ring border lines and boxy Smuggler Camp border with **organic city-district border contours** (multi-vertex polygonal municipal boundary polylines with dash-dot cartography styling, outer halo, and district node ticks).
   - Add **Map Lock / Fog-of-War Blur overlays** on both Big Map and Minimap for locked Rings (`SurvivalUnlockedRings < ring`), hiding locked POIs and fading smoothly via `TweenService` when unlocked.
4. Create standalone SHD-styled `src/client/MissionTracker.client.luau` showing active mission objective, progress bar, unlock reward, and animated `SECTOR UNLOCKED` banner.
5. Verify with `rojo sourcemap`, `rojo build`, and static Luau guardrails.

### Result
- Created `src/shared/survival/MissionConfig.luau` and `src/server/survival/MissionService.luau` with sequential Ring 1 -> 2 -> 3 unlock missions, uncharted-ring physical-entry danger warnings, and DataStore persistence wired via `PlayerProfileService.luau`, `MasteryService.SetXpListener`, and `SurvivalBootstrap.luau`.
- Upgraded `src/client/ui/ShdTacticalMapClient.luau` with `drawCityBorderPolyline` + `buildOrganicBorderPoints` (organic municipal city-district contours with dash-dot-dash cartography, outer halo, and bend nodes for Ring 3, Ring 2, Smuggler Camp, and Safe Shelter) and `buildRingFogOverlays` (frosted dark lock/blur overlays + `[LOCKED]` badges + smooth `TweenService` unlock fade + locked POI hiding on both Big Map & Minimap).
- Created standalone SHD-styled `src/client/MissionTracker.client.luau` showing live objective, progress bar, unlock reward, and animated `MAP INTEL DECRYPTED` banner.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), and static Luau guardrails (`ALL_GUARDRAILS_PASS=True` across all 7 files). Live Studio `F5` playtest awaits user verification.

## [gemini] 2026-12-29 - Fase 1: Persistent Squad (OFFLINE Status & DC Rejoin), SHD Squad HUD with Avatars, & Uniform Enemy Red-Circle Markers [DONE]
### Goal
1. Upgrade `PartyConfig.luau` & `PartyService.luau` so squads are persistent on disconnect: disconnected teammates remain in the squad roster marked `OFFLINE`, auto-reconnect if they rejoin the same server, and receive a cross-server `REJOIN SQUAD` prompt (`MemoryStoreService` + `TeleportToPlaceInstance`) if they log into another server while teammates are still active.
2. Upgrade `PartyHudClient.luau` in matching SHD UI theme (`ShdUiTheme`):
   - `IN SQUAD` persistent HUD roster with player headshot avatars (`GetUserThumbnailAsync`), live HP bars, and dimmed `OFFLINE` state for disconnected members.
   - Ally 3D overhead marker with cyan chevron, player headshot avatar, name, and HP bar.
   - Uniform red-circle 3D overhead marker for all non-squad / other-squad players.
   - `REJOIN SQUAD` banner (44px tap targets) for cross-server DC rejoin.
3. Sync Squad (cyan) and Other-Squad (uniform red circle) markers onto both Minimap and Big Map in `ShdTacticalMapClient.luau`.
4. Verify with `rojo sourcemap`, `rojo build`, and static Luau guardrails.

### Result
- Upgraded `PartyConfig.luau` & `PartyService.luau` to track squad members by `UserId` persistently on disconnect (`IsOnline = false`, leader failover to first online member, same-server auto-reconnect, and `MemoryStoreService` + `TeleportToPlaceInstance` cross-server `RejoinOffer`).
- Upgraded `PartyHudClient.luau` with SHD-styled `IN SQUAD` roster HUD featuring cached `GetUserThumbnailAsync` profile headshots, live HP bars, `OFFLINE // SAVED IN SQUAD` state, upgraded ally 3D chevron with headshot avatar, uniform red-circle 3D marker (`ShdEnemyCircleMarker`) for all non-squad players, and `RejoinSquadBanner` (44px tap targets).
- Added live cyan diamond squad blips (with edge-clamping on Minimap + display name on Big Map) and uniform red-circle enemy blips to `ShdTacticalMapClient.luau`.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), and static Luau guardrails (`ALL_GUARDRAILS_PASS=True` across all 4 files). Live 2-player Studio test awaits user verification.

## [gemini] 2026-12-29 - Fix Dual Katana (and Special Weapons) Remote Player Offhand & Animation Replication [DONE]
### Goal
1. Fix missing offhand katana (`EquippedOffhandKatana`) when other players view a player holding `TwinKatanas`.
2. Fix missing hold poses, combo animations (`TK_1`/`TK_2`/`TK_3`), Ground Slam, Air Dive, and weapon skill animations (plus trails, slash wave VFX, and swing SFX) when other players view a player using `TwinKatanas` (and all 4 `WeaponsController` special weapons).
3. Add a validated `WeaponAction` RemoteEvent relay in `src/server/WeaponService/init.server.luau`, fire action state from `AttackRunner.luau` / `WeaponSkills.luau`, and create `src/shared/WeaponsController/RemoteObserver.luau` wired in `src/client/WeaponClient.client.luau`.
4. Verify with `rojo sourcemap`, `rojo build`, and static Luau guardrails.

### Result
- Created `src/shared/WeaponsController/RemoteObserver.luau` to watch all remote players' characters, attach/clean up `EquippedOffhandKatana` (with streaming retry when `LeftHand` loads in), drive `PoseDriver` hold/walk/combat/blend-out poses on `AnimationConstraint.Transform`, and render remote slash waves, trails, and swing audio.
- Added rate-limited, validated `WeaponAction` RemoteEvent relay in `src/server/WeaponService/init.server.luau` and wired `WeaponController`, `AttackRunner`, and `WeaponSkills` to broadcast `combo`, `slamStart`, `diveStart`, `diveLand`, `skillStart`, `skillCast`, and `cancel`.
- Wired `RemoteObserver.start()` in `src/client/WeaponClient.client.luau`.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), and static Luau guardrails (`ALL_GUARDRAILS_PASS=True` across all 6 files). Live 2-player Studio test remains pending user verification.

## [gemini] 2026-12-29 - Full-Map Native Haptic Integration (UI Buttons, Duel, Melee, Pistol, Survival, Monster, Locomotion) [DONE]
### Goal
1. Expand `web-apps/hd-rumble-lab/presets.js` and `src/shared/HapticPresets.luau` with 6 dedicated UI & gameplay tactile presets (`UITap`, `UIConfirm`, `DodgeWhoosh`, `FocusScanPulse`, `LandImpact`, `FootstepSoft`, total 20 presets).
2. Create standalone `src/client/HapticMapIntegration.client.luau` (`--!strict`) hooking every `GuiButton` in `PlayerGui`, all `SurvivalRemotes` (`DuelEvent`, `MeleeVisual`, `MonsterEvent`, `ZoneChanged`), `CharacterRemotes` (`PistolVisual`, `BulletHit`, `LimbHit`), character attributes (`MedicalActionSeq`, `LimbSevered`, `LimbStatus`, `ALSStepCount`, `ALSSprinting`), low-HP heartbeat loop, and `Humanoid` landing impact without modifying files claimed by other agents.
3. Verify with `rojo sourcemap`, `rojo build`, Luau static guardrails, `node --check`, and Playwright QA.

### Result
- Added 6 presets (`UITap`, `UIConfirm`, `DodgeWhoosh`, `FocusScanPulse`, `LandImpact`, `FootstepSoft`) to `web-apps/hd-rumble-lab/presets.js` and regenerated `src/shared/HapticPresets.luau` (20 presets total).
- Created `src/client/HapticMapIntegration.client.luau` (`--!strict`) wiring native 0.0-1.0 `HapticEffect` across all `PlayerGui` buttons (`UITap` / `UIConfirm` on `MouseButton1Down`), For Honor Duel (`ParrySuccess`, `BlockClash`, `FreeFlowDeflect`, `ParryMiss`, `ExhaustStumble`, `DodgeEvade`, `AttackHit`, `AttackStart`), Free-Flow Melee (`MeleeVisual`), Pistol (`PistolVisual`, `BulletHit`), HZD Monsters (`Aggro`, `PartTorn`, `LegCripple`, `SacDetonate`, `AttackImpact`, `PerfectDodge`, `MonsterDeath`, `HitFeedback`, `DropPicked`, `Carved`, `PartyScanShare` with distance falloff), Survival/Limb (`LimbHit`, `LimbSevered`, `LimbStatus == "Broken"`, `MedicalActionSeq`, `HealthChanged`, low-HP/bleeding heartbeat loop, `ZoneChanged`), and Locomotion (`ALSStepCount` footsteps, `Freefall -> Landed` impact, `Jumping`).
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), Luau static guardrails (`strict=True`, `0 Motor6D`, `0 .C0/.C1`, `0 MaxTorque = 0`, `0 Anchored = true`, `0` em dash, balanced `()`/`{}` across all 4 Luau files), `node --check`, and Playwright QA (`PLAYWRIGHT_QA_PASS`, `20` cues, `0` console errors, `0` mobile overflow). Live Roblox Studio / S10+ playtest remains pending user verification.

## [gemini] 2026-12-29 - Roblox HapticEffect Luau Exporter & Native Amplitude Client (`HapticPresets`, `HapticFeedbackClient`, `HapticLabTest`) [DONE]
### Goal
1. Add live Roblox Luau `HapticEffect` (`FloatCurveKey` 0.0-1.0 waveform) export + 1-click write to `src/shared/HapticPresets.luau` (`POST /api/export-luau`) inside `web-apps/hd-rumble-lab/`.
2. Create `--!strict` Roblox modules (`src/shared/HapticPresets.luau`, `src/client/HapticFeedbackClient.luau`, and standalone `src/client/HapticLabTest.client.luau`) so the user can test native 0.0-1.0 hardware amplitude haptics directly inside the Roblox app on Samsung Galaxy S10+ without touching files claimed by other agents.
3. Verify with `rojo sourcemap`, `rojo build`, Luau static guardrails, `node --check`, and Playwright QA.

### Result
- Added `web-apps/hd-rumble-lab/luau-export.js`, `POST /api/export-luau` in `server.mjs`, and the Roblox Export panel (`Copy cue Luau` + `Write HapticPresets.luau`) in `index.html`, `styles.css`, and `app.js`.
- Created `src/shared/HapticPresets.luau` (14 native 0.0-1.0 envelope presets), `src/client/HapticFeedbackClient.luau` (`HapticEffect` `Enum.HapticEffectType.Custom` + `SetWaveformKeys` with `HapticService` gamepad fallback), and `src/client/HapticLabTest.client.luau` (standalone mobile/Studio in-game tester with `25%/50%/75%/100%` intensity toggles).
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), Luau static guardrails (`strict=True`, `0 Motor6D`, `0 .C0/.C1`, `0 MaxTorque = 0`, `0 Anchored = true`, `0` em dash, balanced `()`/`{}` across all 3 Luau files), `node --check`, and Playwright QA (`PLAYWRIGHT_QA_PASS`, including live `POST /api/export-luau` write test). Live Roblox Mobile S10+ playtest remains pending user verification.

## [gemini] 2026-12-29 - Upgrade HD Rumble Lab to PS5 DualSense Envelope & LRA PWM Engine [DONE]
### Goal
1. Replace raw on/off vibration arrays in `web-apps/hd-rumble-lab/` with a **PS5 DualSense Haptic Envelope -> S10+ LRA PWM Compiler** supporting smooth Attack/Sustain/Decay curves, stochastic surface micro-textures (gravel/rain/metal grind), and S10+ LRA calibration (`Min Pulse ms`, `PWM Frame ms`).
2. Upgrade the Web Audio layer into a **DualSense Acoustic-Tactile Synth** (sub-bass 45-85Hz body punch + filtered noise crunch/scrape + metallic harmonic resonance synced 1:1 to the envelope) plus optional Web Gamepad `dual-rumble` output.
3. Add a dual-layer Oscilloscope (smooth target envelope + compiled LRA PWM pulses) and an interactive **Adaptive Trigger Hold Pad** (press-and-hold tension ramp + snap release for bow draw / heavy cleaver charge) synced over WebSocket.
4. Re-verify with `node --check`, Playwright QA (desktop + S10+ mobile `390x844`), and restart the localhost server.

### Result
- Created `web-apps/hd-rumble-lab/haptics-engine.js` with continuous envelope sampling, LRA PWM duty-cycle compiler, Astro-style stochastic micro-texture generator (`gravel`/`rain`), 3-layer DualSense acoustic-tactile synth (sub-bass chassis punch + bandpass noise + metallic ring), and Web Gamepad `dual-rumble` output.
- Upgraded all 14 presets in `presets.js` to PS5 DualSense envelope keyframes (including `Footsteps on Gravel` and `Rain on Armor`), added Dual-Layer Oscilloscope (amber target envelope + cyan compiled PWM), S10+ LRA calibration sliders (`Min Pulse`, `PWM Window`), and the press-and-hold **Adaptive Trigger R2 Sim** pad synced over WebSocket.
- Verified `node --check` on all JS files (exit `0`) and headless Playwright QA (`PLAYWRIGHT_QA_PASS`: `14` cues, `11` synced S10+ vibrate events including Adaptive Trigger ramp & snap, `0` console errors, `0` mobile overflow, `0` tap targets `< 44px`). Physical S10+ feel remains for user testing.

## [gemini] 2026-12-29 - Beyond the Wall HD Rumble Lab (Option 3 Telemetry Oscilloscope Web App) [DONE]
### Goal
1. Build a lightweight zero-dependency localhost Node.js HTTP + RFC 6455 WebSocket web app in `web-apps/hd-rumble-lab/` for testing Beyond the Wall combat, survival, and monster haptic presets directly on Samsung Galaxy S10+ and via live PC <-> Phone WebSocket sync.
2. Implement Option 3 (Telemetry Oscilloscope Lab) UI with WCAG AA contrast, >= 14-16px body text, >= 44px tap targets, oscilloscope PWM waveform + live playhead, preset cue registry table, signal tuning sliders, custom ms pattern tester, Web Audio tactile cue, and `adb reverse` / LAN connection helper.
3. Verify syntax (`node --check`) and run automated headless Playwright QA testing desktop and mobile (`390x844`) viewports, all buttons/controls/WebSocket sync, zero console errors, and zero mobile horizontal overflow.

### Result
- Built `web-apps/hd-rumble-lab/` (`server.mjs`, `presets.js`, `index.html`, `styles.css`, `app.js`, `start-lab.ps1`, `README.md`) using Option 3 Telemetry Oscilloscope Lab design.
- Verified `node --check` on all 3 JS/MJS files (exit `0`), zero em dashes (`TOTAL_EM_DASH: 0`), and headless Playwright QA (`PLAYWRIGHT_QA_PASS`: `14` presets, `0` console errors, `0` mobile overflow at `390x844`, `0` tap targets `< 44px`, PC <-> S10+ WebSocket live vibrate & stop sync verified). Real physical Samsung S10+ motor feel remains for user hardware testing.

## [gemini] 2026-12-29 - Pre-Bake Procedural Forest in Edit Mode & Local Studio Hide-Trees Plugin [DONE]
### Goal
1. Add automatic restore of `ServerStorage.__EditorHiddenForest` inside `ProceduralForestService.EnsureBuilt()` so hiding trees in Edit mode can never break F5 Play or published servers.
2. Create and install a Roblox Studio Local Plugin (`tools/studio-plugins/BeyondTheWallForestToggle.lua` -> `%LOCALAPPDATA%\Roblox\Plugins\BeyondTheWallForestToggle.lua`) with toolbar buttons to toggle Hide/Show Trees (moves `ProceduralForest` and legacy `Tropical*Tree*` models between `Workspace.WorldAreas` and `ServerStorage.__EditorHiddenForest` for 0-lag editing) and Rebuild Forest.
3. Run `ProceduralForestService.BuildInEditor()` directly in the live `BEYOND WALL [Pre - Alpha]` Studio Edit mode so the procedural forest is pre-baked into `Workspace.WorldAreas`.

### Result
- Added `ProceduralForestService.RestoreEditorHiddenForest()` in `src/server/survival/ProceduralForestService.luau` and hooked it into `BuildInEditor()` and `EnsureBuilt()`.
- Created and installed `tools/studio-plugins/BeyondTheWallForestToggle.lua` to `%LOCALAPPDATA%\Roblox\Plugins\BeyondTheWallForestToggle.lua`.
- Pre-baked **6,002 models across 272 chunks** directly into `BEYOND WALL [Pre - Alpha]` (`Workspace.WorldAreas`, `ProceduralForestVersion = 1`): `Area_SafeShelter: 0`, `Area_JakartaTollway: 0`, `Area_Ring1_Perimeter: 1853`, `Area_Ring2_Villages: 2573`, `Area_SmugglerCamp: 15`, `Area_Ring3_GroundZero: 1561`.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), and static guardrails (`strict=True`, `0 Motor6D`, `0 .C0/.C1`, `0 MaxTorque = 0`, `0 Anchored = true`, `0` em dash, balanced `()`/`{}`). Live plugin toolbar click & `F5` playtest remain pending user verification (note: reload/reopen Studio if the Plugins tab does not auto-refresh the newly installed local plugin).

## [gemini] 2026-12-29 - Hybrid Procedural Forest & Foliage System (Sinanjaya Nature Pack) [DONE]
### Goal
1. Build a curated, origin-aligned `Sinanjaya_ForestCurated.rbxmx` pack (PBR Pine trees, Spruces, Mossy Boulders/Rocks, Bushes, Ferns, Grass, Vines, Wildflowers, Mossy Logs) and mount it into `ReplicatedStorage.SinanjayaNaturePack` via `default.project.json`.
2. Create shared biome/exclusion config (`src/shared/survival/ForestBiomeConfig.luau`) covering Safe Shelter (clear), Ring 1 Perimeter, Ring 2 Lawless Dense Pine Forest, Smuggler Gorge, and Ring 3 Outer Slopes (excluding lava caldera, water, roads, railways, bridges, buildings, and POI anchors).
3. Implement server-side chunked procedural pine forest & boulders (`src/server/survival/ProceduralForestService.luau`) with trunk-only tree collision, solid boulder collision, terrain slope/material raycast validation, `BuildInEditor()`, and `EnsureBuilt()`, wired into `SandboxWorldBuilder.luau`.
4. Implement client-side deterministic streaming foliage (`src/client/survival/ProceduralFoliageClient.luau`) for Bushes, Ferns, Grass, Vines, Wildflowers, and Small Rocks (`CanCollide = false`, `CastShadow = false`) adapting radius/density to `PerformanceTierClient` (`Low`/`Balanced`/`High`), wired into `SurvivalClientBootstrap.luau`.

### Result
- Built `assets/roblox/sinanjaya_nature/Sinanjaya_ForestCurated.rbxmx` (46 curated origin-aligned models with `OptionalCoordinateFrame` `WorldPivotData`, 164 KB) and mounted to `ReplicatedStorage.SinanjayaNaturePack` in `default.project.json`.
- Created `src/shared/survival/ForestBiomeConfig.luau`, `src/server/survival/ProceduralForestService.luau`, and `src/client/survival/ProceduralFoliageClient.luau`, and wired them into `SandboxWorldBuilder.luau` (including `RebuildForestInEditor()`) and `SurvivalClientBootstrap.luau`.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), and static guardrails (`strict=True`, `0 Motor6D`, `0 .C0/.C1`, `0 MaxTorque = 0`, `0 Anchored = true`, `0` em dash, balanced `()`/`{}`) across all 5 Luau files. Live Roblox Studio `F5` playtest remains pending user verification.

## [gemini] 2026-12-29 - Fix Bandit NPC Missing ALS Locomotion & Terrain Foot IK (Strip Cloned ALSStance Attribute) [DONE]
### Goal
1. Clear cloned player `ALSStance` (and other `ALS*` / `MM*` / stance attributes) inside `stripRuntimeArtifacts()` in `src/server/survival/NpcDuelistService.luau` so `ActiveRagdollController` (`ServerNPC` ALS Locomotion and client `Observer` `StepHealthyTerrainIK`) runs properly on all Bandits instead of returning early on `ALSStance ~= nil`.

### Result
- Added attribute cleanup for `ALSStance`, `ALSSprinting`, `ALSTurning`, `ALSTurnCount`, `ALSStepMat`, `ALSStepCount`, `ALSSlopeGrade`, `MMClip`, `MMPhase`, `MMCost`, `MMMeasured`, `SurvivalIsWalkToggled`, and `SurvivalProneToggled` inside `stripRuntimeArtifacts()` in `src/server/survival/NpcDuelistService.luau`.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), and static guardrails (`strict=True`, `0 Motor6D`, `0 .C0/.C1`, `0 MaxTorque = 0`, `0 Anchored = true`, `0` em dash, `489/489` parens, `32/32` braces). Live Studio `F5` playtest remains pending user verification.

## [gemini] 2026-12-29 - Restore Normal Mastery-Driven Focus Scan Timing (Remove 60s Debug Toggle) [DONE]
### Goal
1. Remove the temporary 60s toggle-off debug override in `src/client/survival/MonsterFocusClient/init.luau` (`triggerScanInternal`) and restore `MonsterConfig.FocusScanDurationSec` (`7.0s`) and `MonsterConfig.FocusScanCooldownSec` (`2.0s`) so Focus Scan `[C]` runs on normal Mastery-scaled behavior (`SurvivalFocusRangeMult` and `SurvivalTrackScanner`).

### Result
- Removed the temporary debug toggle-off and `60.0s / 0.5s` override in `src/client/survival/MonsterFocusClient/init.luau`, restoring `MonsterConfig.FocusScanDurationSec` (`7.0s`) and `MonsterConfig.FocusScanCooldownSec` (`2.0s`).
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), and static guardrails (`strict=True`, `0 Motor6D`, `0 .C0/.C1`, `0 MaxTorque = 0`, `0 Anchored = true`, `0` em dash, `597/597` parens, `96/96` braces). Live Studio `F5` playtest remains pending user verification.

## [gemini] 2026-12-29 - Fix Mastery Web Node Unlock (nil Remotes) & 3D SurfaceGui Click-Drag Pan [DONE]
### Goal
1. Fix `self.Remotes` -> `self.SurvivalRemotes` in `LimbHUD:_refreshMasteryPane()` (`src/client/LimbHUD.luau`) so Unlock Node, Respec MP, and Equip/Unequip Keystone fire properly to `MasteryService`.
2. Make click-drag pan 100% reliable on 3D `SurfaceGui` in `src/client/ui/limb/ShdMasteryWeb.luau` by binding `MouseButton1Down` on `dragCatcher` & every `nodeBtn` and driving mouse drag deltas via `RunService.RenderStepped` + `UserInputService:IsMouseButtonPressed(MouseButton1)`.

### Result
- Fixed root cause of silent Mastery unlock failure (`self.Remotes` was `nil` instead of `self.SurvivalRemotes`) in `src/client/LimbHUD.luau`.
- Fixed 3D `SurfaceGui` click-drag pan in `src/client/ui/limb/ShdMasteryWeb.luau` with `MouseButton1Down` + per-frame `RunService.RenderStepped` mouse tracking.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), and static guardrails (`strict=True`, `0 Motor6D`, `0 .C0/.C1`, `0 MaxTorque = 0`, `0 Anchored = true`, `0` em dash, balanced `()`/`{}`). Live Studio `F5` playtest remains pending user verification.

## [gemini] 2026-12-29 - Agent Stats Overhaul (8 Stats, Soft Cap 12, Cap 20, ~65 SP, 32 Breakpoints, 150G Respec) & Weapon Calibration Profiles [DONE]
### Goal
1. Expand Agent Stats in `SurvivalTypes.luau`, `MasteryConfig.luau`, and `MasteryService.luau` from 5 linear stats to 8 stats (`VIT`, `END`, `STR`, `PRC`, `AGI`, `RES`, `COM`, `TAC`), Cap `20`, Soft Cap `12` (`55%` post-soft-cap scaling), strict endgame budget (`~65 SP`), 32 mechanical Breakpoints (`5/10/15/20`), safe legacy save migration, and `150 Gold` Safe Shelter respec via `BountyCrimeService.SpendGold`.
2. Add 5 Weapon Calibration Profiles (`Standard`, `Lightweight`, `ArmorCracker`, `Stabilized`, `Overcharged`) in `WorkbenchConfig.luau`, `BackpackService.luau`, and `WorkbenchService.luau` with trade-off stats, DataStore persistence, live `Tool` attribute sync, and material + Gold recalibration.
3. Wire all new stats, breakpoints, and weapon calibration modifiers into `PistolService`, `MeleeService`, `DuelCombatService`, `WeaponService` (`SkillHandlers`/`CombatHandlers`), `LimbHealthService`, `MedicalService`, `SalvageScoutService`, and `ThrowableService`.
4. Update SHD UI in `LimbHUD.luau` (8-stat rows, 20-pt breakpoint bar, Soft Cap marker, Breakpoint Inspector, `150G` Reset button) and `ShdWeapon3dStage.luau` / `WorkbenchClient.luau` (Calibration Profile selector & live DMG/TEAR delta preview inside Frame AR slot).

### Result
- Completed all 20 files across Shared, Server, and Client layers with zero circular dependencies (`BountyCrimeService.SpendGold` injected via `MasteryService.SetGoldSpender`).
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), economy math (`total_sp = 65`, `eff(12) = 12.0`, `eff(20) = 16.40`), and static guardrails (`strict=True`, `0 Motor6D`, `0 MaxTorque = 0`, `0 Anchored = true`, `0` em dash, balanced `()`/`{}`). Live Roblox Studio `F5` playtest remains pending user verification.

## [gemini] 2026-12-29 - Draw Ring 0-3 & Safe Shelter Boundaries and Compact Big Map UI [DONE]
### Goal
1. Render accurate zone boundaries directly on both the Big Map (`mapCanvas`) and Minimap (`miniAtlasFrame`) from `ZoneConfig.SafeShelterPolygon` (21-vertex Emerald safe contour), `Z = 750` (Ring 1/2 border), `Z = -1400` (Ring 2/3 border), subtle ring zone tints + inline tactical labels, and `SmugglerCamp` Outlaw perimeter box.
2. Significantly slim down all Big Map HUD overlays (Top Filter Ribbon, Left Inspector, Right Sector Panel, Bottom Bar, POI markers, and remove bulky Left Quick-Jump list & heavy edge scrims) so the 4K geologic map remains bright, unobstructed, and sleek.

### Result
- Added `drawCanvasSegment()` and `buildZoneBoundaries()` in `src/client/ui/ShdTacticalMapClient.luau`, rendering the canonical 21-vertex `ZoneConfig.SafeShelterPolygon` (Safe Emerald contour + soft tint), Ring 1/2 (`Z = +750`) & Ring 2/3 (`Z = -1400`) border lines and zone tint bands, `SmugglerCamp` Outlaw perimeter box, and crisp inline border labels on both Big Map and Minimap.
- Slimmed down all Big Map overlays (`TopFilterRibbon` 30px, `FloatingLeftInspector` 256x192 PC / 194x154 Mobile, `FloatingRightSector` 206x114 PC / 148x90 Mobile, `BottomTacticalBar` 42px, compact 16px POI rings & 4x68px beacon beam, removed bulky left Quick-Jump list & heavy edge scrims, lightened `HoloTintOverlay` to `0.86`).
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), and static guardrails (`strict=True`, `0 Motor6D`, `0 .C0/.C1`, `0 MaxTorque = 0`, `0 Anchored = true`, `0` em dash, `871/871` parens, `168/168` braces). Live Studio `F5` playtest remains pending user test.

## [gemini] 2026-12-29 - Fix Mastery Web Zoom & Pan + Option 1 SHD Holographic Mega-Map Overhaul [DONE]
### Goal
1. Fix zoom and drag-pan in `src/client/ui/limb/ShdMasteryWeb.luau` so both PC (3D `SurfaceGui`) and mobile (2D `ScreenGui`) support smooth mouse-wheel zoom (with camera wheel sink), consistent screen-space drag-pan (including drags started on nodes), comfortable pan bounds at `100%` zoom, and 2-finger pinch zoom on touch.
2. Create 3 distinct interactive HTML design mockups in `docs/mockups/` for the Tactical Map UI/UX overhaul (The Division style + pulsing player marker), then implement the user-selected Option 1 (`SHD Holographic Mega-Map`) in `src/client/ui/ShdTacticalMapClient.luau`.

### Result
- `src/client/ui/limb/ShdMasteryWeb.luau`: Fixed 3D `SurfaceGui` and touch zoom/pan (`Active = true`, `PanDragCatcher`, `ContextActionService` wheel sink, unified `UserInputService:GetMouseLocation()` drag-pan including drags over nodes, `0.70x..2.40x` zoom range, generous pan bounds at `100%`, and 2-finger touch pinch zoom).
- `src/client/ui/ShdTacticalMapClient.luau`: Overhauled Big Map into full-bleed Option 1 `SHD Holographic Mega-Map` (The Division style) with outer holographic compass ring (`N/NE/E/SE/S/SW/W/NW`), top `[Q]`/`[E]` filter ribbon (`ALL`, `SAFE ZONES`, `PERIMETER`, `LAWLESS`, `APEX BOSS`), floating borderless Left Marker Inspector with live distance + `MARK WAYPOINT [F]` + Quick-Jump landmark list, floating Right Sector Status telemetry, vertical orange holographic beacon beam + pulsing selection halo on selected POIs, dual-wave concentric radar pulsing player marker + FOV cone on both Minimap and Big Map, bottom keybind/zoom bar, and touch pinch-to-zoom.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), and static guardrails (`strict=True`, `0 Motor6D`, `0 .C0/.C1`, `0 MaxTorque = 0`, `0 Anchored = true`, `0` em dash, balanced `()`/`{}`) on both files. Live Roblox Studio `F5` playtest remains pending user test.

## [gemini] 2026-12-29 - Resolve Duel Lock-On vs SHD Terminal Tab Keybind Conflict [DONE]
### Goal
1. Remove `Enum.KeyCode.Tab` from Duel Lock-On in `src/client/survival/DuelClient/init.luau` so PC Duel Lock-On uses `LeftAlt` and `MouseButton3` (MMB) only, leaving `Tab` exclusively for SHD Terminal / Inventory.
2. Guard `Tab` and `B` terminal-open shortcuts in `src/client/LimbHUD.luau` while `ShdDuelLocked` / `DuelLockedOn` is active so players cannot accidentally open Inventory mid-duel.
3. Update PC keybind hint labels in `src/client/survival/DuelClient/init.luau`, `src/client/survival/DuelGuardWidgetClient.luau`, and `src/client/ui/ShdWaistHudClient.luau` to reflect `LeftAlt / MMB`.

### Result
- `src/client/survival/DuelClient/init.luau`: Removed `Enum.KeyCode.Tab` from the Lock-On toggle binding (`LeftAlt` + `MouseButton3` only) and updated the deflect callout hint from `[TAB/ALT]` to `[ALT/MMB]`.
- `src/client/LimbHUD.luau`: Blocked opening the SHD Terminal (`Tab`) or Arsenal (`B`) while `ShdDuelLocked` or `DuelLockedOn` is active on the character.
- `src/client/survival/DuelGuardWidgetClient.luau` & `src/client/ui/ShdWaistHudClient.luau`: Updated desktop Duel Lock-On hints (`[LeftAlt / MMB] DUEL LOCK-ON`, `Alt/MMB Unlock`) and PC Keybinds panel (`ALT/MMB` for `Lock-On (Melee)`).
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), and static guardrails (`strict=True`, `0 Motor6D`, `0 .C0/.C1`, `0 MaxTorque = 0`, `0 Anchored = true`, `0` em dash, balanced `()`/`{}`) across all 4 files. Live Roblox Studio `F5` playtest remains pending user test.

## [gemini] 2026-12-29 - Upload TacticalCombatKnife to Open Cloud & Wire as Playable Melee Weapon [DONE]
### Goal
1. Upload `Python-Scripts/Weapons-gen/TacticalCombatKnife/ScrapCombatKnife.glb` (`Model`, single-material 555 verts / 1,086 tris) and its 4x 1K PBR maps (`ColorMap`, `NormalMap`, `MetalnessMap`, `RoughnessMap`) as both `Decal` and `Image` via Roblox Open Cloud Assets API.
2. Register all 9 `TacticalCombatKnife` IDs in `src/shared/WeaponAssets.luau`, `src/shared/PbrSurfaceAppearances.model.json`, and `src/server/survival/CloudModelLoader.luau`.
3. Wire `TacticalCombatKnife` across `MeleeConfig.luau`, `BackpackConfig.luau`, `WorkbenchConfig.luau`, `MeleeService/WeaponBuilder.luau`, `MeleeService/init.luau`, `WorkbenchClient.luau`, `ShdUiTheme.luau`, `ShdWeaponStripClient.luau`, `LimbHealthService/init.luau`, and `TraumaHelpers.luau`, then verify with `rojo sourcemap`, `rojo build`, and static guardrails.

### Result
- Uploaded `TacticalCombatKnife` (`123426510803531`) plus 4x 1K PBR Decals (`Albedo=129917315449370`, `Normal=81315466459079`, `Metalness=72136314803388`, `Roughness=105244159896374`) and 4x 1K PBR Images (`Albedo=135945375071259`, `Normal=75988100013714`, `Metalness=92563043025497`, `Roughness=96794477950510`) via Roblox Open Cloud Assets v1.
- Registered all 9 IDs in `WeaponAssets.luau`, added `TacticalCombatKnife` `SurfaceAppearance` in `PbrSurfaceAppearances.model.json`, and registered its PBR family in `CloudModelLoader.luau`.
- Added `TacticalCombatKnife` playable weapon config & UI across `MeleeConfig.luau` (`BladeLengthStuds=1.385`, `CooldownSec=0.34`, `BleedRate=1.15`, `WeakpointBonusMult=1.40`), `BackpackConfig.luau` (`ShortCode="KNF"`), `WorkbenchConfig.luau` (`Craft_TacticalCombatKnife`: `1x ScrapReceiver_T1`, `1x StalkerSinew_T1`, `1x TemperedSpring_T1`), `MeleeService/WeaponBuilder.luau` (exact grip alignment from `ScrapCombatKnife_metrics.json`, single 180-deg glTF Z-mirror flip, `BladeBaseAttachment`/`BladeTipAttachment`, procedural fallback), `MeleeService/init.luau` (preload + preview template in `WeaponTemplates`), `WorkbenchClient.luau`, `ShdUiTheme.luau`, `ShdWeaponStripClient.luau`, `LimbHealthService/init.luau`, and `TraumaHelpers.luau`.
- Verified valid JSON, `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), and static guardrails (`strict=True`, `0 Motor6D`, `0 .C0/.C1`, `0 MaxTorque = 0`, `0 Anchored = true`, `0` em dash, balanced `()`/`{}`) across all 12 Luau files. Live Roblox Studio `F5` playtest remains pending user test.

## [gemini] 2026-12-29 - Improve Mobile Duel Gyro Left/Right Responsiveness [DONE]
### Goal
1. Replace attenuated linear sum (`rry * 0.85 + rrz * 0.75`) in `src/client/survival/DuelGyroController.luau` with a full-gain `combineHorizAngle(ry, rz)` helper (Euclidean magnitude when yaw & roll align, dominant axis when opposing so they never cancel out).
2. Tune horizontal tilt/flick thresholds (`TILT_HORIZ_THRESHOLD_RAD = 10.5 deg`, `FLICK_HORIZ_THRESHOLD_RAD = 0.085 rad`, `MIN_ANGULAR_SPEED_RAD = 0.32`, `ACCUM_DECAY_RATE = 6.0`, `FLICK_COOLDOWN_SEC = 0.07`, softer recoil suppression `1.30x / 0.12s`) and widen the Left/Right cone vs Top (`1.1x`).
3. Verify with `rojo sourcemap`, `rojo build`, and static guardrails.

### Result
- Updated `src/client/survival/DuelGyroController.luau`: replaced `YAW_WEIGHT = 0.85` / `ROLL_WEIGHT = 0.75` linear sum with `combineHorizAngle(ry, rz)` so pure roll, pure yaw, and tilted horizontal turns register at full `1.0x` physical angle without yaw/roll cancellation.
- Tightened horizontal responsiveness (`TILT_HORIZ_THRESHOLD_RAD = 10.5 deg`, `FLICK_HORIZ_THRESHOLD_RAD = 0.085 rad`, `MIN_ANGULAR_SPEED_RAD = 0.32`, `ACCUM_DECAY_RATE = 6.0`, `FLICK_COOLDOWN_SEC = 0.07`, `RECOIL_WINDOW_SEC = 0.12`, `RECOIL_OPPOSITE_MULT = 1.30`) and widened the Left/Right cone vs Top (`1.1x`).
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), and static guardrails (`strict=True`, `0 Motor6D`, `0 .C0/.C1`, `0 MaxTorque = 0`, `0 Anchored = true`, `0` em dash, `150/150` parens, `9/9` braces). Live mobile hardware re-test pending user check.

## [gemini] 2026-12-29 - Fix Mobile Sprint Not Triggering AlsController Sprint Speed/Animation [DONE]
### Goal
1. Publish `MobileSprintRequested` attribute on character from `src/client/survival/MobileControlsClient.luau`, lower mobile drag-up threshold clamp (`96..148` -> `68..132` px) for compact phone screens, and auto-cancel mobile sprint in `RenderStepped` when `isMobileSprintBlocked()` triggers (stamina depleted / ADS / reload / duel lock).
2. Wire `MobileSprintRequested` alongside `LeftShift` (`self.keyboardSprinting`) inside `src/shared/AlsController/init.luau` so mobile drag-up sprint drives `self.sprinting`, `Config.speeds.sprint` (`22.0`), and `Sprint_Fwd` animation cleanly.
3. Verify with `rojo sourcemap`, `rojo build`, and static guardrails.

### Result
- `src/client/survival/MobileControlsClient.luau`: Published `MobileSprintRequested` on the local character inside `setMobileSprintActive()`, lowered the drag-up sprint threshold clamp to `68..132` px (`vp.Y * 0.18`) for compact phone heights, and added a `RenderStepped` guard to cancel mobile sprint immediately when stamina runs out or ADS/reload/duel/terminal blocks it.
- `src/shared/AlsController/init.luau`: Split `self.keyboardSprinting` (`LeftShift`) and combined it with `MobileSprintRequested` inside `ALSController:step()` so mobile drag-up sprint drives `self.sprinting`, `22.0` sprint WalkSpeed, and `Sprint_Fwd` animation cleanly.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), and static guardrails (`strict=True`, `0 Motor6D`, `0 .C0/.C1`, `0 MaxTorque = 0`, `0 Anchored = true`, `0` em dash, balanced `()`/`{}`) on both files. Live mobile device playtest remains pending user check.

## [gemini] 2026-12-29 - Fix Melee Preview Double-Flip Bug for TacticalHatchet & ScrapCleaverBlade [DONE]
### Goal
1. Move `WeaponBuilder.publishPreviewTemplate()` output folder from `ReplicatedStorage.WeaponModels` to `ReplicatedStorage.WeaponTemplates` (as a `Model`, ignored by `BackpackService.findSpecialToolTemplate` which requires `Tool`, ignored by `CloudModelLoader.FindTemplate`, and read by `ShdWeapon3dStage`) so `CloudModelLoader.FindTemplate` always returns the raw Open Cloud mesh without double-flipping.
2. Restore single `180`-deg Y flip (`flipY180 = true`, `CUSTOM_HATCHET_GRIP_Z_OFFSET = -0.0848`) for `TacticalHatchet` in `src/server/survival/MeleeService/WeaponBuilder.luau` so the blade edge faces forward (`-Z`), then verify with `rojo sourcemap`, `rojo build`, and static guardrails.

### Result
- Fixed root cause in `src/server/survival/MeleeService/WeaponBuilder.luau`: `publishPreviewTemplate()` previously wrote the already-flipped blade into `ReplicatedStorage.WeaponModels`, which `CloudModelLoader.FindTemplate` prioritized over the raw Open Cloud cache, causing a double-180 flip on subsequent weapon builds. Moving preview `Model`s to `ReplicatedStorage.WeaponTemplates` eliminates the double-flip for both `TacticalHatchet` and `ScrapCleaverBlade` while keeping Workbench 3D previews working.
- Restored single `180`-deg Y flip (`flipY180 = true`, `CUSTOM_HATCHET_GRIP_Z_OFFSET = -0.0848`) for `TacticalHatchet`.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), and static guardrails (`strict=True`, `0 Motor6D`, `0 .C0/.C1`, `0 MaxTorque = 0`, `0 Anchored = true`, `0` em dash, `183/183` parens, `6/6` braces). Live Studio `F5` re-test pending user check.

## [gemini] 2026-12-29 - Fix Mobile Duel Gyro Landscape Axis Mapping [DONE]
### Goal
1. Transform `DeviceRotationChanged` hardware-portrait `CFrame` deltas (`neutral:Inverse() * currentCf` and `lastCf:Inverse() * currentCf`) into active screen coordinates (`PlayerGui.CurrentScreenOrientation`: `LandscapeLeft`, `LandscapeRight`, `Portrait`, `PortraitUpsideDown`) via similarity transform `basis:Inverse() * hwDelta * basis` in `src/client/survival/DuelGyroController.luau`.
2. Auto-reset accumulators and neutral reference when the device flips between `LandscapeLeft` and `LandscapeRight`, then verify with `rojo sourcemap`, `rojo build`, and static guardrails.

### Result
- Updated `src/client/survival/DuelGyroController.luau`: added `resolveScreenOrientation()`, `getScreenBasis()`, and `toScreenSpaceRotation(hwDelta, basis)` (`basis:Inverse() * hwDelta * basis`) to transform both calibrated neutral tilt and wrist-flick deltas from hardware portrait coordinates into active `LandscapeLeft` (`-90 deg Z`) or `LandscapeRight` (`+90 deg Z`) screen axes, plus automatic neutral re-anchor on 180-deg landscape flip.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), and static guardrails (`strict=True`, `0 Motor6D`, `0 .C0/.C1`, `0 MaxTorque = 0`, `0 Anchored = true`, `0` em dash, `144/144` parens, `9/9` braces). Live mobile hardware re-test pending user check.

## [gemini] 2026-12-29 - Fix TacticalHatchet Forward Blade Orientation (Remove 180-Deg Flip) [DONE]
### Goal
1. Update `tryAttachCustomMeleeMesh` in `src/server/survival/MeleeService/WeaponBuilder.luau` with a `flipY180: boolean` flag so `TacticalHatchet` uses `CFrame.identity` (blade facing forward `-Z`, rear spike toward player `+Z`) while preserving `ScrapCleaverBlade`'s `180`-deg flip, and align `CUSTOM_HATCHET_GRIP_Z_OFFSET = 0.0848`.
2. Verify with `rojo sourcemap`, `rojo build`, and static guardrails.

### Result
- Updated `src/server/survival/MeleeService/WeaponBuilder.luau`: added `flipY180` parameter to `tryAttachCustomMeleeMesh` (`true` for `ScrapCleaverBlade`, `false` for `TacticalHatchet`) and aligned `CUSTOM_HATCHET_GRIP_Z_OFFSET = 0.0848` so the blade edge faces forward (`-Z`) and the rear spike faces the player (`+Z`) while keeping the grip centered in the fist.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), and static guardrails (`strict=True`, `0 Motor6D`, `0 .C0/.C1`, `0 MaxTorque = 0`, `0 Anchored = true`, `0` em dash, `182/182` parens, `6/6` braces). Live Studio `F5` re-test pending user check.

## [gemini] 2026-12-29 - Wire TacticalHatchet 1K PBR Mesh as Playable Melee Weapon [DONE]
### Goal
1. Register `TacticalHatchet` PBR family in `src/server/survival/CloudModelLoader.luau` and preload it alongside `ScrapCleaverBlade` in `src/server/survival/MeleeService/init.luau` (also publishing clean visual templates to `ReplicatedStorage.WeaponModels` for Workbench 3D preview).
2. Upgrade `buildTacticalHatchetTool()` in `src/server/survival/MeleeService/WeaponBuilder.luau` to attach the uploaded Open Cloud 1K PBR `TacticalHatchet` mesh (`126202388559848`) with exact grip alignment from `TacticalHatchet_metrics.json`, glTF Z-mirror compensation, `BladeBaseAttachment`/`BladeTipAttachment`, and procedural fallback.
3. Keep `TraumaHelpers.isHoldingMeleeTool` consistent for `TacticalHatchet` and verify `BackpackConfig` / `WorkbenchConfig` integration with `rojo sourcemap`, `rojo build`, and static guardrails.

### Result
- `src/server/survival/CloudModelLoader.luau`: Registered `TacticalHatchet` 1K PBR family (`DefaultMaterial = Enum.Material.Metal`) in `PBR_SPEC_BY_KEY`.
- `src/server/survival/MeleeService/WeaponBuilder.luau`: Unified Open Cloud custom melee mesh attachment (`tryAttachCustomMeleeMesh`) and upgraded `buildTacticalHatchetTool()` to attach `TacticalHatchet` (`126202388559848`) with exact grip alignment from `TacticalHatchet_metrics.json` (`2.35` studs height, `robloxMeshOffsetFromHandle = (0, 0.4888, -0.0848)`), 180-deg glTF Z-mirror flip, `BladeBaseAttachment`/`BladeTipAttachment`, procedural fallback, and `WeaponBuilder.publishPreviewTemplate()`.
- `src/server/survival/MeleeService/init.luau`: Preloaded `TacticalHatchet` alongside `ScrapCleaverBlade` and published clean anchored preview models to `ReplicatedStorage.WeaponModels` for Workbench 3D Stage.
- `src/shared/HitReactionController/TraumaHelpers.luau`: Added explicit `TacticalHatchet` tool-name fallback in `isHoldingMeleeTool`.
- Verified `BackpackConfig.luau`, `WorkbenchConfig.luau`, `MeleeConfig.luau`, `BackpackService.luau`, and `WorkbenchService.luau` already wire `TacticalHatchet` for crafting (`Craft_TacticalHatchet`), hotbar/loadout, upgrades, and DevTools grant.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), and static guardrails (`strict=True`, `0 Motor6D`, `0 .C0/.C1`, `0 MaxTorque = 0`, `0 Anchored = true`, `0` em dash, balanced `()`/`{}`) on all 4 touched files. Live Roblox Studio `F5` playtest remains pending user test.

## [gemini] 2026-12-29 - Upgrade Duel Gyro Mechanism & Add Calibration/Test Panel in Settings [DONE]
### Goal
1. Upgrade `src/client/survival/DuelGyroController.luau` with calibrated neutral-posture tilt + flick hybrid detection (`TiltAndFlick` / `FlickOnly`), adjustable sensitivity (`50%-200%`), X/Y axis invert toggles, live orientation telemetry, and `CalibrateNeutral()` support.
2. Create `src/client/ui/limb/ShdGyroSettingsPanel.luau` with SHD-styled Gyro Calibration, Sensitivity stepper, Mode/Invert toggles, and an interactive 3-direction Live Guard Test Pad (TOP/LEFT/RIGHT highlight + moving tilt reticle + degree readout).
3. Wire `ShdGyroSettingsPanel` into `src/client/LimbHUD.luau` Settings tab (`SettingsControlsScroll`) so test sampling runs only when Settings is open, then verify with `rojo sourcemap`, `rojo build`, and static guardrails.

### Result
- Upgraded `src/client/survival/DuelGyroController.luau`: added shared calibration/settings state (`SensitivityPct` 50%-200%, `InvertX`, `InvertY`, `Mode` `TiltAndFlick` / `FlickOnly`), `CalibrateNeutral()` / `ResetCalibration()`, calibrated neutral-posture tilt with release hysteresis (`0.55x`) combined with wrist flicks, and `GetLiveSample()` telemetry.
- Created `src/client/ui/limb/ShdGyroSettingsPanel.luau`: SHD Settings section with `GYRO GUARD SENSITIVITY` stepper, `MODE` / `INVERT L/R` / `INVERT UP` 44px toggles, `CALIBRATE NEUTRAL` & `RESET` buttons, and a live 3-direction Guard Test Pad (`TOP`/`LEFT`/`RIGHT` highlight, live tilt reticle dot, and `X`/`Y` degree telemetry).
- Wired `ShdGyroSettingsPanel` into `src/client/LimbHUD.luau` Settings tab (`SettingsControlsScroll`), activating live test sampling only while the terminal is open on the `Settings` tab and cleaning up on close/destroy.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), and static guardrails (`strict=True`, `0 Motor6D`, `0 .C0/.C1`, `0 MaxTorque = 0`, `0 Anchored = true`, `0` em dash, balanced `()`/`{}`) on all 3 files. Live mobile gyroscope hardware playtest remains pending user test.

## [gemini] 2026-12-29 - Fix Limp & Stumble Locomotion Quality and Lower Stumble HP Threshold to 10% [DONE]
### Goal
1. Stop `AlsController` from fighting `ActiveRagdollController` during Limp and Crawl (`ActiveLimpSide`, `ActiveSimulatedLimp`, `ActiveIsCrawling`), and restore `Humanoid.AutoRotate = true` plus clean track stop when ALS pauses for Stumble/Limp/Crawl.
2. Fix Roblox Improved `AnimationConstraint` Beta overdamping (`20..500` -> normalized `0.78..1.0`) in `RagdollConfig.Presets.Stumble`, and refine `StumbleMotion` and `Limp` lateral drift, sway, and dip so both gaits feel grounded and readable.
3. Lower `LimbConfig.LowHpStumbleThresholdRatio` from `0.32` to `0.10` (and adjust `CriticalCurlThresholdRatio` from `0.25` to `0.05` so the 5%-10% HP Stumble band works properly alongside the overkill AgonyCurl gate).

### Result
- `src/shared/ActiveRagdollController/InjuryAndStumble.luau`: Published `ActiveLimpSide` and `ActiveIsCrawling` attributes on character and ensured `Humanoid.AutoRotate = true` during non-duel/non-firearm Limp and Stumble.
- `src/shared/AlsController/init.luau` & `AnimationRig.luau`: Paused ALS whenever `ActiveLimpSide`, `ActiveSimulatedLimp`, or `ActiveIsCrawling` is active; stopped ALS loop tracks cleanly (`tr:Stop(0.10)`) and restored `AutoRotate = true` on pause (and back to `false` on resume).
- `src/shared/RagdollConfig.luau`: Replaced legacy PD Beta damping/strength numbers (`20..500`) in `Presets.Stumble` with normalized Beta soft-constraint values (`Core: 0.72/0.88`, `UpperLimbs: 0.42/0.78`, `LowerLimbs: 0.92/0.96`), and toned down excessive lateral drift, sway, dip, and trip frequency in `StumbleMotion` and `Limp`.
- `src/shared/LimbConfig.luau` & `src/server/LimbHealthService/init.luau`: Lowered `LowHpStumbleThresholdRatio` to `0.10` and `CriticalCurlThresholdRatio` to `0.05`, and ensured the overkill `IsAgonyCurl` death-gate still enters `FullRagdoll`.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), and static guardrails (`strict=True`, `0 Motor6D`, `0 .C0/.C1`, `0 MaxTorque = 0`, `0 Anchored = true`, `0` em dash, balanced `()`/`{}`) on all 6 files. Live Roblox Studio `F5` playtest remains pending user test.

## [gemini] 2026-12-29 - Upload TacticalHatchet to Roblox Open Cloud & Register in WeaponAssets [DONE]
### Goal
1. Set `SINGLE_MATERIAL_GLB = True` in `Python-Scripts/Weapons-gen/TacticalHatchet/build_tactical_hatchet.py` and re-export `TacticalHatchet.glb` via Blender 5.2 so Roblox imports it as a single `MeshPart` sharing one 1K PBR atlas.
2. Upload `TacticalHatchet.glb` (`Model`) and the 4 1K PBR maps (`Color`, `Normal`, `Metalness`, `Roughness`) via Roblox Open Cloud Assets API (both `Decal` and `Image` asset types).
3. Register `TacticalHatchet` and its PBR Decal/Image IDs in `src/shared/WeaponAssets.luau` and `src/shared/PbrSurfaceAppearances.model.json`, then verify with `rojo sourcemap`, `rojo build`, and static guardrails.

### Result
- Re-exported `TacticalHatchet.glb` with `SINGLE_MATERIAL_GLB = True` (`1` primitive, `1` material slot, `750` verts, `1,388` tris, `0` non-manifold/loose/degenerate).
- Uploaded `TacticalHatchet` (`126202388559848`) plus 4x 1K PBR Decals (`122166285875929`, `83906123598626`, `100700800782231`, `135139676172171`) and 4x 1K PBR Images (`81241345973309`, `133107256734427`, `82512350207582`, `71937840281650`) via Roblox Open Cloud Assets v1.
- Registered all 9 IDs in `src/shared/WeaponAssets.luau` and added the `TacticalHatchet` `SurfaceAppearance` preset in `src/shared/PbrSurfaceAppearances.model.json`.
- Verified `rojo sourcemap` (exit `0`), `rojo build` (exit `0`), valid JSON, and static guardrails (`strict=True`, `0 Motor6D`, `0 .C0/.C1`, `0 MaxTorque = 0`, `0 Anchored = true`, `0` em dash, balanced `()`/`{}`). Live Roblox Studio `F5` playtest remains pending user test.

## [gemini] 2026-12-29 - Overhaul Mobile Touch Buttons (Option 2 Stealth Rings) & Duel Combat Callouts [DONE]
### Goal
1. Overhaul mobile thumb buttons (`MobileControlsClient.luau`, `ShdWaistHudMobileLayout.luau`) to Option 2 SHD Stealth Glass Rings: translucent dark glass, border-only `UIStroke` (`Enum.ApplyStrokeMode.Border`), bold thick vector icons with thin sub-labels, double-ring Signal Orange on primary `ATK`/`FIRE`/`THROW`, and unified `JUMP`/`STANCE`/`SKILL` styling.
2. Overhaul Duel combat callout notifications (`PARRY`, `BLOCK`, `HIT`, `FEINT`, `SHIELD BREAK`) and billboard tags in `DuelGuardWidgetClient.luau` to Option 2 Diegetic Scrim Strip (horizontal gradient scrim, hairline top/bottom ticks, diamond accent pips, border-only strokes) matching PC SHD aesthetics.

### Result
- `src/client/survival/MobileControlsClient.luau`: Replaced flat/garish buttons with Option 2 SHD Stealth Glass Rings (`BackgroundTransparency = 0.34`, border-only `UIStroke`, double orange ring on `ATK`/`FIRE`/`THROW`), added bold geometric vector icons + thin `Body` sub-labels across all combat/utility buttons (`ATK`, `SKILL`/`HEAVY`, `DODGE`, `LOCK`/`FREE`, `PARRY`, `GYRO`, `FIRE`, `ADS`, `RLD`, `STEADY`, `THROW`, `CANCEL`, `SCAN`, `STANCE`), and fixed all `UIStroke.ApplyStrokeMode = Border`.
- `src/client/ui/waist/ShdWaistHudMobileLayout.luau`: Restyled mobile `JUMP` button to match Option 2 Stealth Glass Ring with bold white chevron icon and thin `JUMP` sub-label.
- `src/client/survival/DuelGuardWidgetClient.luau`: Overhauled `DuelCallout` (`PARRY`, `BLOCK`, `HIT`, `FEINT`, `SHIELD BREAK`) into Option 2 Diegetic Scrim Strip (horizontal fade scrim, top/bottom hairline rules, diamond accent pips, crisp mono text) and fixed `ApplyStrokeMode = Border` on `ParryTag`, `OffHandTag`, `EnemyEnergyBadge`, `DuelControlHint`, `DuelStaminaCard`, and `ThreatArrow_*`.
- Verified `rojo sourcemap`, `rojo build`, and static guardrails (`strict=True`, `0 Motor6D`, `0 .C0/.C1`, `0 MaxTorque = 0`, `0 Anchored = true`, `0` em dash, balanced `()`/`{}`). Live Studio `F5` / Device Emulator playtest remains pending user test.

## [gemini] 2026-12-29 - Add Mobile Duel Gyroscope Flick Guard Control [DONE]
### Goal
1. Create `src/client/survival/DuelGyroController.luau` to drive 3-direction For Honor duel guard (`Top`, `Left`, `Right`) on mobile using quick wrist flicks via `UserInputService.DeviceRotationChanged` (with accumulator decay, anti-tap-shake damping, recoil suppression, and `LandscapeLeft`/`LandscapeRight` axis handling).
2. Wire `DuelGyroController` into `src/client/survival/MobileControlsClient.luau` so Gyro Flick activates automatically during locked-on melee duels on gyro-capable phones, hides `MiniGuardWheel` while Gyro is active, provides a `GYRO` toggle button in the free `Steady` thumb slot (falling back cleanly to `MiniGuardWheel` on non-gyro devices or Studio Emulator), and suppresses tap-induced shake on `ATK`/`PARRY`/`DODGE` presses.

### Result
- Created `src/client/survival/DuelGyroController.luau` with `DeviceRotationChanged` flick accumulator (`ACCUM_DECAY_RATE = 8.5`, `MIN_ANGULAR_SPEED_RAD = 0.55`, `HORIZ_THRESHOLD_RAD = 0.14`, `UP_THRESHOLD_RAD = 0.12`), combined yaw+roll horizontal flick detection, recoil suppression (`1.75x` opposite threshold for `0.18s`), orientation-flip spike guard, and `NotifyTapImpulse` damping.
- Wired `DuelGyroController` into `src/client/survival/MobileControlsClient.luau` with a `GYRO` toggle button in the `Steady` thumb slot (`GYRO ON` / `GYRO OFF` / `GYRO N/A`), auto-hiding `MiniGuardWheel` when Gyro is active, automatic fallback to `MiniGuardWheel` when unsupported or toggled off, and tap-impulse suppression on duel action buttons.
- Verified `rojo sourcemap`, `rojo build`, and static guardrails (`strict=True`, `0 Motor6D`, `0 .C0/.C1`, `0 MaxTorque = 0`, `0 Anchored = true`, `0` em dash, balanced `()`/`{}`). Live mobile device playtest (real hardware gyroscope) remains unverified.

## [gemini] 2026-12-29 - Fix Mobile Minimap Overlap & Special Melee Mobile Attack/Skill UI [DONE]
### Goal
1. Shrink and reposition the SHD Tactical Minimap on mobile (`ShdTacticalMapClient.luau`) from the oversized 224x290 top-right box to a compact 104x138 top-left radar (with viewport `UIScale` and mobile-friendly Big Map sizing) so it never blocks right-hand combat buttons or top-right utility controls.
2. Wire Special Melee (`Greatsword`, `Warhammer`, `Halberd`, `TwinKatanas`) mobile Attack and Skill (formerly `E`, rebound to `V` on PC) through a `ShdSpecialWeaponInput` `BindableEvent` bridge in `WeaponsController/init.luau` and `MobileControlsClient.luau`, updating the mobile Secondary button into a dynamic element-colored `SKILL` / `HOLD SKILL` button with live cooldown countdown and updating mobile/PC HUD hints (`ShdWeaponStripClient.luau`, `ShdWaistHudClient.luau`).

### Result
- `src/client/ui/ShdTacticalMapClient.luau`: Compacted mobile minimap to `104x138` (with viewport `UIScale` `0.78..1.0`) anchored top-left (`x = 12, y = safeTopY`), hid redundant mobile XYZ/`[M]` footer chrome, and tightened Big Map shell/intel width on mobile (`intelW = 210`).
- `src/shared/WeaponsController/init.luau`: Added `ShdSpecialWeaponInput` `BindableEvent` bridge on `LocalPlayer` handling `PrimaryAttack`, `SkillPress`, and `SkillRelease`.
- `src/client/survival/MobileControlsClient.luau`: Routed `ATK` to `PrimaryAttack` and transformed `HEAVY` into an element-colored `SKILL` / `HOLD SKILL` button (with press/release support for Solaris Blade's `solarWave` and live cooldown countdown) when a special melee weapon is equipped.
- `src/client/ui/ShdWeaponStripClient.luau` & `src/client/ui/ShdWaistHudClient.luau`: Updated mobile special weapon sub-label (`ATK | SKILL` / `HOLD SKILL`) and added `V Special Skill` to the PC Keybinds panel.
- Verified `rojo sourcemap`, `rojo build`, and static guardrails (`strict=True`, `0 Motor6D`, `0 .C0/.C1`, `0 MaxTorque = 0`, `0 Anchored = true`, `0` em dash, balanced `()`/`{}`). Live Studio `F5` / Device Emulator playtest remains pending user test.

## [gemini] 2026-12-28 - Overhaul Mastery Web (70 Nodes), Workbench Processing/Special Recipes & 3D AR Modular Upgrade [DONE]
### Goal
1. Overhaul Mastery Tree (`MasteryConfig.luau`, `MasteryService.luau`, `SurvivalTypes.luau`) into a 70-node (14 nodes x 5 tracks) Hybrid MMORPG Talent Web: Tier 1-2 nodes unlock permanently via Global Mastery Points following parent->child/cross-branch paths; Tier 3 Diamond Keystones equip to 2 active slots; Artisan branch directly drives Workbench crafting discounts, batch ammo yield, raw processing, Ring 2-3 Special Weapon gates, and Skill Core potency.
2. Overhaul Crafting & Workbench (`BackpackConfig.luau`, `WorkbenchConfig.luau`, `BackpackService.luau`, `WorkbenchService.luau`): add 1-step Raw Monster Material Processing (`RefinedBioPolymer_R2`, `StabilizedReactorCell_R2`, `VolcanicAlloyIngot_R3`), add recipes for all 4 Special Weapons (`TwinKatanas` / `Halberd` Ring 2; `Greatsword` / `Warhammer` Ring 3), add Batch Craft for ammo/consumables, and add Modular Weapon Upgrade slots (`Muzzle/Edge`, `Optic/Grip`, `Skill Core [V]`) alongside Frame Tier I-III.
3. Wire all Mastery bonuses, Attachments, and Skill Cores into live combat (`PistolService/init.luau`, `WeaponService/CombatHandlers.luau`, `WeaponService/SkillHandlers.luau`).
4. Upgrade Client UI with MMORPG Talent Web (`src/client/ui/limb/ShdMasteryWeb.luau` wired into `LimbHUD.luau`) and 3D AR Weapon Stage (`src/client/survival/ui/ShdWeapon3dStage.luau` wired into `WorkbenchClient.luau`) featuring focused muzzle camera, floating 3D AR slot cards (owned solid vs unowned cyan hologram preview + floating stats), and Center X-Ray Hologram mode for Skill Cores [V].

### Target Files
-

## [claude] 2026-12-28 - Mobile HUD Declutter, Duel Widget, Downed Row [DONE, needs F5]
- New `src/client/ui/MobileHudLayout.luau` owns all touch positions; removed the text-matching harmonizer in `ShdWaistHudMobileLayout.luau`.
- Removed the dead top-right SCAN button (no listener); `MonsterFocusScanBtn` now sits there.
- Mobile gadget strip and med pills moved above the weapon dock; downed actions are one row on mobile.
- Duel widget: continuous arcs, thinner stamina line, dashed arcs when guard is broken.
- Terminal content scaled down (PC 0.90, mobile 0.92); waist holo smaller.
- Touched files still listed as claimed (`lead`): WaistHudMobileLayout, WorkbenchClient, DuelGuardWidgetClient. Claim table left unchanged.
- Verified on Linux host: `rojo build` passes, no new syntax or unused-local findings. No Roblox type definitions and no Studio playtest.

## [gemini] 2026-12-27 - Fix Salvage Grounding/Spread & Monster Density/Overpass Stuck [DONE]
### Goal
1. Prevent salvage caches and dropped satchels from sinking below floors and scatter dynamic salvage crates evenly across all rings/districts (`SalvageScoutService.luau`).
2. Increase dynamic monster population and spread so the map feels active instead of empty (`DayNightConfig.luau`, `EncounterSpawnerService.luau`).
3. Block monsters from spawning under highway overpasses (`Tollway`/`Overpass`/`Underpass`/`TunnelBox`/low ceiling), steep slopes, or inside walls/pillars (`EncounterSpawnerService.luau`).

### Result
- `DayNightConfig.luau`: Raised `MaxDynamicEncounters` `8 -> 18`, `MaxDynamicLurkers` `4 -> 8`, `MaxDynamicAlphaHounds` `3 -> 5`, tightened `SpawnMinDistStuds` `148 -> 96`, `SpawnMaxDistStuds` `265 -> 240`, `DespawnDistStuds` `390 -> 420`, and lowered `SpawnerTickSec` `3.0 -> 2.4`.
- `EncounterSpawnerService.luau`: Added `isBlockedInfrastructure` (filters `Tollway`, `Overpass`, `Underpass`, `TunnelBox`, `TrenchWall`, `TapalKuda`, `CiliwungBridge`, `CrossGirder`, `Highway`, `PierT`) and `sampleClearSpawnGround` (slope `Normal.Y >= 0.72`, `26`-stud ceiling raycast, 4-direction `6.5`-stud horizontal wall clearance). Increased spawn attempts (`6 -> 14`), raised target encounter floor (`0.5 -> 0.78`), and allowed up to `2` spawns per tick.
- `SalvageScoutService.luau`: Fixed `sampleGroundY` to cast locally from `fallbackY + 14` for dropped satchels (no drop-through to terrain under elevated decks), added `+0.02` floor offset and `math.max(offset.Y, mesh.Size.Y * 0.5)` on visual crate placement, doubled urban structure cache caps (`52`-stud min spacing), and added `populateDynamicScatteredCaches` (`24` crates spread radially across Ring 1/2/3 quadrants with `95`-stud min spacing and overhead clearance check).
- Verified `rojo sourcemap`, `rojo build`, and static guardrails (`strict=True`, `0 Motor6D`, `0 .C0/.C1`, `0 MaxTorque = 0`, `0 Anchored = true`, `0` em dash, balanced `()`/`{}`). Live Studio `F5` playtest remains unverified.


## [gemini] 2026-12-27 - Fix Floating Crouch Feet in AlsController RetargetSolver [DONE]
### Goal
Ensure crouching feet stay planted on the floor in `src/shared/AlsController/RetargetSolver.luau` by computing the shared minimum animated foot lift across both legs while crouching, subtracting it from per-leg `animLift` (so the stance foot stays flush on `retargetGroundY` while preserving swing clearance), and applying it to `reqDrop` / `pelvisDropY`.

### Result
- Added two-pass FK pre-computation in `src/shared/AlsController/RetargetSolver.luau` to compute `crouchLiftOffset` (`math.min(minCrouchLift, self.crouchDropMax)`) while crouching.
- Subtracted `crouchLiftOffset` from each leg's `animLift` and applied it as a floor for `reqDrop` so both crouch idle and crouch walk stay grounded on `retargetGroundY` without floating.
- Verified `rojo sourcemap`, `rojo build`, and static guardrails (`strict=True`, `0 Motor6D`, `0 .C0/.C1`, `0 MaxTorque = 0`, `0 Anchored = true`, `0` em dash, balanced `()`/`{}`). Live Studio `F5` playtest pending user test.


## [gemini] 2026-12-27 - Fix ALS Firearm Sprint Lower-Body WASD Facing [DONE]
### Goal
When holding a firearm and sprinting (not aiming/ADS), let the lower body (`self.root.CFrame`) smoothly follow WASD movement direction while keeping waist-up (`aimYaw` / `aimPitch`) tracking the camera in `src/shared/AlsController/LocomotionStep.luau`.

### Result
- Added `isAiming` and `firearmSprinting` checks in `src/shared/AlsController/LocomotionStep.luau`.
- Disabled `firearmUpperLock` early return during `firearmSprinting` and enabled the existing ALS waist-up camera-lock + WASD lower-body facing branch (`not holdingFirearm or firearmSprinting`).
- Verified `rojo sourcemap`, `rojo build`, and static guardrails (`strict=True`, `0 Motor6D`, `0 .C0/.C1`, `0 MaxTorque = 0`, `0 Anchored = true`, `0` em dash, balanced `()`/`{}`). Live Studio `F5` playtest pending user test.


## [gemini] 2026-12-27 - Rebind Special Weapon Skill from E to V (Fix E Overlap) [DONE]
### Goal
Eliminate keyboard overlap between `E` (Interact / Use / ProximityPrompt / Reattach / Workbench) and Special Weapon Skill (`GroundSlam` / `Solar Cleave Wave` / `Storm Charge` / `Phase Step`) by rebinding the skill to **`V`** (verified unused across `src/`), and updating PC HUD labels accordingly.

### Result
- Auto-rebound `WeaponContext.GroundSlam`'s `InputBinding` from `Enum.KeyCode.E` to `Enum.KeyCode.V` at runtime (and created a `KeyboardSkillV` binding if none existed) in `src/shared/WeaponsController/init.luau`.
- Updated PC HUD hint labels from `E` to `V` in `src/client/ui/weapons/ShdWeaponStripPcLayout.luau` and `src/client/ui/WeaponHud.luau`.
- Verified `rojo sourcemap`, `rojo build`, and static guardrails across all 3 files (`strict=True`, `0 Motor6D`, `0 .C0/.C1`, `0 MaxTorque = 0`, `0 Anchored = true`, `0` em dash, balanced `()`/`{}`). Live Studio `F5` playtest pending user test.


## [gemini] 2026-12-27 - Restore AlsController GaitCalibrator IK Solver from Physic-Ragdoll-test [DONE]
### Goal
Revert our custom `poleAtt.Position` and `ik.SmoothTime` edits in `src/shared/AlsController/GaitCalibrator.luau` back to the exact values from `Physic-Ragdoll-test/src/shared/AlsController/GaitCalibrator.luau`.

### Result
- Restored `poleAtt.Position = Vector3.new(sideSign * math.max(0.55, halfHipX * 1.4), -0.35, -3.8)` and `ik.SmoothTime = 0`.
- Verified `Compare-Object` against `Physic-Ragdoll-test` shows only `--!strict` added.
- Verified `rojo sourcemap`, `rojo build`, and static guardrails (`strict=True`, `0 Motor6D`, `0 .C0/.C1`, `0 MaxTorque = 0`, `0 Anchored = true`, `0` em dash). Live Studio `F5` playtest pending user test.


## [gemini] 2026-12-27 - Wire Special Weapon VFX & Audio into DuelClient [DONE]
### Goal
Route Duel events (`AttackStart`, `BlockClash`, `ParrySuccess`, `ExhaustStumble`, `AttackHit`, `DodgeEvade`, `Equip`) for the 4 special weapons (`Solaris Blade`, `Forgebreaker`, `Tempest Lance`, `Override Twins`) through `WeaponsController/{Vfx, Audio, Feel}` and color-matched `DuelVfx.spawnClashSparks` (matching `Physic-Ragdoll-test/export/special-weapons/src/shared/DuelController/EventRouter.luau`), keeping `SwordAudioClient` for standard blades.

### Result
- Added `getSpecialWeaponInfo`, `getSpecialComboSpec`, `setSpecialTrails`, and `spawnSpecialGroundSlamFx` in `src/client/survival/DuelClient/init.luau`.
- Routed `Equip`, `AttackStart` (windup, swing wave, trails, Warhammer ground slam FX), `BlockClash` (color-matched sparks + element burst + clash audio), `ParrySuccess` (element bursts + parry audio), `ExhaustStumble` (weapon hit FX + color-matched sparks + shield break audio), and `AttackHit` (`Feel.flashTarget` + weapon hit FX + element hit audio) to `WeaponsController/{Vfx, Audio, Feel}` when a special weapon is equipped, while keeping `SwordAudioClient` and default `DuelVfx` for standard blades.
- Verified `rojo sourcemap`, `rojo build`, and static guardrails (`strict=True`, `0 Motor6D`, `0 .C0/.C1`, `0 MaxTorque = 0`, `0 Anchored = true`, `0` em dash, balanced `()`/`{}`). Live Studio `F5` playtest remains pending user reconnection/sync.


## [gemini] 2026-12-27 - Apply patches_fixed (WeaponService & MeleeService) [DONE]
### Goal
Apply the 4 patched files from `patches_fixed/` (`CombatHandlers.luau`, `SkillHandlers.luau`, `Wounds.luau`, `init.luau`) into `src/server/WeaponService/` and `src/server/survival/MeleeService/`, then verify with Rojo sourcemap/build and static guardrail checks.

### Result
- Copied `CombatHandlers.luau`, `SkillHandlers.luau`, and new `Wounds.luau` into `src/server/WeaponService/`.
- Copied `init.luau` into `src/server/survival/MeleeService/init.luau`.
- Verified `rojo sourcemap default.project.json -o sourcemap.json` (exit `0`), `rojo build default.project.json -o Test-map.rbxl` (exit `0`), and static guardrails across all 4 files (`--!strict`, `0 Motor6D`, `0 .C0/.C1`, `0 MaxTorque = 0`, `0 Anchored = true`, `0` em dash, balanced `()`/`{}`). Live Studio `F5` playtest remains unverified.


## [gemini] 2026-12-27 - Integrate 4 Special Melee Weapons, Replace ALS, and Add Dev Infinite Ammo [DONE]
### Goal
1. Port the 4 special melee weapons (`Solaris Blade` / `Greatsword`, `Forgebreaker` / `Warhammer`, `Tempest Lance` / `Halberd`, `Override Twins` / `TwinKatanas`) from `Physic-Ragdoll-test/export/special-weapons/` per `INTEGRATION_GUIDE.md` without duplicating the existing Duel server.
2. Replace `Test-map`'s old `AlsLocomotionLayer.luau` with `Physic-Ragdoll-test`'s `AlsController` (16 modules).
3. Add a server-authoritative `Infinite Ammo` toggle in the Dev Console (`DevToolsConsoleClient` + `SurvivalBootstrap` + `BackpackService` + `PistolService` + `PistolClient`).

### Result
- Updated `default.project.json` with `"$ignoreUnknownInstances": true` on `ReplicatedStorage`, `ServerScriptService`, `StarterPlayer`, and `StarterPlayerScripts` so Rojo never deletes Studio Tool/Template/Input instances.
- Copied and adapted `src/shared/AlsController/` (16 files, `--!strict`), bridged `ActiveRagdollMode`/`RagdollState`/`RagdollStaggering`/`SurvivalDownedState`/`ShdTerminalOpen`, disabled old `RagdollConfig.AlsLocomotion.Enabled = false`, and wired `AlsController.new(character)` in `src/client/init.client.luau`.
- Copied and adapted `src/shared/WeaponsController/` (24 files), `src/server/WeaponService/` (5 files), `src/client/WeaponClient.client.luau`, and `src/client/ui/WeaponHud.luau` (`--!strict`). Skipped `DuelService`/`DuelClient` overwrite to avoid duplicate Duel server conflict.
- Wired `WeaponService` (`CombatHandlers.luau` & `SkillHandlers.luau`) directly into `MonsterComponentService.ApplyHit` and `LimbHealthService.ApplyLimbDamage`, skipping `DummyArena.boot()` on the city map.
- Registered the 4 special weapons in `ShdUiTheme.luau`, `BackpackConfig.luau`, and `ShdWeaponStripClient.luau`, and stamped `ShdFirearmEquipped` in `PistolClient/init.luau` for firearm isolation.
- Added server-authoritative `Infinite Ammo` toggle (`DevInfiniteAmmo` attribute) in `DevToolsConsoleClient.luau`, `SurvivalBootstrap.luau`, `BackpackService.luau`, `PistolService/init.luau`, and `PistolClient/init.luau`.
- Verified `rojo sourcemap`, `rojo build`, and static guardrails across all 57 checked files (`0` missing `--!strict`, `0 Motor6D`, `0 .C0/.C1`, `0 MaxTorque = 0`, `0 Anchored = true`, `0` em dash). Live Studio `F5` playtest and running `build_special_weapons.luau` in Studio Command Bar remain for the user.


## [gemini] 2026-12-27 - Integrate StumbleBalance Cause-Driven Stumble System [DONE]
### Goal
Integrate `docs/StumbleBalance.luau` per `docs/INTEGRASI_STUMBLE.md`, replacing the old hardcoded `rollAcc`/`pitchAcc` stumble spring and unscaled sway with pain/fatigue-driven profile tuning, breath hunch, head droop, irregular knee buckles, arm gain, speed scaling, and directional `AddStumbleImpulse` wired cleanly across gunshot, duel hit, and exhaust stumble flows for both LocalPlayer and ServerNPC (without touching claimed files).

### Result
- Added `src/shared/ActiveRagdollController/StumbleBalance.luau` copied from `docs/StumbleBalance.luau`.
- Added `PainLevel`, `FatigueLevel`, `BuckleTimer`, `BreathPhase`, pending deferred-kick buffer fields, and `AddStumbleImpulse(worldPush, strength)` to `ActiveRagdollController` (`Types.luau`, `init.luau`, `RecoveryAndSim.luau`).
- Replaced the old `_stepDrunkStumbleMotion` `rollAcc`/`pitchAcc` spring and unscaled sway in `InjuryAndStumble.luau` with `StumbleBalance.GetProfile` / `StumbleBalance.Spring`, `Workspace:GetServerTimeNow()` reads for `SURVIVAL_ATTR.PainStumbleUntil` and `SURVIVAL_ATTR.DuelExhaustUntil`, breath hunch, `BuckleTimer`, `HeadDroopRad`, `ArmGain`, and `SpeedScale` (kept `_stepLimpMotion` spring untouched).
- Replaced old `rollKick`/`pitchKick` in `HitReactionController/init.luau` with `AddStumbleImpulse(dirUnit, 3.0 * distScale * kickScale)` (preserving `bounceKick` on `AddSpringKick`), and added `HitReactionController.TriggerStumbleImpulse` wired to `ExhaustStumble` in both `DuelClient/init.luau` and `DuelCombatService/init.luau`.
- Verified `rojo sourcemap default.project.json -o sourcemap.json`, `rojo build default.project.json -o Test-map.rbxl`, and static guardrails (`--!strict`, `0 Motor6D`, `0 .C0/.C1`, `0 MaxTorque = 0`, `0 Anchored = true`, `0` em dash, balanced `()`/`{}`). Live Studio `F5` playtest remains unverified.


## [gemini] 2026-12-27 - Upgrade Rojo to 7.8.1 and Remove Duplicate Studio Plugin [DONE]
### Goal
Update Rojo CLI and local managed Studio plugin (`RojoManagedPlugin.rbxm`) from `7.7.1` to latest `7.8.1`, and remove the duplicate local cache of Creator Store plugin `13916111004`.

### Result
- Updated `aftman.toml` from `rojo-rbx/rojo@7.7.1` to `rojo-rbx/rojo@7.8.1` and installed via `aftman install`.
- Updated `C:\Users\ASUS\AppData\Local\Roblox\Plugins\RojoManagedPlugin.rbxm` to `7.8.1` via `rojo plugin install`.
- Removed duplicate cloud plugin local cache at `C:\Users\ASUS\AppData\Local\Roblox\114232135\InstalledPlugins\13916111004`.
- Verified `rojo --version` (`Rojo 7.8.1`), `rojo sourcemap default.project.json -o sourcemap.json`, and `rojo build default.project.json -o Test-map.rbxl` all exit `0`.
- Pending user action: uninstall Creator Store plugin `13916111004` inside Roblox Studio (`Plugins -> Manage Plugins`) so Studio does not re-download it, then restart both `rojo serve` (existing PID `5520` still runs `7.7.1`) and Roblox Studio.


## [gemini] 2026-12-23 - Implement A* Pathfinding for Monster AI [DONE]
### Goal
Replace Roblox `PathfindingService` in `MonsterAiService/SmartNav.luau` with a custom grid-based A* pathfinder (`AStarPathfinder.luau`) using a binary min-heap, 8-directional octile heuristic, corner-cutting prevention, dual-height prop/slope checks, SafeShelter avoidance, frame-budget yielding, and partial-path fallback.

### Files to Touch
- `src/server/survival/MonsterAiService/AStarPathfinder.luau` (new)
- `src/server/survival/MonsterAiService/SmartNav.luau`
- `plan.md`
- `log.md`


## [copilot] 2026-12-20 - Add Monster Smooth Joint Limit Ramping [DONE]
### Goal
Add a server-side ramp that increases Monster `AnimationConstraint` torque, angular strength, and damping plus socket friction as a joint approaches its native `BallSocketConstraint` cone or twist limit.
Keep kinematic `ActiveWalk` joints unchanged and use smoothing to avoid abrupt tuning changes.

### Files to Touch
- `src/server/survival/MonsterRigBuilder/init.luau`
- `plan.md`
- `log.md`

## [copilot] 2026-12-20 - Preserve Detached Armor Collision On Death [DONE]
### Goal
Prevent full-ragdoll setup from disabling collision on armor parts already detached into the monster drop folder.

### Files to Touch
- `src/server/survival/MonsterRigBuilder/init.luau`
- `plan.md`, `log.md`

## [copilot] 2026-12-20 - Make Carving Remove Corpse Components [DONE]
### Goal
Stop spawning a separate trophy visual during corpse carving. Each carve removes one intact armor plate or elemental sac from the corpse instead.

### Files to Touch
- `src/server/survival/MonsterComponentService/DropsAndCarve.luau`
- `plan.md`, `log.md`

## [copilot] 2026-12-20 - Prevent Ragdoll Loot From Falling Through Void [DONE]
### Goal
Keep torn monster drops and carve trophies from penetrating the ground or void after the corpse switches to full ragdoll.

### Files to Touch
- `src/server/survival/MonsterComponentService/DropsAndCarve.luau`
- `plan.md`, `log.md`

## [copilot] 2026-12-20 - Fix MeshPart Loot Ground Snap [DONE]
### Goal
Fix the invalid `GetExtentsSize()` call when physical loot is a `MeshPart`, while keeping rotated loot above the raycast surface.

### Files to Touch
- `src/server/survival/MonsterComponentService/DropsAndCarve.luau`
- `plan.md`, `log.md`

## [copilot] 2026-12-20 - Add Stronger Quadruped Locomotion Bob [DONE]
### Goal
Improve visible vertical body bounce in the `Walk` and `Run` clips for all six quadruped monster species. Preserve WendigoWalker and every non-locomotion clip. Back up the current gait assets before replacing the 12 gait IDs, and inspect full-body gait previews before upload.

### Scope
- Increase profile-specific gait bounce and tune bounce frequency for walk versus gallop, with per-species vertical sway scaled to rig size.
- Render `Walk` and `Run` previews on the existing monster GLBs, bake the 12 replacement clips, and replace only those registered assets.
- Keep the prior 12 clip files, manifest, registry, and generator in `assets/blender/Monsters/backups/pre_bobbing_20261220_2154`.

### Result
- Rendered and reviewed full-body 512x512 Cycles previews for all six quadrupeds. Every model remains fully framed, with a readable compression and lift/airborne pose.
- Increased vertical bob on all 12 Walk/Run clips. Walk uses two pulses per stride, gallop uses one flight arc, and CiliwungCrawler keeps its paired-run bob.
- Uploaded 12 replacement animation assets. All are `Approved` and `Active`; only the six quadruped Walk/Run IDs changed. Wendigo and all other actions remain unchanged.
- Kept the original gait files, manifest, registry, and generator in `assets/blender/Monsters/backups/pre_bobbing_20261220_2154`.
- Verified exact loop seams, unchanged frame counts, stronger bob, valid RBXMX clips, matching manifest/registry IDs, Python syntax, strict headers and project guardrails. Rojo sourcemap and build pass. Live Studio `F5` playtest remains unverified.

## [copilot] 2026-12-20 - Rebake Six Quadruped Monster Clips [DONE]
### Goal
Apply the generated per-monster blocking script to the six quadruped species, render full-body previews with the existing models, export Roblox KeyframeSequence files, and replace their current registered animation assets only after preserving the existing clips and reviewing the bake. WendigoWalker is outside this generator's six-species scope and will remain unchanged.

### Current Status
- Rollback backup is present at `assets/blender/Monsters/backups/pre_blocking_rebake_20261220_210631` with 82 RBXMX files, the old manifest, registry, and scripts.
- Full-body Cycles contact sheets were rendered for six quadruped species at 1536x1536: `StalkerHound`, `NocturnalAlphaHound`, `RukoLurker`, `CiliwungCrawler`, `ArmoredBehemoth`, and `CinderGoliath`. `NocturnalAlphaHound` uses the existing `StalkerHound.glb` as its base model because no separate Alpha GLB exists.
- All 54 replacement RBXMX files were staged, structurally checked, and uploaded to Roblox Open Cloud. The active manifest and `MonsterAnimations.luau` now contain the new IDs. WendigoWalker remains unchanged with all nine old IDs retained.
- Pure-Python checks pass for all six species and their nine runtime clips, including finite transforms and matching loop seams.
- An earlier Blender 5.2 smoke test was blocked by sandbox access to `C:\Users\ASUS\AppData\Roaming\Blender Foundation\Blender\5.2\extensions`; the policy later changed and the render and upload completed.
- Rollback remains available from the saved manifest, registry, and 82 original RBXMX files.
- `rojo sourcemap default.project.json -o sourcemap.json` and `rojo build default.project.json -o Test-map.rbxl` pass. Roblox Studio live playtest was not run.

### Files to Touch
- `docs/monster-animations/build_monster_als_anims.py`
- `docs/monster-animations/render_blocking_previews.py`
- `tools/roblox-asset-uploader/batch_upload_monster_anims.py`
- `assets/blender/Monsters/rbxmx/`
- `assets/blender/Monsters/preview/blocking/`
- `assets/blender/Monsters/staging/blocking_rebake_20261220/`
- `assets/blender/Monsters/manifest_monster_animations.json`
- `src/shared/survival/MonsterAnimations.luau`
- `docs/monster-animations/*.md`
- `plan.md`, `log.md`

## [copilot] 2026-12-19 - Preserve Local Death Flatline [DONE]
### Goal
Keep the local player's death flatline alive when `SetLowHealthState` receives `isAlive=false`, while still stopping stale flatline audio on respawn or revive.

### Files to Touch
- `src/client/survival/SwordAudioClient/init.luau`
- `plan.md`, `log.md`

## [copilot] 2026-12-19 - Shrink Mobile Downed Dock [DONE]
### Goal
Reduce the mobile downed dock and raise it above the bottom-center weapon strip so both HUD areas remain usable.

### Files to Touch
- `src/client/survival/DownedActionWheelClient.luau`
- `plan.md`, `log.md`

## [copilot] 2026-12-19 - Re-layout Mobile Downed Actions [DONE]
### Goal
Replace the right-centered downed interaction cluster with a compact bottom-center 2x2 dock and reflow available actions without empty gaps.

### Files to Touch
- `src/client/survival/DownedActionWheelClient.luau`
- `plan.md`, `log.md`

## [copilot] 2026-12-19 - Build PC and Mobile UI Asset Pages [DONE]
### Goal
Create two standalone HTML reference pages for the Beyond the Wall UI system. The PC page documents desktop HUD, terminal, and button assets. The mobile page documents touch controls, safe-area layouts, and mobile states.

### Files to Touch
- `docs/ui-system-pc.html`
- `docs/ui-system-mobile.html`
- `plan.md`, `log.md`

## [copilot] 2026-12-19 - Raise And Shrink Mobile Stance [DONE]
### Goal
Move the stance control higher, reduce its diameter, and fix the nil localPlayer access that caused the prone callback runtime error.

### Files to Touch
- `src/client/survival/MobileControlsClient.luau`
- `src/client/ui/waist/ShdWaistHudMobileLayout.luau`
- `src/client/survival/SurvivalClientBootstrap.luau`
- `plan.md`, `log.md`

## [copilot] 2026-12-19 - Separate Mobile Stance From Jump [DONE]
### Goal
Move the mobile stance control farther above the custom jump control so their hit areas cannot overlap on compact landscape screens.

### Files to Touch
- `src/client/survival/MobileControlsClient.luau`
- `src/client/ui/waist/ShdWaistHudMobileLayout.luau`
- `plan.md`, `log.md`

## [copilot] 2026-12-19 - Remove Redundant Client Terrain Loop [DONE]
### Goal
Stop the loading screen from looping at 68 percent by removing the redundant client raycast gate. Rely on the server-proven RequestStreamAroundAsync completion before ProfileLoaded becomes true.

### Files to Touch
- `src/replicatedFirst/LoadingScreen.client.luau`
- `plan.md`, `log.md`

## [copilot] 2026-12-19 - Stop Crates And Monster Loot Falling Through Floor [DONE]
### Goal
Keep static crate visuals anchored across every cloned BasePart and snap physical monster loot to the real world surface before applying launch impulses.

### Files to Touch
- `src/server/survival/JakartaCityPopulator.luau`
- `src/server/survival/SandboxWorldBuilder.luau`
- `src/server/survival/MonsterComponentService/DropsAndCarve.luau`
- `plan.md`, `log.md`

## [copilot] 2026-12-19 - Direct Resume Spawn And Full-Screen Loading [DONE]
### Goal
Disable automatic base spawning, load the character directly at its saved resume location, clear that temporary respawn location after the initial load, and force the loading ScreenGui to cover the entire device screen.

### Files to Touch
- `src/server/survival/SurvivalBootstrap.luau`
- `src/server/survival/PlayerProfileService.luau`
- `src/replicatedFirst/LoadingScreen.client.luau`
- `plan.md`, `log.md`

## [copilot] 2026-12-19 - Strengthen Terrain Preload Around Resume [DONE]
### Goal
Prevent the loading screen from passing after only one terrain raycast. Use the server-proven stream radius of 4 and require Terrain-only hits across a 512-stud surrounding grid before completing.

### Files to Touch
- `src/replicatedFirst/LoadingScreen.client.luau`
- `plan.md`, `log.md`

## [copilot] 2026-12-19 - Gate Loading On Actual Resume Position [DONE]
### Goal
Prevent the loading screen from checking terrain at the initial base spawn. Wait until the character has replicated to the saved resume position before running the terrain stream gate.

### Files to Touch
- `src/replicatedFirst/LoadingScreen.client.luau`
- `plan.md`, `log.md`

## [copilot] 2026-12-19 - Smooth EKG Reset and Low-HP Screen Effects [DONE]
### Goal
Stop stale heartbeat audio after respawn/revive, smooth low-health EKG volume and tempo, extend the death flatline, and add progressive desaturation plus blur as vitality falls.

### Files to Touch
- `src/client/survival/SwordAudioClient/init.luau`
- `src/client/survival/VictimFeedbackClient.luau`
- `plan.md`, `log.md`

## [copilot] 2026-12-19 - Fix EKG Beep Timer Nil Error [DONE]
### Goal
Fix the Studio runtime error in `SwordAudioClient` by declaring the EKG timer clock before it is compared.

### Files to Touch
- `src/client/survival/SwordAudioClient/init.luau`
- `plan.md`, `log.md`

## [copilot] 2026-12-19 - Add Tactical CRT Loading Effects [DONE]
### Goal
Upgrade the custom loading screen with a tactical Division-style frame, CRT scanlines, noise, scan sweep, and character-by-character boot log typing while keeping the existing loading gate and progress behavior.

### Files to Touch
- `src/replicatedFirst/LoadingScreen.client.luau`
- `plan.md`, `log.md`

## [copilot] 2026-12-19 - Keep Loading Screen Until Terrain Streams [DONE]
### Goal
Prevent the custom loading screen from completing before terrain at the final character position is physically streamed. Request streaming around that position, verify a Terrain raycast hit, and retry until the terrain gate succeeds.

### Files to Touch
- `src/replicatedFirst/LoadingScreen.client.luau`
- `plan.md`, `log.md`

## [copilot] 2026-12-19 - Add Soft Limit to Held Severed Limbs [DONE]
### Goal
Apply a per-joint force ramp to severed limb debris while a player is holding it. Keep the existing BallSocket hard limits, add a runtime AnimationConstraint spring per debris joint, smooth torque/strength/damping near cone and twist limits, and remove the temporary spring on drop/release.

### Files to Touch
- `src/shared/RagdollConfig.luau`
- `src/server/survival/LimbReattachService.luau`
- `plan.md`, `log.md`

## [copilot] 2026-12-19 - Fix Missing Low-HP EKG Beep Channel [DONE]
### Goal
Add a separate short EKG beep channel alongside the existing heartbeat loop. Drive its tempo continuously from low vitality, keep it active through AgonyCurl, and retain the long flatline only on death.

### Files to Touch
- `src/shared/SoundAssets.luau`
- `src/client/survival/SwordAudioClient/AudioPool.luau`
- `src/client/survival/SwordAudioClient/init.luau`
- `src/client/survival/VictimFeedbackClient.luau`
- `plan.md`, `log.md`

## [copilot] 2026-12-19 - Make Low-HP EKG Tempo Dynamic [DONE]
### Goal
Make the low-vitality heartbeat accelerate continuously as vitality approaches 0, keep it playing through AgonyCurl, and play the existing long EKG flatline only when the character actually dies.

### Files to Touch
- `src/client/survival/SwordAudioClient/init.luau`
- `src/client/survival/VictimFeedbackClient.luau`
- `src/client/survival/SurvivalAudioWatcherClient.luau`
- `plan.md`, `log.md`

## [copilot] 2026-12-19 - Add Per-Joint Soft Limit Force Ramp [DONE]
### Goal
Add a per-joint force ramp to the shared player and ServerNPC ActiveRagdollController. Keep native BallSocket hard limits enabled, increase angular strength, damping, and torque smoothly as a joint approaches its cone or twist limit, and restore base tuning without accumulating values.

### Files to Touch
- `src/shared/RagdollConfig.luau`
- `src/shared/ActiveRagdollController/Types.luau`
- `src/shared/ActiveRagdollController/RigAndJoints.luau`, `RecoveryAndSim.luau`
- `src/shared/ActiveRagdollController/RecoveryAndSim.luau`
- `plan.md`, `log.md`

## [copilot] 2026-12-19 - Replace Low-HP Stumble With Random Limp [DONE]
### Goal
Keep low-vitality characters in ActiveWalk and apply a persistent random Left/Right simulated limp instead of entering the Stumble mode. Preserve critical AgonyCurl and other intentional stumble triggers.

### Files to Touch
- `src/shared/LimbConfig.luau`
- `src/server/LimbHealthService/init.luau`
- `src/server/init.server.luau`
- `src/server/PistolService/init.luau`
- `src/server/survival/DuelCombatService/ImpactResolver.luau`
- `src/server/survival/MeleeService/init.luau`
- `src/shared/HitReactionController/init.luau`
- `plan.md`, `log.md`

## [copilot] 2026-12-19 - Adjust Arm Vitality Floors [DONE]
### Goal
Raise the non-fatal intact-arm vitality floor from 65 to 75, and lower the severed-arm floor from 0 to 65 so only severed arms retain a 65% survival floor.

### Files to Touch
- `src/shared/LimbConfig.luau`
- `plan.md`, `log.md`

## [gemini] 2026-12-19 - Normalize Monster Audio Volume & Add Bus Limiter [DONE]
### Goal
Lower and normalize monster SFX volumes so stacked roars, telegraphs, impacts, deaths, and footsteps are comfortable on headphones instead of painfully loud. Lower `SG_Monsters` bus default volume, tighten monster roll-off minimum distances, rebalance layered monster volumes in `SwordAudioClient`, `CharacterLoopAudio`, and `MonsterAnimClient`, and attach a transparent `CompressorSoundEffect` safety limiter on `SG_Monsters`.

### Files to Touch
- `src/shared/SoundAssets.luau`
- `src/client/survival/SwordAudioClient/AudioPool.luau`
- `src/client/survival/SwordAudioClient/init.luau`
- `src/client/survival/SwordAudioClient/CharacterLoopAudio.luau`
- `src/client/survival/MonsterAnimClient.luau`
- `plan.md`, `log.md`

## [gemini] 2026-12-19 - Fix Monster Pathfinding Clipping Into Props (Bench/Crates) [DONE]
### Goal
Prevent Wendigo and other monsters from walking straight into and getting stuck inside waist-high solid props like the Mastery & Perk Bench. Fix `SmartNav.luau` (verify line-of-walkability on the `< 9.5` stud shortcut, add dual-height + width horizontal obstacle checks so tall monsters detect waist-high benches/crates) and `SlotStep.luau` (`moveSlotAlong` checks horizontal collision with normal dot-product guard so monsters slide around obstacles instead of clipping inside).

### Files to Touch
- `src/server/survival/MonsterAiService/SmartNav.luau`
- `src/server/survival/MonsterAiService/SlotStep.luau`
- `plan.md`, `log.md`

## [gemini] 2026-12-19 - Fix Wendigo ALS Walk Lagging Feet (Michael Jackson Lean) [DONE]
### Goal
Fix the bipedal Wendigo ALS foot IK feedback lock in `MonsterAnimClient.luau` where `stepBipedFootPin` froze `leg.PlantedXZ` permanently in world space with no drift limit while walking and `stepNativeFootIKBlending` ignored `pin.PinWeight` and dragged swinging feet with a lagging lerp target. Switch bipedal walking to XZ-preserving vertical ground-conform Foot IK (with bounded idle plant drift) and respect `pin.PinWeight` directly.

### Files to Touch
- `src/client/survival/MonsterAnimClient.luau`
- `plan.md`, `log.md`

## [gemini] 2026-12-19 - Add Iron Wall Gate Wing Foundation Plinths [DONE]
### Goal
Ground sloped Iron Wall gates (`EastAvenue`, `SouthWest`, `WestTwinRoad`) by adding left/right concrete wing foundation plinths (`PlinthL` / `PlinthR`) under each gate pillar while keeping the central 24-stud doorway completely open. Apply live in Studio Edit mode and persist in `SandboxWorldBuilder.luau`.

### Files to Touch
- `src/server/survival/SandboxWorldBuilder.luau`
- `plan.md`, `log.md`

## [gemini] 2026-12-19 - Fix Loading Audio Bus Stuck at Zero Volume [DONE]
### Goal
Fix the attribute name mismatch in `LoadingScreen.client.luau` (`PerfCombatSfxPct` -> `ShdCombatSfxPct`) so finishing the loading screen no longer tweens all managed audio buses (`SG_Weapons`, `SG_MeleeDuel`, `SG_Monsters`, `SG_Vitals`, `SG_UI`, `SG_Ambience`) back down to `0.00`.

### Files to Touch
- `src/replicatedFirst/LoadingScreen.client.luau`
- `plan.md`, `log.md`

## [copilot] 2026-12-19 - Fix Loading Audio Type Mismatch [DONE]
### Goal
Preload every registered audio asset with Sound instances instead of string URLs, so Studio requests the Sound asset type and does not report Asset type does not match requested type.

### Files to Touch
- `src/replicatedFirst/LoadingScreen.client.luau`
- `plan.md`, `log.md`

## [copilot] 2026-12-19 - Fix Floating Iron Wall Visual [DONE]
### Goal
Set the scaled Iron Wall visual CFrame after resizing so the final transform cannot retain an import-time pivot offset.

### Files to Touch
- `src/server/survival/SandboxWorldBuilder.luau`
- `plan.md`, `log.md`

## [copilot] 2026-12-19 - Preload Loading Audio & Skybox + Segmented Live Log [DONE]
### Goal
Make the loading screen wait for every registered SoundAssets ID and every active Sky texture to finish preloading before audio is unmuted, with segmented progress and a real-time command-style boot log.

### Files to Touch
- `src/replicatedFirst/LoadingScreen.client.luau`
- `plan.md`, `log.md`

## [copilot] 2026-12-19 - Restore Loading Audio on Sequence Failure [DONE]
### Goal
Guarantee that loading-screen audio mute is released when the loading sequence throws, instead of leaving every sound muted until the player rejoins.

### Files to Touch
- `src/replicatedFirst/LoadingScreen.client.luau`
- `plan.md`, `log.md`

## [copilot] 2026-12-19 - Fix MonsterAnimClient Studio Parse Errors [DONE]
### Goal
Remove unsupported trailing commas in the `stepNativeFootIKBlending` signature and call so the client module parses in Roblox Studio.

### Files to Touch
- `src/client/survival/MonsterAnimClient.luau`
- `plan.md`, `log.md`

## [copilot] 2026-12-19 - Unify Monster ALS Foot IK Blending [DONE]
### Goal
Use one common player-style foot IK blend for every monster species: lerped world targets, stance/swing weight blending, and combat-pose suppression. Wendigo now uses the same path as quadruped monsters instead of a separate fast path.

### Files to Touch
- `src/client/survival/MonsterAnimClient.luau`
- `plan.md`, `log.md`

## [copilot] 2026-12-19 - Fix Melee applyHit Missing Attacker Character [DONE]
### Goal
Pass the valid swing character into `applyHit` so melee weapon upgrade lookup cannot index an undeclared nil identifier.

### Files to Touch
- `src/server/survival/MeleeService/init.luau`
- `plan.md`, `log.md`

## [copilot] 2026-12-19 - Soften Wendigo Foot IK Pin [DONE]
### Goal
Prevent the immediate `1.0` IK pin from stretching Wendigo legs into an extreme pose. Lerp the target and cap stance pin weight at `0.78`, while keeping contact-based stance detection.

### Files to Touch
- `src/client/survival/MonsterAnimClient.luau`
- `plan.md`, `log.md`

## [copilot] 2026-12-19 - Remove Wendigo Foot-Tracking Delay [DONE]
### Goal
Stop using server stride phase to decide Wendigo stance feet. Detect stance from actual foot-ground clearance and apply the pinned target immediately, so feet follow each step without drag or late catch-up.

### Files to Touch
- `src/client/survival/MonsterAnimClient.luau`
- `plan.md`, `log.md`

## [copilot] 2026-12-19 - Fix Wendigo Walk/Idle Foot Sliding & Attack Clip Triggers [DONE]
### Goal
Pin Wendigo stance feet in world space for Walk and Idle, preserve animated swing motion, suppress foot IK during combat poses, and map runtime Wendigo pose names to the uploaded attack clips.

### Files to Touch
- `src/client/survival/MonsterAnimClient.luau`
- `src/server/survival/MonsterRigBuilder/MonsterAlsAnimator.luau`
- `plan.md`, `log.md`

## [copilot] 2026-12-19 - Bake & Upload WendigoWalker ALS v2 [DONE]
### Goal
Apply the supplied WendigoWalker v2 generator, bake only WendigoWalker, inspect the walk review sheet, then upload the new clips and refresh MonsterAnimations.

### Files to Touch
- `assets/blender/Monsters/build_monster_als_anims.py`
- `assets/blender/Monsters/manifest_monster_animations.json`
- `src/shared/survival/MonsterAnimations.luau`
- `plan.md`, `log.md`

## [copilot] 2026-12-19 - WendigoWalker V7 Orbit Walk LookDev [IN PROGRESS]
### Goal
Build a render-ready Blender scene from the supplied V7 model:
1. Bake and apply the V7 2K PBR maps.
2. Put the Wendigo on a 60fps in-place ALS walk action.
3. Orbit the portrait camera around the character while keeping calibration balls inside frame.
4. Save a packed `.blend` only, with no final render.

### Files to Touch
- `assets/blender/Monsters/wendigowalker_bipedal_v7_2k.py`
- `assets/blender/Monsters/wendigo_v7_orbit_walk_lookdev.py`
- `plan.md`, `log.md`

## [copilot] 2026-12-19 - WendigoWalker 2K Render-Ready Blend [DONE]
### Goal
Upgrade the Wendigo atlas to 2K and provide a packed Blender scene for user-controlled rendering:
1. Upscale the five source PBR atlases to 2048x2048 and wire them into the imported GLB material.
2. Save a blend-only scene with Cycles, portrait camera framing, studio lighting, and the stray GLB cube hidden.
3. Pack all five maps into the `.blend`; do not render output frames.

### Files to Touch
- `assets/blender/Monsters/wendigo_lookdev_1080x1920.py`
- `plan.md`, `log.md`

## [gemini] 2026-12-19 - Port WendigoWalker Simulator Motion to Runtime [IN PROGRESS]
### Goal
Match the WendigoWalker runtime animation to the user-provided HTML simulator while preserving ALS behavior for other species:
1. Use the simulator's clip timings and pose phases for Wendigo locomotion, turns, attacks, roar, spit, and stagger.
2. Drive the Wendigo through its procedural `AnimationConstraint.Transform` path so legacy ALS tracks cannot override the simulator-derived poses.
3. Keep the existing terrain foot IK and restore correct AI pose-state mapping.

### Supplied Wendigo ALS v2 Patch [DONE]
Apply the supplied archive without changing quadruped species:
1. Use pure vertical ground-conform IK for the bipedal Wendigo ALS fast-path.
2. Preserve the existing animated XZ foot positions from the Wendigo clips.
3. Suppress foot IK during active Wendigo combat poses.

### Files to Touch
- `src/server/survival/MonsterRigBuilder/BipedAnimLoop.luau`
- `src/client/survival/MonsterAnimClient.luau`
- `plan.md`, `log.md`

## [gemini] 2026-12-19 - Restrict Crater Perimeter Monsters & Add Cinder-Timed Reinforcements [DONE]
### Goal
Keep Ring 3 perimeter monsters outside the CinderGoliath boss arena, prevent ordinary dynamic encounters from spawning inside it, and spawn at most two nearby reinforcements at boss-health thresholds. Handle steep monster falls with a temporary full ragdoll and fall damage.

### Files to Touch
- `src/server/survival/EncounterSpawnerService.luau`
- `src/server/survival/SurvivalBootstrap.luau`
- `src/server/survival/MonsterAiService/init.luau`
- `src/server/survival/MonsterAiService/SlotStep.luau`
- `src/server/survival/MonsterAiService/Types.luau`
- `plan.md`, `log.md`

## [gemini] 2026-12-18 - Fix Monster AI Close-Proximity Reaction & Direct-Sight Chase Persistence [DONE]
### Goal
Fix two monster AI issues in `SlotStep.luau`:
1. **Prevent Premature Chase Give-Up on Flat Ground**: Compute `hasDirectSight` before the chase leash/separation check and extend `maxChaseSeparation` + `chaseLeashLimit` while the monster has direct line of sight (so monsters don't quit after 1 second of sprinting on open ground). Slightly increase `MEMORY_HOLD_SEC` (`7.0s`).
2. **Reliable Close-Proximity & Return-Phase Reaction**: Add a 360-degree close-proximity awareness radius (`14.0` studs standing/walking, `8.5` studs crouching, `4.5` studs prone with LOS; `6.5` studs unconditional bump sense), raise baseline hearing range, and allow `Return`-phase monsters to react to nearby/approaching players without `Return <-> Chase` flip-flopping.

### Files to Touch
- `src/server/survival/MonsterAiService/SlotStep.luau`
- `plan.md`, `log.md`

## [gemini] 2026-12-18 - Restrict CinderGoliath to Single Volcano Center Spawn [DONE]
### Goal
Ensure only 1 `CinderGoliath` spawns in the world, fixed in the middle of the Ring 3 volcano crater (`Ring3CraterCenter`):
1. **Single Spawn Point (`MonsterConfig.luau`)**: Remove `Ring3CinderGoliathWest`, `Ring3CinderGoliathEast`, and `Ring3CinderGoliathFarWest`, keeping only `Ring3CinderGoliathApex` centered in the volcano crater (`WorldPos = Vector3.new(-220.0, -16.0, -2585.0)`).
2. **Disable Dynamic Encounter Spawns (`EncounterSpawnerService.luau`)**: Remove `CinderGoliath` from `ZONE_SPECIES_WEIGHTS.Ring3GroundZero` and redistribute weights to the other Ring 3 species so no extra `CinderGoliath` instances spawn near players.
3. **Exact Center Placement (`MonsterAiService/init.luau`)**: Set `scatterRadius = 0.0` for `CinderGoliath` so the single boss spawns deterministically in the volcano center without scattering away.

### Files to Touch
- `src/shared/survival/MonsterConfig.luau`
- `src/server/survival/EncounterSpawnerService.luau`
- `src/server/survival/MonsterAiService/init.luau`
- `plan.md`, `log.md`

## [gemini] 2026-12-15 - Fix SmartNav Circle-Spinning (Ignore Walkable Slopes, Clear-Path Fastpath & Pivot-Safe Stuck Check) [DONE]
### Goal
Eliminate the spinning-in-circles bug in `SmartNav.luau` & `SlotStep.luau`:
1. **Ignore Walkable Slopes in Obstacle Raycasts (`SmartNav.luau`)**: Only treat torso-height ray hits as obstacles when `hit.Normal.Y < MIN_WALKABLE_NORMAL_Y`.
2. **Clear-Path Fastpath & Committed Detour (`SmartNav.luau`)**: Follow `goalDir` directly when clear (`directDanger < 0.35`); when blocked, commit to the nearest forward-hemisphere clear angle (`+-28, +-56, +-85, +-115 deg`) with a `2.5s` bias lock.
3. **Pivot-Safe Stuck Monitor (`SlotStep.luau`)**: Only tick `updateStuckMonitor` while translating forward (`alignDot >= 0.50`), never during pivot-in-place.

### Files to Touch
- `src/server/survival/MonsterAiService/SmartNav.luau`
- `src/server/survival/MonsterAiService/SlotStep.luau`
- `plan.md`, `log.md`

## [gemini] 2026-12-15 - Add Cinematic Lower-Third Loading Screen with Map Slideshow, Last-Position/Render Gate & Loading Audio Mute [DONE]
### Goal
Add a full-screen `ReplicatedFirst` loading screen (Option C: Cinematic Lower-Third) with map photo slideshow that keeps all game audio muted until the character is at its final/last saved position and the surrounding world is streamed and rendered:
1. **ReplicatedFirst Mapping & Slideshow Config (`default.project.json`, `src/replicatedFirst/LoadingScreenSlides.luau`)**: Map `ReplicatedFirst` in Rojo and define a 6-zone South Jakarta slideshow config supporting `rbxassetid://` map photos with smooth crossfade, subtle Ken Burns motion, and zone captions (with clean atmospheric fallback when an image ID is empty).
2. **Server Resume Position Handshake (`SurvivalTypes.luau`, `PlayerProfileService.luau`)**: Replicate `SurvivalResumePos` (`Vector3`) on `Player` after `positionCharacterForWorldResume` pivots the character (and before `SurvivalProfileLoaded = true`) so the client can verify the character has physically arrived at its last saved coordinates.
3. **Full Audio Mute During Loading (`PerformanceTierClient.luau`, `LoadingScreen.client.luau`)**: Set `SurvivalLoadingActive = true` at frame 0, force all `SoundGroup` volumes to `0` while loading (including any `Sound` created without a `SoundGroup`, such as default `RbxCharacterSounds`, routed through a temporary `SG_LoadingMute` group), and smoothly restore user volumes when loading completes.
4. **End-to-End Load & Render Gate (`src/replicatedFirst/LoadingScreen.client.luau`)**: Wait for `game:IsLoaded()`, `SurvivalProfileLoaded == true`, character + `HumanoidRootPart` arrival at `SurvivalResumePos` (when present), streamed terrain/floor geometry under the character, `ContentProvider:PreloadAsync` for the character + queue settle, and several rendered frames (`RunService.RenderStepped`) before unmuting audio and fading out.

### Files to Touch
- `default.project.json`
- `src/shared/survival/SurvivalTypes.luau`
- `src/server/survival/PlayerProfileService.luau`
- `src/client/ui/PerformanceTierClient.luau`
- `src/replicatedFirst/LoadingScreenSlides.luau`
- `src/replicatedFirst/LoadingScreen.client.luau`
- `plan.md`, `log.md`

## [gemini] 2026-12-15 - AAA Smart Monster Navigation (SmartNav: Context Steering, String-Pulled Pathfinding, Stuck Recovery & Pack Flanking) [DONE]
### Goal
Upgrade monster pathfinding and local navigation to be genuinely smart, smooth, and obstacle-aware across slopes, buildings, cars, cliffs, and packs without ever stalling `Heartbeat`:
1. **Dedicated Navigation Engine (`MonsterAiService/SmartNav.luau`)**:
   - **Async Pathfinding + String-Pulling + Unreachable Fallback**: Non-blocking `PathfindingService:ComputeAsync` (capped concurrency) with waypoint simplification/lookahead, plus automatic ground-offset fallback when a player is on an off-navmesh roof/ledge so monsters navigate to the nearest reachable base/ramp.
   - **12-Direction Context Steering (Interest vs Danger)**: Staggered `10 Hz` whisker raycasts at chest height (detects walls, cars, pillars, trees) + ground slope (`<= 42 deg`) + cliff drop-off (`<= 6.5` studs) + shelter border + hysteresis/detour bias so monsters flow smoothly around obstacles with zero oscillation or wall-bumping.
   - **Stuck Detector & Unstuck Recovery**: Monitors real displacement every `0.65s`; when wedged, flips detour bias, marks a temporary repulsion point, and triggers a nudged path recompute.
   - **Pack Flanking**: Spreads multiple monsters chasing the same player onto left/right flank angles until close range so packs surround instead of conga-lining.
2. **Wire into `SlotStep.luau`**: Replace inline `resolvePathMoveDir` / `findSmoothWalkableDir` with `SmartNav` calls for `Patrol`, `Return`, and `Chase`.

### Files to Touch
- `src/server/survival/MonsterAiService/SmartNav.luau` (new)
- `src/server/survival/MonsterAiService/SlotStep.luau`
- `plan.md`, `log.md`

## [gemini] 2026-12-15 - Fix Stuck Spotted State, Block Blind Attacks & Smooth Slope-Aware Pathfinding [DONE]
### Goal
Fix three AI playtest issues in `MonsterAiService/SlotStep.luau`:
1. **Accurate `MonsterAlertState` & Escape Distance Drop**: Drop target and immediately reset `MonsterAlertState = "None"` when player escapes beyond max chase distance (`max(AggroRange * 1.45, 72)` studs) or when reaching `lastKnownTargetPos` without regaining sight; report `"Spotted"` only with live direct sight (`hasDirectSight`).
2. **Strictly Require Direct LOS for All Attacks**: Gate `TailLash`, `Charge`, `Pounce`, `Shriek`, `Melee`, and `Spit` strictly on `hasDirectSight == true` so monsters never attack through walls, hills, or cover.
3. **Smooth Lookahead Pathing & Proactive Slope Avoidance**: Tighten walkable slope threshold (`42 deg`), add a `2.8`-stud multi-angle slope avoidance probe (`0, ±30, ±60, ±90 deg`) + smoothed steering vector (`smoothedNavDir`) so monsters curve cleanly around steep slopes instead of slamming into them.

### Files to Touch
- `src/server/survival/MonsterAiService/SlotStep.luau`
- `plan.md`, `log.md`

## [gemini] 2026-12-15 - Head-First Turning (Zero Sliding), TurnL/TurnR Blend & Combat-Only Sidestep (All Monsters) [DONE]
### Goal
Eliminate sideways sliding on patrol/return/chase paths across all 7 monster species (including `StalkerHound`) so monsters turn head-first with visible `TurnL`/`TurnR` animations, and only sidestep when a player target is visibly engaged:
1. **Head-First Path Steering (`SlotStep.luau`)**: Add `steerAndMoveAlongPath` that rotates `slot.Yaw` first, pivots in place when heading error `> 60 deg` (`alignDot < 0.50`), curves forward along `curFwd` (never raw `navDir`), and restricts lateral sidestepping strictly to `Chase` when `canTrackLive == true`.
2. **Prominent `TurnL`/`TurnR` ALS Blending (`MonsterAlsAnimator.luau`)**: Lower turn threshold (`0.18` rad/s), scale `TurnL`/`TurnR` weight up to `0.95` during pivot-in-place (attenuating `Idle` weight so it does not drown out the turn), and drive turn clip speed from `yawRateRad`.

### Files to Touch
- `src/server/survival/MonsterAiService/SlotStep.luau`
- `src/server/survival/MonsterRigBuilder/MonsterAlsAnimator.luau`
- `plan.md`, `log.md`

## [gemini] 2026-12-15 - Smart Monster AI Detection & Slope-Conforming Attack Telegraphs [DONE]
### Goal
Upgrade enemy AI intelligence and fix attack direction telegraphs clipping into sloped terrain:
1. **Smart Enemy Detection & Pursuit (`SlotStep.luau`)**:
   - Multi-point LOS (head/chest + torso) so slopes/low cover do not falsely blind monsters.
   - Vision cone (front FOV + peripheral) combined with 360-deg footstep/sprint hearing and close-proximity sense.
   - Last-Known-Position (LKP) memory (`5.5s` investigation when LOS breaks), `Return`-phase re-aggro, pack roar alerting (`52` studs), and subtle target velocity lead on Charge/Pounce/Spit telegraphs.
2. **Slope-Conforming Attack Telegraphs (`MonsterTelegraphClient.luau`)**:
   - Subdivide corridor rails, center axis, and cap into terrain-hugging segments (`8` lengthwise, `4` cap) with cached ground height sampling and slope-aligned sweeping chevrons (`+0.16` clearance).
   - Sample per-vertex terrain elevation around GroundSlam/Spit rings so outer arcs, cross ticks, and inner sweep rings drape cleanly over hills without clipping underneath slopes.

### Files to Touch
- `src/server/survival/MonsterAiService/SlotStep.luau`
- `src/client/survival/MonsterTelegraphClient.luau`
- `plan.md`, `log.md`

## [gemini] 2026-12-15 - Regenerate Creepy WendigoWalker Walk & Run Animations (Blender 5.2 + Open Cloud) [DONE]
### Goal
Replace `WendigoWalker_Walk` (and matching `WendigoWalker_Run`) with a genuinely unsettling horror-stalk locomotion:
1. **Creepy Wendigo Walk & Run (`build_monster_als_anims.py`)**: Deep predatory forward hunch, asymmetric crooked spine/hip limp, off-beat skewed stride cadence (`1.45s`), uncanny Kubrick-stare cocked & twitching head, and long hanging scythe-arms dragging/twitching asynchronously.
2. **Visual Verification & Selective Open Cloud Upload**: Render `MONSTER_WENDIGOWALKER_SHEET.png`, inspect it visually, upload only `WendigoWalker_Walk` and `WendigoWalker_Run` via `batch_upload_monster_anims.py --force-clips`, regenerate `src/shared/survival/MonsterAnimations.luau`, and verify with Rojo.

### Files to Touch
- `assets/blender/Monsters/build_monster_als_anims.py`
- `tools/roblox-asset-uploader/batch_upload_monster_anims.py`
- `assets/blender/Monsters/manifest_monster_animations.json`
- `src/shared/survival/MonsterAnimations.luau`
- `plan.md`, `log.md`

## [gemini] 2026-12-15 - Fix Heartbeat Stall from Synchronous PathfindingService:ComputeAsync Storm [DONE]
### Goal
Fix monster AI freeze (both natural patrol and Dev Mode Hostile attacks) caused by `resolvePathMoveDir` calling yielding `PathfindingService:ComputeAsync` synchronously inside `RunService.Heartbeat` and re-triggering every frame when `#PathWaypoints == 0`:
1. **Async Non-Blocking Pathfinding (`SlotStep.luau`)**: Dispatch `path:ComputeAsync` inside `task.spawn` with per-slot in-flight guard (`pathComputing[slot]`), global concurrency cap (`MAX_CONCURRENT_PATH_COMPUTES = 4`), strict cooldown gating (`nowClock >= slot.NextPathComputeAt`), backoff on failed paths, and 220-stud player proximity filter for patrol pathfinding so `Heartbeat` never yields or floods `PathfindingService`.

### Files to Touch
- `src/server/survival/MonsterAiService/SlotStep.luau`
- `plan.md`, `log.md`

## [gemini] 2026-12-15 - Fix Monster AI Freeze (Missing ZoneConfig, Scoped hasLineOfSight, Dev Hostile SafeShelter Targeting) [DONE]
### Goal
Fix the runtime crash freezing all monsters (especially Dev-spawned Hostile monsters):
1. **Fix `SlotStep.luau` Crash & Scope**: Add missing `ZoneConfig` require and hoist `hasLineOfSight` out of `findNearestTarget`'s `for` loop so both player and bandit LOS checks work without throwing `attempt to index nil` / `attempt to call nil`.
2. **Allow Dev-Spawned Hostile Monsters in SafeShelter (`WorldHelpers.luau`, `SlotStep.luau`)**: Add optional `allowSafeShelter` parameter to `isValidPlayerTarget` and pass `isDevSlot(slot)` so Dev-spawned `Hostile` monsters can aggro, chase, pounce, and attack players even when tested inside `SafeShelter`.
3. **Fix Missing `wh.` Prefix & Isolate Heartbeat (`MonsterAiService/init.luau`)**: Fix `wh.isInsideOrNearShelter` in `NotifyDecoyLure` and guard per-slot `stepSlot` calls in `Heartbeat` so one slot error cannot freeze all monsters.

### Files to Touch
- `src/server/survival/MonsterAiService/SlotStep.luau`
- `src/server/survival/MonsterAiService/WorldHelpers.luau`
- `src/server/survival/MonsterAiService/init.luau`
- `plan.md`, `log.md`

## [gemini] 2026-12-15 - Fix Monster FullRagdoll Death Jitter (Root Collision, Socket Friction & Client IK Disable) [DONE]
### Goal
Fix monster death ragdoll jittering so corpses settle cleanly like player ragdolls:
1. **Disable `HumanoidRootPart.CanCollide` & Switch Humanoid to `Physics` (`MonsterRigBuilder/init.luau`)**: Prevent `Root` from fighting `LowerTorso` and ground contacts during `FullRagdoll`, and set `BallSocketConstraint.MaxFrictionTorque` + `Restitution = 0` so limbs damp naturally without bouncing against cone limits.
2. **Keep `ComponentParts` Non-Colliding (`MonsterRigBuilder/init.luau`)**: Ensure armor/organ props welded to body parts never collide with `BodyParts` when limbs become `CanCollide = true`.
3. **Disable Client `IKControl` on Death (`MonsterAnimClient.luau`)**: Set `IkControl.Weight = 0` and `Enabled = false` when `MonsterAlive == false` so client foot IK never pulls dead limbs.

### Files to Touch
- `src/server/survival/MonsterRigBuilder/init.luau`
- `src/client/survival/MonsterAnimClient.luau`
- `plan.md`, `log.md`

## [gemini] 2026-12-15 - Bandit NPC vs Monster Mutual Combat (Saling Serang) [DONE]
### Goal
Enable mutual combat between Bandit Scavenger NPCs (`NpcDuelistService.luau`) and Monsters (`MonsterAiService`):
1. **Bandit Targets Monsters (`NpcDuelistService.luau`)**: When no player is within immediate range (`<= 22` studs), Bandit NPCs acquire nearby living monsters (`<= 32` studs), approach them, and strike using `MonsterComponentService.ApplyHit(nil, ...)` with balanced scavenger damage.
2. **Monsters Target Bandits (`Types.luau`, `init.luau`, `SlotStep.luau`)**: Add `TargetNpc: Model?` to `MonsterSlot` so monsters without a player target aggro nearby `BanditScavenger` NPCs (with LOS check), chase, and deal melee damage to them.

### Files to Touch
- `src/server/survival/MonsterAiService/Types.luau`
- `src/server/survival/MonsterAiService/init.luau`
- `src/server/survival/MonsterAiService/SlotStep.luau`
- `src/server/survival/NpcDuelistService.luau`
- `plan.md`, `log.md`

## [gemini] 2026-12-15 - Raise Daytime Monster Active Population Floor (80%-100%) [DONE]
### Goal
Prevent monster spawns from feeling empty during daytime by raising the minimum active population per species in `MonsterAiService/init.luau` from `1..maxCount` to `ceil(maxCount * 0.80)..maxCount` during daytime (and `maxCount` at night).

### Files to Touch
- `src/server/survival/MonsterAiService/init.luau`
- `plan.md`, `log.md`

## [gemini] 2026-12-15 - Split Monster Attack3 Clips in Blender & ALS Animator [DONE]
### Goal
Separate shared `Attack2` skills into dedicated `Attack3` Blender keyframe clips for all 7 species (`WendigoWalker_Attack3` = Pounce, `CinderGoliath_Attack3` & `ArmoredBehemoth_Attack3` = TailWhip/Charge, `CiliwungCrawler_Attack3` = TailLash, Hound/Lurker `Attack3` = ChargeLunge), upload the 7 new clips, regenerate `MonsterAnimations.luau`, and wire `Attack3` into `MonsterAlsAnimator.luau`.

### Files to Touch
- `assets/blender/Monsters/build_monster_als_anims.py`
- `tools/roblox-asset-uploader/batch_upload_monster_anims.py`
- `assets/blender/Monsters/manifest_monster_animations.json`
- `src/shared/survival/MonsterAnimations.luau`
- `src/server/survival/MonsterRigBuilder/MonsterAlsAnimator.luau`
- `plan.md`, `log.md`

## [gemini] 2026-12-15 - Mobile Smart Stance Button (Opsi A) [DONE]
### Goal
Consolidate the two cramped `38x38` mobile stance buttons (`CRCH` & `PRN` near bottom-center) into a single `46x46` **Smart Stance** button (`MobileStanceBtn`) above Custom Jump (`right: 16, bottom: 142`):
1. **Tap (< 0.28s)**: Toggle `Stand` <-> `Crouch` (or stand up from `Prone`).
2. **Hold (>= 0.28s)**: Immediately trigger `Prone` at the 0.28s threshold with a live hold-progress fill bar.
3. **Harmonizer Sync**: Position `MobileStanceBtn` cleanly in `ShdWaistHudMobileLayout.luau` without overwriting its dynamic state label/colors.

### Files to Touch
- `src/client/survival/MobileControlsClient.luau`
- `src/client/ui/waist/ShdWaistHudMobileLayout.luau`
- `plan.md`, `log.md`

## [gemini] 2026-12-15 - Species-Specific Monster ALS Animations (7 Species x 8 Clips) [DONE]
### Goal
Rebuild Monster ALS Blender animations so each of the 7 monster species (`StalkerHound`, `NocturnalAlphaHound`, `RukoLurker`, `CiliwungCrawler`, `ArmoredBehemoth`, `CinderGoliath`, `WendigoWalker`) has its own distinct gait, posture, idle, turn, attack, and stagger clips:
1. **Blender 5.2 Per-Species Clip Suite (`assets/blender/Monsters/build_monster_als_anims.py`)**:
   - Generate `56` species-specific `.rbxmx` clips (`<SpeciesId>_Idle`, `Walk`, `Run`, `TurnL`, `TurnR`, `Attack1`, `Attack2`, `Stagger`) with distinct anatomical biomechanics and render EEVEE contact sheets per species.
2. **Open Cloud Batch Upload (`tools/roblox-asset-uploader/batch_upload_monster_anims.py`)**:
   - Upload all `56` species-specific clips to Open Cloud and regenerate `src/shared/survival/MonsterAnimations.luau` with `GetSpeciesClip(speciesId, actionKey)` and `HasSpeciesClips(speciesId)`.
3. **Per-Species ALS Blending (`MonsterAlsAnimator.luau`, `BipedAnimLoop.luau`)**:
   - Load and blend clips by `rig.SpeciesId`, keeping `MonsterAnimClient.luau` native `IKControl` Foot/Terrain IK blending active on top.

### Files to Touch
- `assets/blender/Monsters/build_monster_als_anims.py`
- `tools/roblox-asset-uploader/batch_upload_monster_anims.py`
- `assets/blender/Monsters/manifest_monster_animations.json`
- `src/shared/survival/MonsterAnimations.luau`
- `src/server/survival/MonsterRigBuilder/MonsterAlsAnimator.luau`
- `src/server/survival/MonsterRigBuilder/BipedAnimLoop.luau`
- `plan.md`, `log.md`

## [gemini] 2026-12-15 - Fix nil `tool` Reference in PistolService Hit Handlers [DONE]
### Goal
Fix `attempt to index nil with 'GetAttribute'` at `PistolService:723` (and the matching bug at line `807`) where `tool` was referenced instead of `gunTool`.

### Files to Touch
- `src/server/PistolService/init.luau`
- `plan.md`, `log.md`

## [gemini] 2026-12-15 - Add 6 R15 Stance Transition Animations (Stand / Crouch / Prone) [DONE]
### Goal
Create, upload, and wire 6 non-looped stance transition animations (`Stance_StandToCrouch`, `Stance_CrouchToStand`, `Stance_StandToProne`, `Stance_ProneToStand`, `Stance_CrouchToProne`, `Stance_ProneToCrouch`) in `WeaponAnimations.luau` and `AlsLocomotionLayer.luau`.

### Files to Touch
- `assets/blender/R15CombatRig/build_r15_stance_transitions.py`
- `assets/blender/R15CombatRig/manifest_animations.json`
- `src/shared/WeaponAnimations.luau`
- `src/shared/ActiveRagdollController/AlsLocomotionLayer.luau`
- `src/shared/ActiveRagdollController/Types.luau`
- `plan.md`, `log.md`

## [gemini] 2026-12-15 - Monster ALS Blender Animations, Smooth Blending & Terrain IK Blending [DONE]
### Goal
Upgrade Monster animations from pure procedural to a full **Monster ALS (Advanced Locomotion System)** with Blender 5.2 keyframe clips, smooth multi-track animation blending, and native AJU Terrain/Foot IK blending:
1. **Blender 5.2 Monster ALS Rig & Keyframe Clips (`assets/blender/Monsters/build_monster_als_anims.py`)**:
   - Build Quadruped & Bipedal Wendigo armatures matching `MonsterRigBuilder` bone/part names (`LowerTorso`, `UpperTorso`, `Head`, `Tail`, `FL/FR/RL/RR_UpperLeg`, `*_LowerLeg`, `*_Foot`).
   - Author & render EEVEE contact sheets for core ALS clips:
     - Quadruped (`MonsterQ_*`): `Idle`, `Walk`, `Run`, `TurnL`, `TurnR`, `MeleeWindup`, `MeleeStrike`, `Pounce`, `Spit`, `Stagger`
     - Bipedal Wendigo (`MonsterB_*`): `Idle`, `Walk`, `Run`, `Swipe`, `Pounce`, `Shriek`, `Stagger`
   - Export `.rbxmx` KeyframeSequences and batch upload to Open Cloud -> `assets/blender/Monsters/manifest_monster_animations.json` & `src/shared/survival/MonsterAnimations.luau`.
2. **Monster ALS Controller & Smooth Animation Blending (`src/server/survival/MonsterRigBuilder/MonsterAlsAnimator.luau`, `BipedAnimLoop.luau`)**:
   - Drive `Humanoid.Animator` with smooth `AdjustWeight` / `CrossFade` (`0.16s-0.28s`) gait blending (`Idle` <-> `Walk` <-> `Run` + `TurnL/R` additive lean) and `Action2/3` combat overlays (`Melee`, `Pounce`, `Spit`, `Shriek`, `Stagger`), with `ProceduralMonsterAnim` fallback if any clip is unloaded.
3. **Terrain & Foot IK Blending (`src/client/survival/MonsterAnimClient.luau`)**:
   - Attach per-limb `IKControl` (`FL`, `FR`, `RL`, `RR` feet in `Position` mode) driven by terrain raycast + stance/swing weight blending (`Weight` smoothly interpolated `0..1` by gait phase, disabled during `FullRagdoll`/`Pouncing`), plus `ProceduralMonsterAnim` fallback when ALS clips are not active.

### Files to Touch
- `assets/blender/Monsters/build_monster_als_anims.py`
- `tools/roblox-asset-uploader/batch_upload_monster_anims.py`
- `assets/blender/Monsters/manifest_monster_animations.json`
- `src/shared/survival/MonsterAnimations.luau`
- `src/server/survival/MonsterRigBuilder/MonsterAlsAnimator.luau`
- `src/server/survival/MonsterRigBuilder/BipedAnimLoop.luau`
- `src/client/survival/MonsterAnimClient.luau`
- `plan.md`, `log.md`

## [gemini] 2026-12-15 - Add PathfindingService Navigation, Slope Angle Check & Scan [C] Waypoint Sync [DONE]
### Goal
Upgrade Monster AI navigation in `MonsterAiService`:
1. **PathfindingService Navigation (`Types.luau`, `init.luau`, `SlotStep.luau`)**: Compute periodic `PathfindingService` paths (`AgentCanJump = false`, jittered `0.55..0.80s` cooldown) during `Chase`, `Return`, and long `Patrol` segments so monsters route around buildings, walls, and obstacles instead of walking straight into them, with automatic fallback to direct steering + X/Z wall-slide.
2. **Surface Slope Angle Check (`WorldHelpers.luau`, `SlotStep.luau`)**: Expose `sampleGroundHit` returning `(groundY, hitNormal)` and reject slopes steeper than `50°` (`hitNormal.Y < 0.6428`) in `moveSlotAlong` alongside `maxStepUp`.
3. **Scan `[C]` Future Track Integration (`SlotStep.luau`)**: Populate `TrackNextPos1` and `TrackNextPos2` from active `PathWaypoints` when chasing or returning so the `[C]` focus scan displays the monster's true pathfinding turn waypoints.

### Files to Touch
- `src/server/survival/MonsterAiService/Types.luau`
- `src/server/survival/MonsterAiService/init.luau`
- `src/server/survival/MonsterAiService/WorldHelpers.luau`
- `src/server/survival/MonsterAiService/SlotStep.luau`
- `plan.md`, `log.md`

## [gemini] 2026-12-15 - Fix Monster AI Line-of-Sight Occlusion & Step-Up Height Limit [DONE]
### Goal
Fix two Monster AI issues in `MonsterAiService`:
1. **Wall / Occlusion Line-of-Sight (`SlotStep.luau`)**: Prevent monsters from seeing/aggroing players through solid walls or buildings (`hasLineOfSight` raycast check from monster eye height to player `HumanoidRootPart`, excluding monster/player/drop/zone folders).
2. **Terrain & Building Step-Up Limit (`SlotStep.luau`)**: Prevent monsters from snapping/stepping straight up onto tall buildings or steep cliffs (`MAX_STEP_UP_STUDS` check in `moveSlotAlong` + wall-slide fallback along X/Z, and height-jump guard in `computeSafePounceGoal` / `Pouncing`).

### Files to Touch
- `src/server/survival/MonsterAiService/SlotStep.luau`
- `plan.md`, `log.md`

## [gemini] 2026-12-15 - Fix Crouch & Prone Speed, Footstep Audio & Prone Leg Drag Animation [DONE]
### Goal
Fix three issues reported in Crouch (`[Z]`) and Prone (`[X]`):
1. **Crouch & Prone Movement Speed (`AlsLocomotionLayer.luau`)**: Apply `ProneSpeed = 4.5` when `SurvivalProneToggled` is true (blocking sprint while prone) and `CrouchSpeed = 7.2` when crouching (`isWalkToggled`), instead of leaving prone at `JogSpeed = 16.0`. Also fix `IsWalkToggled` attribute name mismatch (`SurvivalIsWalkToggled`) in `SurvivalClientBootstrap.luau` and `MobileControlsClient.luau`.
2. **Crouch & Prone Footstep Audio (`AlsLocomotionLayer.luau`)**: Scale `HumanoidRootPart.Running` sound `Volume` and `PlaybackSpeed` by stance (`Prone`: `Volume = 0.0` so boots don't clomp while belly-crawling; `Crouch`: quiet `0.32x` volume & `0.74x` speed; `Stand`: restore default).
3. **Prone Leg Drag Animation (`build_r15_crouch_prone.py`)**: Fix `PRONE_IDLE_POSES` and `_eval_prone_crawl_fb` leg pitch (`UpperLeg rx = +4°`, `LowerLeg rx = -2°`, `Foot rx = +15°`) so legs rest and drag along the ground instead of lifting upward (`-92°..-100°`) into the air; re-render preview, re-upload `ALS_Prone_Idle`, `ALS_Prone_Crawl_F`, `ALS_Prone_Crawl_B`, and update `manifest_animations.json` + `WeaponAnimations.luau`.

### Files to Touch
- `assets/blender/R15CombatRig/build_r15_crouch_prone.py`
- `assets/blender/R15CombatRig/manifest_animations.json`
- `src/shared/WeaponAnimations.luau`
- `src/shared/ActiveRagdollController/AlsLocomotionLayer.luau`
- `src/client/survival/SurvivalClientBootstrap.luau`
- `src/client/survival/MobileControlsClient.luau`
- `plan.md`, `log.md`

## [gemini] 2026-12-15 - Deepen IronWall FoundationPlinths to Prevent Floating Above Sloped Terrain [DONE]
### Goal
Increase `FoundationPlinth` depth (`+ 20.0` studs) on `IronWall_Segment` and `IronWall_CornerBastion` in `SandboxWorldBuilder.luau` so wall plinths never float above sloped grass.

### Files to Touch
- `src/server/survival/SandboxWorldBuilder.luau`
- `plan.md`, `log.md`

## [gemini] 2026-12-15 - Guard applyAllTerrainPbr Against Runtime Plugin Capability Error [DONE]
### Goal
Fix `The current thread cannot write 'BaseMaterial' (lacking capability Plugin)` in `JakartaRoadSurfaceBuilder.luau:940` when `EnsureBuilt` runs on a live server.

### Files to Touch
- `src/server/survival/JakartaRoadSurfaceBuilder.luau`
- `plan.md`, `log.md`

## [gemini] 2026-12-15 - Expedition Satchel 3D Back Visual & Weapon Upgrade T1-T3 System [DONE]
### Goal
Complete the core Expedition Satchel + Crafting/Upgrade loop:
1. **3D `ExpeditionSatchel` Back Attachment (`BackpackService.luau`)**: Automatically mount/update a tactical loot satchel on `UpperTorso` (`WeldConstraint`, `0 Motor6D`) whenever a player carries `UnsecuredLoot > 0`, scaling bulk & adding a subtle amber clank beacon at `>= 4` items.
2. **Weapon Upgrade T1-T3 (`WorkbenchConfig.luau`, `PlayerProfileService.luau`, `BackpackService.luau`, `WorkbenchService.luau`)**: Persist `WeaponUpgrades: { [weaponId]: number }` (0..3) in profile + tool/player attributes, consume monster carve/break materials (`StalkerSinew_T1`, `AcidGland_T1`, `CrawlerBileGland_T2`, `BehemothCoreShard_T2`, `ScrapMetal`), and apply real combat bonuses (`+12%/+24%/+38%` damage & tear, `+10%/+20%/+32%` armor pierce, `-8%/-15%/-22%` reload/swing time) in `PistolService` & `MeleeService`.
3. **Workbench Upgrade UI (`WorkbenchClient.luau`)**: Add an interactive Weapon Upgrade list inside the Artisan Workbench UI showing current tier, next tier stats, material requirements, and 44px+ Upgrade buttons.

### Files to Touch
- `src/shared/survival/WorkbenchConfig.luau`
- `src/server/survival/PlayerProfileService.luau`
- `src/server/survival/BackpackService.luau`
- `src/server/survival/WorkbenchService.luau`
- `src/server/PistolService/init.luau`
- `src/server/survival/MeleeService.luau`
- `src/client/survival/WorkbenchClient.luau`
- `plan.md`, `log.md`

## [gemini] 2026-12-15 - Complete 4 Non-Road P1 Backlog Items (Manifest Sync, FrontierRifle 3D, 6 Rifle/Sniper Anims, Jalur Konvoi) [DONE]
### Goal
Complete the 4 non-road P1 items from `docs/Beyond the Wall - Master Project Checklist (Merged).pdf`:
1. **Sinkronisasi Manifest Utama**: Merge the 8 crouch/prone animation IDs from `assets/blender/R15CombatRig/crouch_prone_ids.json` into `assets/blender/R15CombatRig/manifest_animations.json`.
2. **`FrontierRifle` (.308) 3D GLB Mesh**: Generate watertight/clean `FrontierRifle.glb` in Blender 5.2 using the `Firearms` 512x512 Albedo + Open Cloud upload pattern, register ID + muzzle/offset in `WeaponAssets.luau` / `WeaponConfig.luau` / `PistolService.luau`, and visually inspect EEVEE contact sheet before upload.
3. **6 R15 Animations (`Rifle_{IdleAim,FireRecoil,Reload}` + `Sniper_{IdleAim,FireBolt,Reload}`)**: Generate in Blender 5.2 on the 15-bone `+Z` R15 rig, inspect EEVEE contact sheets, upload via `batch_upload_anims.py` to `manifest_animations.json` -> `WeaponAnimations.luau`, and wire `WeaponConfig.luau` / `PistolClient.luau` so `FrontierRifle` and `HeavySniper` use their dedicated animations.
4. **Jalur Konvoi Pasokan**: Build physical convoy route markers, supply wagons, tactical pickups, and road-shoulder checkpoints connecting Safe Shelter to `Ring 1` and `Ring 2` `ConvoyDropOffBoard` stations in `SandboxWorldBuilder.luau` without touching any roads.

### Files to Touch
- `assets/blender/R15CombatRig/manifest_animations.json`
- `assets/blender/Firearms/build_frontier_rifle_p1.py` (new)
- `assets/blender/R15CombatRig/build_r15_p1_rifle_sniper.py` (new)
- `src/shared/WeaponAssets.luau`, `src/shared/WeaponAnimations.luau`, `src/shared/WeaponConfig.luau`
- `src/server/survival/PistolService.luau`, `src/client/PistolClient.luau`, `src/server/survival/SandboxWorldBuilder.luau`
- `ASSET_PRODUCTION_LIST.md`, `plan.md`, `log.md`

## [gemini] 2026-12-15 - Populate Lively Town & Storefront Props Across Entire Area_SafeShelter [DONE]
### Goal
Populate `Area_SafeShelter` (`X: -2005..+168, Z: 2650..4072`) with purposeful, lively town props (`SafeShelter_TownLifeProps`) in `src/server/survival/SandboxWorldBuilder.luau`:
1. **9 Functional Shop Storefronts**: Curated market canopies, delivery carts, weapon racks, supply crates, and warm `BurningOilDrum` street lanterns beside each shop.
2. **3 Outer Gate Inner Checkpoints**: Guard tents, weapon racks, supply carts, barriers, and braziers inside `WestTwinRoad`, `EastAvenue`, and `SouthWest` gates.
3. **Neighborhood Mini-Vignettes**: Deterministic terrain-raycast + overlap-checked vignettes (market stalls, supply wagon stops, parked minibuses/pickups, notice boards, street barriers, and fire drums) on grass lots across the entire walled city, strictly avoiding brown roads (`Enum.Material.Ground`), buildings, and the Citadel courtyard.

### Files to Touch
- `src/server/survival/SandboxWorldBuilder.luau`
- `plan.md`, `log.md`

## [gemini] 2026-12-15 - Add Natural Yaw Variation to Courtyard Crates & Supply Carts [DONE]
### Goal
Apply slight, natural yaw jitter (`±6..14°`) to `ContrabandCrateStack`, `SalvageCrate`, and `WarSupplyCart` placements inside `SafeShelter_CitadelWarStaging` in `src/server/survival/SandboxWorldBuilder.luau` so the purposeful military zones feel lived-in rather than rigidly grid-aligned.

### Files to Touch
- `src/server/survival/SandboxWorldBuilder.luau`
- `plan.md`, `log.md`

## [gemini] 2026-12-15 - Reorganize Citadel Courtyard War-Staging Into Purposeful Military Zones [DONE]
### Goal
Reorganize `SafeShelter_CitadelWarStaging` in `src/server/survival/SandboxWorldBuilder.luau` from a random symmetrical scatter into coherent, functional war-staging zones around the North Citadel gravel circle (`X: -108..+108, Z: 2666..2892`):
1. **North Gate Defense Funnel**: Chicane `JakartaJerseyBarrier`s + gate braziers protecting `IronWallGate_NorthMain` (`Z = 2650`) and flanking wall garrison tents (`(±64, 2694)`).
2. **West Wing Armory & Field Command**: Structured `SmugglerTarpCanopy` bays each sheltering `ArmoryWeaponRack`s, `SalvageCrate` footlockers, ammo pallets, and `OutlawBountyBoard` briefing station.
3. **East Wing Munitions Depot & Loading Dock**: Munitions tents + `WarSupplyCart` convoy column (`Yaw = 0`, facing North toward the gate) paired with cargo pallets.
4. **South Rear Motor Pool & Wagon Column**: `WreckedTacticalPickup`s and `WarSupplyCart`s lined up facing North (`Yaw ≈ 0`) behind/beside `SpawnLocation` (`(0, 2836)`) with barrier wheel-stops and cargo pallets.

### Files to Touch
- `src/server/survival/SandboxWorldBuilder.luau`
- `plan.md`, `log.md`

## [gemini] 2026-12-14 - Expand Safe Shelter Tall Iron Wall Along Brown-Road Contour + Functional Town Shops [DONE]
### Goal
1. Expand `SafeShelter` perimeter to follow the 21-point outer-shoulder contour of the brown-road district (`X: -2005..+168, Z: 2650..4072`) in `ZoneConfig.luau` and `ZoneService.luau`.
2. Upgrade `SandboxWorldBuilder.luau` to construct a tall monumental Iron Wall (`38.0`-stud `IronWall_Segment`, `43.5`-stud `IronWall_CornerBastion`, `38.4`-stud `IronWallGate`, `42.0`-stud `WatchtowerPost_Gate` + sloped concrete plinths) around the entire polygon with 4 playable Gates (`Gate 1 North Citadel`, `Gate 2 West Twin-Road`, `Gate 3 East Avenue`, `Gate 4 South-West`).
3. Populate the walled city with dense town residential/market blocks (`extract_osm_buildings.py` -> `JakartaCityLayout.luau`) plus 10 enterable functional Shop & Civic Houses (`Munitions Shop`, `Ordnance Supply`, `Salvage & Trophy Buyer`, `West Triage Clinic`, `South Apothecary`, `West Weaponsmith`, `Central Market Forge`, `SHD Tactical Armory`, `Wall Warden HQ`, `West Gate Convoy Terminal`) without touching any roads.

### Files to Touch
- `src/shared/survival/ZoneConfig.luau`
- `src/server/survival/ZoneService.luau`
- `src/server/survival/WorkbenchService.luau`
- `src/server/survival/SandboxWorldBuilder.luau`
- `tools/terrain-pipeline/extract_osm_buildings.py`
- `src/server/survival/JakartaCityLayout.luau`
- `tools/terrain-pipeline/export_road_map_inspector.py`
- `tools/terrain-pipeline/work/jakarta_road_inspector.html`
- `plan.md`, `log.md`

## [gemini] 2026-12-14 - Build 14 Sculta + Blender Prop Variants (Trees, Bushes, Houses, Buildings) [DONE]
### Goal
1. Author 14 watertight procedural prop variants in Sculta (`assets/blender/JakartaWorld/PropVariants/prop_variants.sculta`) across 4 categories:
   - Trees (3 new + 1 existing = 4): `TropicalBanyanTree_V2`, `TropicalTrembesi_V3`, `TropicalKapokPalm_V4`
   - Bushes (3 new + 1 existing = 4): `TropicalUnderbrush_V2`, `TropicalUnderbrush_V3`, `TropicalUnderbrush_V4`
   - Houses (4 new): `KampungHouse_V2`, `KampungHouse_V3`, `KampungHouse_V4`, `Ruko_V2`
   - Buildings (4 new): `SimatupangTower_V2`, `SimatupangTower_V3`, `SimatupangMidOffice_V2`, `SimatupangMidOffice_V3`
2. Import into Blender 5.2 (`build_prop_variants.py`), assign existing 1K PBR atlas UVs (`JakartaFoliageAndCamp`, `JakartaKampungRuko`, `JakartaHighrise`), export compact 512x512 GLBs, and render EEVEE contact sheets for visual inspection.
3. Upload all 14 GLBs to Roblox Open Cloud (`upload_prop_variants.py`), register IDs in `WeaponAssets.luau`, PBR mappings in `CloudModelLoader.luau`, `CENTER_OFFSETS` + colliders in `JakartaCityPopulator.luau`, and `CityStructureKey` + variant distribution in `JakartaCityLayout.luau` / `extract_osm_buildings.py`.

### Files to Touch
- `assets/blender/JakartaWorld/PropVariants/prop_variants.sculta`
- `assets/blender/JakartaWorld/PropVariants/build_prop_variants.py`
- `assets/blender/JakartaWorld/PropVariants/upload_prop_variants.py`
- `src/shared/WeaponAssets.luau`
- `src/server/survival/CloudModelLoader.luau`
- `src/server/survival/JakartaCityPopulator.luau`
- `src/server/survival/JakartaCityLayout.luau`
- `tools/terrain-pipeline/extract_osm_buildings.py`
- `plan.md`, `log.md`

## [gemini] 2026-12-14 - Expand City/Nature Density & Map-Wide Monster Variant Spawns [DONE]
### Goal
1. Increase building, house (`Ruko`, `Kampung`), tree (`TropicalBanyanTree`), bush (`TropicalUnderbrushCluster`), street cover, and `Ring3ScorchedShell` density across the entire 8,192 x 8,192 stud South Jakarta map in `tools/terrain-pipeline/extract_osm_buildings.py` and regenerate `src/server/survival/JakartaCityLayout.luau` so all quadrants and rings are populated without empty expanses.
2. Expand `MonsterConfig.SpawnPoints` and `MonsterAiService/WorldHelpers.luau` `SPECIES_AREA_POOLS` to cover West, Center, East, Ciliwung riverbanks, Ring 1, Ring 2, and Ring 3 across all monster species (`StalkerHound`, `WendigoWalker`, `CiliwungCrawler`, `ArmoredBehemoth`, `RukoLurker`, `CinderGoliath`).
3. Upgrade `EncounterSpawnerService.luau` and `DayNightConfig.luau` to support zone-aware multi-variant dynamic spawning near roaming players across Ring 1, Ring 2/SmugglerCamp, and Ring 3.

### Files to Touch
- `tools/terrain-pipeline/extract_osm_buildings.py`
- `src/server/survival/JakartaCityLayout.luau`
- `src/shared/survival/MonsterConfig.luau`
- `src/shared/survival/DayNightConfig.luau`
- `src/server/survival/MonsterAiService/WorldHelpers.luau`
- `src/server/survival/EncounterSpawnerService.luau`
- `plan.md`, `log.md`

## [gemini] 2026-12-14 - Modular Y-Branch, U-Turn & Curve Road Kit (Sculta V4) + Anti-Overlap Builder [DONE]
### Goal
1. Add modular junction, Y-branch, U-turn, and curve pieces to `road_surface_kit.sculta` (`TJunction18`, `Junction24x18`, `YBranch24_25deg`, `YBranch24x18_25deg`, `YBranch18_25deg`, `Curve18_45deg`, `Curve24_45deg`, `UTurn18_R55`), compile with `sculta-3d`, build in Blender 5.2, visually inspect EEVEE preview, and upload `JakartaRoadSurfaceKit_ScultaV4`.
2. Update `export_jakarta_road_network.py` to export `TJunction18`, `Junction24x18`, `YBranches` (angle < 65 deg forks/merges), and regenerate `JakartaRoadNetworkData.luau` + `jakarta_road_inspector.html`.
3. Update `JakartaRoadSurfaceBuilder.luau` (`BUILD_VERSION = 8`) to place Y-branches, 18-stud T-junctions, 24x18 4-ways, and trim overlapping straight segments around all junction/Y-branch nodes.

### Verification
- `sculta-3d` compiled all 36 watertight meshes (`WT=ok`, `NM=0`, `B=0`); Blender 5.2 EEVEE top/iso renders visually inspected (`allInsideFrame = true`).
- Open Cloud uploaded `JakartaRoadSurfaceKit_ScultaV4` -> `92191681546430` (`Approved`).
- 6/6 Python `unittest`, `export_jakarta_road_network.py`, `export_road_map_inspector.py`, `rojo sourcemap`, `rojo build`, and static Luau guardrails passed. Live Roblox Studio rebuild/playtest pending.

### Files to Touch
- `assets/blender/JakartaWorld/JakartaRoadSurfaceKit/road_surface_kit.sculta`
- `assets/blender/JakartaWorld/JakartaRoadSurfaceKit/build_road_surface_kit.py`
- `assets/blender/JakartaWorld/JakartaRoadSurfaceKit/upload_road_surface_kit.py`
- `src/shared/WeaponAssets.luau`
- `src/server/survival/CloudModelLoader.luau`
- `tools/terrain-pipeline/export_jakarta_road_network.py`
- `src/shared/survival/JakartaRoadNetworkData.luau`
- `src/server/survival/JakartaRoadSurfaceBuilder.luau`
- `plan.md`, `log.md`

## [gemini] 2026-12-14 - Custom Sculta V3 Road Widths, Tight U-Turns, Retaining Skirts & PBR Fix [DONE]
### Goal
1. Add `Straight12`, `Curve12_Tight`, and `Straight32` to `road_surface_kit.sculta` (20 meshes), compile with `sculta.exe`, build in Blender 5.2, and upload `JakartaRoadSurfaceKit_ScultaV3`.
2. Fix white untextured roads by registering `JakartaRoadSurfaceKit_ScultaV3` in `CloudModelLoader.luau` `PART_PBR_BY_KEY` and applying `SurfaceAppearance` + base `Asphalt`/`Paint` colors in `JakartaRoadSurfaceBuilder.luau`.
3. Export exact `WidthStuds` (`12`/`18`/`24`/`32`) in `export_jakarta_road_network.py`, and add auto-retaining concrete skirts (`|hL - hR| >= 3` studs) in `JakartaRoadSurfaceBuilder.luau` (`BUILD_VERSION = 7`).

### Verification
- `sculta.exe` compiled 20 watertight meshes (`WT=ok`); Blender 5.2 EEVEE preview visually inspected (`allInsideFrame = true`).
- Open Cloud uploaded `JakartaRoadSurfaceKit_ScultaV3` -> `125351752620313` (`Approved`).
- 6/6 Python `unittest`, `rojo sourcemap`, `rojo build`, and static guardrails passed.
- Live Studio Edit build passed: `v7 BuildOK=true Modules=4726 Junctions=52 KitVer=7 SurfaceAppearances=8926 RetainingSkirts=509`.

### Files to Touch
- `assets/blender/JakartaWorld/JakartaRoadSurfaceKit/road_surface_kit.sculta`
- `assets/blender/JakartaWorld/JakartaRoadSurfaceKit/build_road_surface_kit.py`
- `assets/blender/JakartaWorld/JakartaRoadSurfaceKit/upload_road_surface_kit.py`
- `src/shared/WeaponAssets.luau`
- `src/server/survival/CloudModelLoader.luau`
- `tools/terrain-pipeline/export_jakarta_road_network.py`
- `src/shared/survival/JakartaRoadNetworkData.luau`
- `src/server/survival/JakartaRoadSurfaceBuilder.luau`
- `plan.md`, `log.md`

## [gemini] 2026-12-14 - Build Custom T-Junction Road Models with Sculta & Integrate v6 [DONE]
### Goal
1. Add `TJunction24` (24-stud main + 24-stud branch) and `TBranch24x18` (24-stud main + 18-stud branch) to `road_surface_kit.sculta`.
2. Compile with `sculta.exe`, run `build_road_surface_kit.py` in Blender 5.2, visually inspect EEVEE previews, and upload `JakartaRoadSurfaceKit_ScultaV2` via Open Cloud.
3. Export `ThreeWayJunctions` (`Pos`, `MainDir`, `BranchDir`, `BranchWidth`) in `export_jakarta_road_network.py` and place them in `JakartaRoadSurfaceBuilder.luau` (`BUILD_VERSION = 6`), then rebuild in Studio.

### Verification
- `sculta.exe` compiled all 14 watertight meshes (`WT=ok`).
- Blender 5.2 EEVEE top & iso renders visually inspected (`allInsideFrame = true`).
- Open Cloud uploaded `JakartaRoadSurfaceKit_ScultaV2` -> `112603791610904` (`Approved`).
- 6/6 Python `unittest` passed, `rojo sourcemap` & `rojo build` passed.
- Live Studio Edit build passed: `v6 BuildOK=true Modules=4726 Junctions=52 KitVer=6`.

### Files to Touch
- `assets/blender/JakartaWorld/JakartaRoadSurfaceKit/road_surface_kit.sculta`
- `assets/blender/JakartaWorld/JakartaRoadSurfaceKit/build_road_surface_kit.py`
- `assets/blender/JakartaWorld/JakartaRoadSurfaceKit/upload_road_surface_kit.py`
- `src/shared/WeaponAssets.luau`
- `tools/terrain-pipeline/export_jakarta_road_network.py`
- `src/shared/survival/JakartaRoadNetworkData.luau`
- `src/server/survival/JakartaRoadSurfaceBuilder.luau`
- `plan.md`, `log.md`

## [gemini] 2026-12-14 - Add Non-Toll Flyovers and Railway Network [DONE]
### Goal
1. Fetch `railway=rail|light_rail|subway` from Overpass into `tools/terrain-pipeline/work/osm_jaksel_railways.json`.
2. Export non-toll `bridge=yes` flyovers (`IsBridge = true`) and `Railways` into `src/shared/survival/JakartaRoadNetworkData.luau`.
3. Build elevated non-toll flyover decks + piers and modular ballast/sleeper/rail tracks in `src/server/survival/JakartaRoadSurfaceBuilder.luau`.
4. Add Non-Toll Flyovers, Railways, and Site 3/4 flyover markers to `tools/terrain-pipeline/work/jakarta_road_inspector.html`.

### Verification
- `python -m unittest discover -s tools/terrain-pipeline/tests -v`: 6/6 tests passed.
- Overpass API mirrors returned 502/504 during fetch, so `export_jakarta_road_network.py` used the fallback KRL Tanjung Barat - Lenteng Agung median corridor (`Railways` loader ready for `osm_jaksel_railways.json` once Overpass recovers).
- `export_road_map_inspector.py`: regenerated `jakarta_road_inspector.html` (268 roads including 15 non-toll flyovers, 1 KRL railway corridor, 110 toll segments, 609 splines, 4 junctions, Site 3 & Site 4 markers).
- `rojo sourcemap`, `rojo build`, and static guardrails (`--!strict`, balanced delimiters, zero em-dash/AJU violations) passed. Live Studio `F5` playtest pending user run.

### Files to Touch
- `tools/terrain-pipeline/export_jakarta_road_network.py`
- `tools/terrain-pipeline/tests/test_export_jakarta_road_network.py`
- `src/shared/survival/JakartaRoadNetworkData.luau`
- `src/server/survival/JakartaRoadSurfaceBuilder.luau`
- `tools/terrain-pipeline/export_road_map_inspector.py`
- `tools/terrain-pipeline/work/jakarta_road_inspector.html`
- `plan.md`, `log.md`

## [gemini] 2026-12-14 - Build Static HTML Road & Tollway Map Inspector [DONE]
### Goal
Create a zero-server static HTML map inspector (`tools/terrain-pipeline/export_road_map_inspector.py`) that reads `JakartaRoadNetworkData.luau` and `HighwaySplineData.luau` and outputs an interactive Canvas inspector at `tools/terrain-pipeline/work/jakarta_road_inspector.html` with pan/zoom, layer filters, WayId search, and coordinate tooltips.

### Verification
- `python -m unittest discover -s tools/terrain-pipeline/tests -v`: 6/6 tests passed.
- `python tools/terrain-pipeline/export_road_map_inspector.py`: generated `tools/terrain-pipeline/work/jakarta_road_inspector.html` (253 roads, 110 toll segments, 609 splines, 4 junctions).

### Files to Touch
- `tools/terrain-pipeline/export_road_map_inspector.py`
- `tools/terrain-pipeline/tests/test_export_road_map_inspector.py`
- `tools/terrain-pipeline/work/jakarta_road_inspector.html`
- `plan.md`, `log.md`

## [gemini] 2026-12-14 - Implement Hybrid Terrain-Carve + Resampled Spline Road System [DONE]
### Goal
Implement Option 1 (Hybrid Terrain-Carve + Resampled Spline) across the Python terrain/road pipeline and `JakartaRoadSurfaceBuilder.luau`:
1. Layer-aware tollway exclusion (`Layer == 0` skip, `Layer >= 1` under-viaduct roads + pier clearance, `Layer <= -1` over-tunnel roads).
2. Cross-slope roadbed flattening in `tools/terrain-pipeline/build_gaea_terrain.py`.
3. Dynamic segment `Size.Z` scaling, corner caps at bends, and `Asphalt.CanCollide = true` / `Paint.CanCollide = false` in `JakartaRoadSurfaceBuilder.luau`.

### Verification
- `python -m unittest discover -s tools/terrain-pipeline/tests -v`: 4/4 tests passed.
- `python tools/terrain-pipeline/export_jakarta_road_network.py`: regenerated `src/shared/survival/JakartaRoadNetworkData.luau` (250 ways, 31.99 km, 110 tollway segments with `Layer`).
- `python -m py_compile` on `build_gaea_terrain.py` and `export_jakarta_road_network.py`: passed.
- `rojo sourcemap`, `rojo build`, and static guardrails (`--!strict`, balanced delimiters, zero em-dash/AJU violations) passed.
- `build_gaea_terrain.py` re-bake (Gaea + Studio 8K voxel re-import) and live Roblox Studio `BuildInEditor` / `F5` playtest pending user run on host.

### Files to Touch
- `tools/terrain-pipeline/export_jakarta_road_network.py`
- `tools/terrain-pipeline/tests/test_export_jakarta_road_network.py`
- `src/shared/survival/JakartaRoadNetworkData.luau`
- `tools/terrain-pipeline/build_gaea_terrain.py`
- `src/server/survival/JakartaRoadSurfaceBuilder.luau`
- `plan.md`, `log.md`

## [gemini] 2026-12-14 - Fix JakartaRoadSurfaceBuilder Road Placement Bugs [DONE]
### Goal
Fix non-toll road placement bugs in `src/server/survival/JakartaRoadSurfaceBuilder.luau` (terrain-only raycast, cross-slope/Z-fighting/terrain-poke-through fixes, junction orientation & clearance gap, tollway clearance) and verify Rojo build + static guardrails.

### Verification
- `rojo sourcemap default.project.json -o sourcemap.json` and `rojo build default.project.json -o Test-map.rbxl` passed cleanly.
- Static guardrails on `src/server/survival/JakartaRoadSurfaceBuilder.luau` passed (`--!strict`, 0 AJU violations, 0 em dash, balanced `()`/`{}`).
- Live Roblox Studio `BuildInEditor` / `F5` playtest pending user run in Studio (no Studio instance open on host).

### Files to Touch
- `src/server/survival/JakartaRoadSurfaceBuilder.luau`
- `plan.md`, `log.md`

## [gemini] 2026-12-14 - Resolve All Cross-File Unbound Identifiers in Split Modules [DONE]
### Goal
Fix every unbound identifier/service/helper reference introduced when splitting large monolith modules into folder modules (`DownedInteractionService`, `SwordAudioClient`, `ActiveRagdollController`, `ProceduralMeleeAnim`, `PistolClient`, `MonsterFocusClient`, `LimbHealthService`, `DuelCombatService`, `MonsterAiService`, `MonsterComponentService`, `MonsterRigBuilder`), and verify zero unbound runtime globals across all 164 `.luau` files.

### Verification
- `scan_free_idents.py` across all 19 folder modules: `0` real cross-file unbound identifiers remaining.
- `rojo sourcemap default.project.json -o sourcemap.json` and `rojo build default.project.json -o Test-map.rbxl` passed cleanly.
- Live Roblox Studio `F5` playtest pending user run on host.

### Files to Touch
- `src/shared/ActiveRagdollController/{Helpers,init,BlenderCombatLayer,AlsLocomotionLayer,RecoveryAndSim,WorldActionsAndAim}.luau`
- `src/shared/survival/ProceduralMeleeAnim/{DuelPoses,init}.luau`
- `src/client/PistolClient/{BallisticFx,ReticleHud,init}.luau`
- `src/client/survival/MonsterFocusClient/{FocusHelpers,init}.luau`
- `src/client/survival/SwordAudioClient/{AudioPool,CharacterLoopAudio,init}.luau`
- `src/server/LimbHealthService/{Types,SeverVisuals,init}.luau`
- `src/server/survival/DownedInteractionService/{CarryAndTriage,FinisherExecutor,init}.luau`
- `src/server/survival/DuelCombatService/{ImpactResolver,init}.luau`
- `src/server/survival/MonsterAiService/{WorldHelpers,VfxAndProjectiles,SlotStep,init}.luau`
- `src/server/survival/MonsterComponentService/DropsAndCarve.luau`
- `src/server/survival/MonsterRigBuilder/JointSpecs.luau`
- `plan.md`, `log.md`

## [gemini] 2026-12-14 - Restore ActiveRagdollController & Complete Non-UI Refactor [DONE]
### Resolution
- Restored all 6 corrupted layer modules under `src/shared/ActiveRagdollController/` (`BlenderCombatLayer`, `WorldActionsAndAim`, `LocomotionAndBalance`, `AlsLocomotionLayer`, `InjuryAndStumble`, `RecoveryAndSim`) directly from the intact reversed monolith slice preserved in `RecoveryAndSim.luau`.
- Verified all 164 `.luau` files across `src/` for `--!strict` on line 1, single `--!strict` header, zero UTF-8 BOM, balanced `()`/`{}`/`[]` delimiters, AJU guardrails, and `rojo sourcemap` + `rojo build`.
- Live Roblox Studio `F5` playtest and `luau-analyze` were not run on this host.

## [copilot] 2026-12-14 - Restore ActiveRagdollController from trusted checkpoint [DONE]
### Observed failure
- Six folder-module implementations under `src/shared/ActiveRagdollController/` contain reordered fragments and duplicate shared source, so `require(ActiveRagdollController)` fails during parse.
- The latest local Git checkpoint has a complete `src/shared/ActiveRagdollController.luau` source, including the latest terminal/armory behavior.
### Scope
1. Use the latest checkpointed monolith as the trusted behavior source and split its methods into the existing folder-module responsibilities.
2. Preserve `init.luau` public API and existing folder-module require structure; update typed exports/helpers only where the restored methods require it.
3. Do not replace runtime behavior with stubs. Keep AJU, strict-mode, animation ownership, and terminal-pose guardrails intact.
### Verification
- Pending: compare extracted method coverage against the checkpoint and `Types.luau`, validate Luau source with the available parser if possible, build Rojo, and run project static guardrails.

## [copilot] 2026-12-13 - Recover malformed ragdoll modules from embedded source [IN PROGRESS]
### Observed failure
- Studio still fails requiring `ActiveRagdollController` at `BlenderCombatLayer:82`, and the six implementation modules contain reordered fragments and repeated copies of shared source.
### Hypothesis and scope
1. `BlenderCombatLayer.luau` contains an embedded controller source block in reverse line order, delimited by repeated `--!strict` headers.
2. Test the reversed block in a temporary Studio ModuleScript. Restore production code only if it parses, loads, and preserves the current typed/public API and project guardrails.
3. Do not mask the error with empty module stubs or remove controller behavior.
### Verification
- In Studio Edit mode, reversing lines 1952-5601 of `BlenderCombatLayer.luau` produced a 3,650-line candidate starting with the expected strict/native directives and imports. `loadstring(candidate)` compiled successfully without executing it.
- The candidate's final module return, API coverage, and runtime require behavior remain unverified. No production source changed.

## [copilot] 2026-12-13 - Modularize MeleeClient visual effects [DONE]
### Scope
1. Move the existing melee hit, dash, slash, and whirlwind visuals into a cohesive `MeleeClient/Vfx.luau` module.
2. Keep `MeleeClient.new` and all existing public behavior and APIs unchanged.
3. Validate Rojo mapping/build and require the refactored module in Studio Edit mode.
### Context
- The user's progress screenshots show Batch 1 and 2 marked complete and Batch 3 active. Continue Batch 3 as requested, while keeping the separately verified `BlenderCombatLayer` parse error recorded as an unresolved Batch 1 runtime blocker.
- `MeleeClient` is a large unclaimed non-UI combat controller; the VFX helpers form a bounded extraction.
### Verification
- Rojo sourcemap/build and targeted strict-header, BOM, AJU, and em-dash checks pass.
- Studio Edit-mode `require` succeeds for the new `MeleeClient` folder module and confirms its `Vfx` child is present.
- The existing `SurvivalClientBootstrap` caller still requires `MeleeClient` by the same module name. F5 behavior testing was not run.

## [copilot] 2026-12-13 - Fix procedural duel pose module initialization [DONE]
### Observed failure
- Latest Studio playtest reports `DuelPoses:10: invalid argument #1 to 'clone' (table expected, got nil)`, followed by `ProceduralMeleeAnim` and caller module-load failures.
- `DuelPoses` uses `HEAVY_SLAM_WINDUP` and `HEAVY_SLAM_IMPACT` without importing them from its sibling `FreeFlowPoses` module.
### Scope
1. Import the shared heavy-slam pose data into `DuelPoses` and use it for the top-direction heavy attack spec.
2. Leave unrelated plugin-version and asset-type warnings unchanged.
### Verification
- `ProceduralMeleeAnim` and `DuelPoses` both load successfully when required in Studio Edit mode; `MonsterComponentService` and `DuelCombatService` also load.
- Rojo sourcemap/build and targeted heavy-slam import assertions pass.
- The same Studio check confirms `ActiveRagdollController` still fails to load because `BlenderCombatLayer:82` has malformed refactor output (`Expected <eof>, got 'self'`). This module and five sibling implementations were already identified as corrupted; the user confirmed no trusted original source is available, so Batch 1 remains blocked rather than risk deleting behavior.
- The latest Studio Output still contains the `BlenderCombatLayer:82` failure and downstream module-load / `SurvivalSystemRemotes` waits. Studio is now in Edit mode. The `MonsterComponentService` and `DuelPoses` errors earlier in the retained log are stale; their current DataModel sources include the fixes and their modules load successfully.

## [copilot] 2026-12-13 - Fix refactor parse and shared-module path errors [DONE]
### Observed failures
- Studio reports `MonsterComponentService:86: Expected identifier when parsing expression, got '.'`; the same invalid `local serviceState.<field>` declaration is repeated on lines 86-88.
- A workspace scan found the same malformed declaration pattern in `DuelCombatService/init.luau` (lines 93-97), plus an invalid dotted type alias at line 26.
- `ActiveRagdollController` waits for `HitReactionController` under `ReplicatedStorage` instead of `ReplicatedStorage.Shared`. The Studio DataModel confirms `Shared.HitReactionController` exists.
- `MonsterAiService`, `EncounterSpawnerService`, and `Batch3Bootstrap` fail downstream when the malformed `MonsterComponentService` cannot load. The `SurvivalSystemRemotes` wait is also consistent with `SurvivalBootstrap` failing before it can create remotes.
### Scope
1. Replace invalid member declarations in `MonsterComponentService` and `DuelCombatService` with strictly typed state tables, using the existing `DuelCombatService.Types` exports.
2. Correct `ActiveRagdollController/init.luau` folder-module-relative paths for shared dependencies and its child `Types`/`Helpers` modules.
3. Keep the change limited to refactor-related source errors; do not touch plugin or asset warnings.
### Verification
- Targeted source checks reproduced the malformed declarations before the fix and pass after it.
- Rojo sourcemap/build pass; all 163 Luau files pass strict-header and AJU guardrail scans.
- Studio DataModel was not modified because it is in Play mode. Live verification still requires syncing source and restarting the playtest.
- This fixes the current logged server parse/load errors and ActiveRagdollController path. The separate malformed Batch 1 implementation modules remain blocked under the ongoing refactor plan.

## [copilot] 2026-12-13 - Take over phased non-UI script refactor [IN PROGRESS]
### Current state
- The refactor was opened by [gemini] on 2026-12-11, but its progress was not recorded in `log.md`; the original claim table still used flat paths.
- Batch 1 now has folder modules for `ActiveRagdollController`, `ProceduralMeleeAnim`, `ProceduralActionAnim`, `ProceduralFootIK`, `HitReactionController`, and `ProceduralMonsterAnim`.
- Existing Batch 2 folder modules include `MonsterAiService`, `LimbHealthService`, `DuelCombatService`, `MonsterRigBuilder`, `DownedInteractionService`, `PistolService`, `MeleeService`, and `MonsterComponentService`. Batch 3 folders include `PistolClient`, `DuelClient`, `MonsterFocusClient`, and `SwordAudioClient`.
- The user's progress screenshots mark Batch 1 and 2 complete and Batch 3 active. Current Studio module-load verification still finds malformed refactor output in `ActiveRagdollController.BlenderCombatLayer`; keep this as an unresolved runtime blocker rather than treating the screenshots as proof of current source health.
- A prior Studio note reported Luau parse failures from UTF-8 BOMs. This was reproduced in exactly 49 `.luau` files and has now been fixed by removing only their leading BOM.
- The worktree has no commits or tracked baseline, so prior edits cannot be separated from the initial workspace snapshot.

### Takeover scope
1. Reconcile stale Batch 1 claims and record the actual module layout.
2. Keep the malformed `ActiveRagdollController` modules blocked until a trusted source is available; continue Batch 3 as the user requested without claiming Batch 1 runtime health.
3. Keep the refactor in progress until each batch has verification and behavior review; do not claim completion based on folder structure alone.

### Verification
- `rojo sourcemap` and `rojo build` pass using temporary output paths after the cleanup, but Rojo build does not parse Luau source.
- All 163 Luau files have `--!strict` on line 1, no leading BOM, and pass the project AJU and em-dash text scans.
- Two comment-only AJU guardrail false positives were rewritten without changing behavior.
- Manual inspection found malformed source in the six `ActiveRagdollController` implementation modules. No Luau parser/analyzer or live Studio session is available here, so the exact compiler diagnostics and runtime behavior remain unverified.

## [claude] 2026-12-11 - Apply JakartaRoadSurfaceKit to non-toll roads [IN PROGRESS]
### Goal
1. Generate deterministic Luau road centerlines from the existing Jakarta OSM extract, excluding tollways, raised bridge spans, and narrow gang roads.
2. Place the uploaded 18/24-stud asphalt and marking modules along supported public-road corridors, with terrain alignment and tollway exclusion.
3. Add PBR templates and integrate the builder into editor/runtime world construction.
4. Record unsupported narrow curves, T-junctions, and raised bridge decks as pending production items; do not generate those assets in this task.
5. Validate generated coverage, Rojo sourcemap/build, Luau strictness, and a non-saved Studio placement test if the source is available there.

### Files to Touch
- `tools/terrain-pipeline/export_jakarta_road_network.py`
- `src/shared/survival/JakartaRoadNetworkData.luau`
- `src/server/survival/JakartaRoadSurfaceBuilder.luau`
- `src/server/survival/CloudModelLoader.luau`
- `src/shared/PbrSurfaceAppearances.model.json`
- `src/server/survival/SandboxWorldBuilder.luau`
- `ASSET_PRODUCTION_LIST.md`, `plan.md`, `log.md`

### Coverage Rules
- Include mapped non-toll arterial/tertiary roads and residential roads at least 4.5 m wide, or multi-lane where width is untagged.
- Use 18-stud modules below 5.6 m and 24-stud modules at or above 5.6 m.
- Skip `motorway`/`motorway_link`, `bridge=yes` spans, and roads narrower than the kit's supported range.
- Keep the tollway overlap guard to 6 studs so it suppresses near-duplicate centerlines without dropping nearby frontage roads.

### Verification
- Generated data covers 250 supported OSM corridors (about 31.99 km); 110 tollway segments are exclusion references only.
- Three exporter tests passed. Rojo sourcemap and build passed after the final Luau edit.
- Strict headers, road PBR templates, and guardrail scans for the changed Luau files passed.
- Active Studio inspection found the imported test kit but not the road builder or network-data modules. No live placement was made; the production-list item remains pending until the source is synchronized and the map is visually checked.

## [claude] 2026-12-11 - Take over JakartaRoadSurfaceKit: fix dark albedo, upload, Studio import test [DONE]
### Goal
1. Fix the near-black asphalt: `build_maps` produces linear albedo but `save_image` writes it unconverted into an sRGB PNG (asphalt mean 0.11 sRGB = 0.012 linear). Encode linear to sRGB before saving.
2. Rebuild in Blender 5.2 headless, check EEVEE previews and camera framing.
3. Upload once via `upload_road_surface_kit.py`: 1 Model + 6 Images (flat-zero metalness skipped) + 2 Albedo Decal fallbacks.
4. Test-import into Studio Edit mode beside the existing roads; no runtime placement changes.

### Files to Touch
- `assets/blender/JakartaWorld/JakartaRoadSurfaceKit/**` (taken over from the blocked [gemini] entry at the user's request)
- `plan.md`, `log.md`

## [gemini] 2026-12-11 - JakartaRoadSurfaceKit Sculta + Blender PBR + Studio Test [BLOCKED, TAKEN OVER BY claude]
### Goal
1. Build a reusable non-toll Jakarta road surface kit with straight, curved, intersection, and bridge-approach modules, sized to existing road corridors.
2. Generate watertight geometry in Sculta, then use Blender 5.2 headless to bake procedural 1K PBR maps, export GLB, and render EEVEE previews with every mesh vertex verified inside each camera frame.
3. Upload the test model and separate maps through the existing Open Cloud flow, then test-import it into Roblox Studio Edit mode. Do not change runtime placement or tollway assets in this task.

### Files to Touch
- `assets/blender/JakartaWorld/JakartaRoadSurfaceKit/**`
- `ASSET_PRODUCTION_LIST.md`
- `plan.md`, `log.md`

### Current Blockers
- Open Cloud rejected `road_surface_kit.glb` as outside an approved upload directory, even after approval was confirmed. No Roblox asset was created. The folder to approve is `C:\Users\ASUS\Documents\Code\Roblox Development\Test-map\assets\blender\JakartaWorld\JakartaRoadSurfaceKit`.
- The user has not yet approved the upload folder in MCP Permissions.
- Blender still reports sandbox write denials for its extension cache and thumbnail paths despite the user's confirmation. The EEVEE preview remains too dark, and no further Blender retry will be made until the sandbox policy actually permits those paths.
- Resume after both permission states are applied; then tune and verify the EEVEE preview, upload once, and verify in Studio Edit mode.

## [claude] 2026-12-11 - Integrate Sculta CiliwungHighwayBridge (3-part PBR + box colliders) into the game [DONE]
### Goal
1. Point `WeaponAssets.CiliwungHighwayBridge` at the Sculta model `130259533459908` and register per-part albedo images.
2. `CloudModelLoader`: per-part PBR for multi-part assets (Asphalt/Concrete via `TextureID` from Decal images while the Image CDN 502s, Steel via a full `SurfaceAppearance` template).
3. `JakartaCityPopulator`: mount the whole multi-part model (not just the first MeshPart), visual meshes skip collision and queries, replace bridge colliders with the 25-box set (deck, gapped parapets, girders, pier caps, columns, struts, footings, abutments); keep terrain carve and approach ramps.
4. Add `JakartaCityPopulator.RebuildBridgesInEditor` so the 4 prebuilt bridges in `Workspace.WorldAreas` can be refreshed without a full `BuildAllInEditor`.
5. Verify with Rojo sourcemap/build, guardrails, and a Studio refresh + playtest.

### Files to Touch
- `src/shared/WeaponAssets.luau`
- `src/shared/PbrSurfaceAppearances.model.json`
- `src/server/survival/CloudModelLoader.luau`
- `src/server/survival/JakartaCityPopulator.luau`
- `assets/model-requests/CiliwungHighwayBridge.md`
- `plan.md`, `log.md`

## [claude] 2026-12-11 - CiliwungHighwayBridge Sculta Test v2: Sharp Concrete, Collider, Studio Import [DONE]
### Goal
1. Replace the unique 1K concrete bake (~4 px/stud) with a seamless tiling 1K concrete set (box-projected UVs, 24-stud tile). Asphalt and Steel keep unique bakes. One texture set per material.
2. Add a simple box collider set (deck, ramps, parapets, piers, abutments) exported as `collider_boxes.json` and previewed in EEVEE.
3. Upload the test GLB and the 12 PBR maps via Open Cloud, then assemble a test Model in Studio with per-part SurfaceAppearance and invisible collider Parts.
4. Production asset ID `122141442001605` and `CloudModelLoader` stay untouched (the loader applies one family SurfaceAppearance to every MeshPart, which would overwrite per-material maps).

### Files to Touch
- `assets/blender/JakartaWorld/sculta_test/**`
- `plan.md`, `log.md`

## [claude] 2026-12-11 - Sculta + Blender Headless Test Build: CiliwungHighwayBridge [DONE]
### Goal
1. Model the bridge geometry in Sculta (Sculta-Pipe, 1 unit = 1 stud) matching the spec bounds `(32, 82.75, 288)`.
2. Import into Blender 5.2 headless, build procedural PBR materials (concrete, asphalt, rusted steel), bake 1K Albedo/Normal/Metalness/Roughness, export GLB.
3. Render EEVEE previews (front, side, top, 3/4, scale) with a camera auto-fit so no part of the bridge is cropped.
4. Test only: output to `assets/blender/JakartaWorld/sculta_test/`, production `CiliwungHighwayBridge.glb` stays untouched.

### Files to Touch
- `assets/blender/JakartaWorld/sculta_test/**` (new)
- `plan.md`, `log.md`

## [gemini kickoff, copilot takeover] 2026-12-11 - Phased Non-UI Script Refactor (No Behavior Change) [IN PROGRESS]
### Goal
Refactor all non-UI Luau scripts in `src/` without changing any public API, remote contracts, or gameplay behavior. UI scripts (`src/client/ui/**`, `src/client/survival/ui/**`, and HUD/widget clients) are excluded.
1. **Batch 1 (Shared Core & Animations)**: Modularize oversized files (`ActiveRagdollController`, `ProceduralMeleeAnim`, `ProceduralActionAnim`, `ProceduralFootIK`, `HitReactionController`, `ProceduralMonsterAnim`) using Rojo folder-module pattern (`init.luau` + cohesive submodules), deduplicate helpers, and clean up remaining `src/shared/` modules.
2. **Batch 2 (Server Services)**: Modularize oversized services (`MonsterAiService`, `LimbHealthService`, `DuelCombatService`, `MonsterRigBuilder`, `DownedInteractionService`, `PistolService`, `JakartaCityLayout`, `BackpackService`, `MeleeService`, `NpcDuelistService`, `MonsterComponentService`, etc.) and deduplicate shared server patterns.
3. **Batch 3 (Client Non-UI)**: Modularize and clean up non-UI client controllers (`PistolClient`, `MonsterFocusClient`, `SwordAudioClient`, `DuelClient`, `init.client.luau`, `SmoothCameraController`, `LimbReattachClient`, `MobileControlsClient`, etc.).
4. Verify every batch with `rojo sourcemap`, `rojo build`, balanced delimiter checks, and all AJU/--!strict/zero-em-dash guardrails.

### Files to Touch
- Batch 1: `src/shared/**` (starting with `ActiveRagdollController`, `ProceduralMeleeAnim`, `ProceduralActionAnim`, `ProceduralFootIK`, `HitReactionController`, `ProceduralMonsterAnim`)
- Batch 2: `src/server/**`
- Batch 3: `src/client/**` (excluding UI/HUD scripts)
- `plan.md`, `log.md`

## [gemini] 2026-12-11 - Make Printed Lamp Pose the Default [DONE]
### Goal
1. Remove the Lamp rig developer panel and its F7 shortcut.
2. Apply the approved printed IK target and pole as the regular flashlight-on pose for every character.
3. Keep flashlight OFF behavior free of IK so the lamp folds normally.
4. Update the rig spec to describe the runtime behavior instead of removed developer controls.

### Files to Touch
- `src/client/survival/ShoulderLightClient.luau`
- `assets/blender/PropsAndWorld/SHD_SHOULDER_LAMP_ARM_SPEC.md`
- `plan.md`
- `log.md`

### Verification
- Rojo sourcemap and project build both succeeded; temporary outputs were removed.
- Static checks passed for the approved target/pole as the automatic ON pose, IK blend weight, OFF cleanup/folding, removal of the lamp rig panel and `F7`, strict mode, AJU guardrails, and zero em dashes.
- Roblox Studio MCP failed to initialize in the sandbox, so the `F5` playtest was not run.

## [gemini] 2026-12-11 - Persist Printed Lamp IK Pose [DONE]
### Goal
1. Save the user-printed target and pole vectors as the default open IK pose.
2. Keep the pole behind the target when the developer adjusts its position.
3. Fold the arm, disable local IK, and dim the orange lens when flashlight state turns off.
4. Record the approved values in the lamp arm spec.

### Files to Touch
- `src/client/survival/ShoulderLightClient.luau`
- `src/server/survival/DayNightService.luau`
- `assets/blender/PropsAndWorld/SHD_SHOULDER_LAMP_ARM_SPEC.md`
- `plan.md`
- `log.md`

### Verification
- Rojo sourcemap and project build both succeeded; temporary outputs were removed.
- Static checks passed for the saved open pose, pole offset, IK release on flashlight OFF, folded arm transforms, dim mockup lens, strict mode, AJU guardrails, and zero em dashes.
- Roblox Studio `F5` playtest was not run.

## [gemini] 2026-12-11 - Add Orange Lamp Front Marker [DONE]
### Goal
1. Make the mockup LampLens a bright orange Neon block on the lamp's front face.
2. Keep the change visual-only without adding a second gameplay light source.
3. Keep the lamp head level during IK posing, like a camera gimbal.
4. Document the lens marker, front/back axes, and fixed head orientation.

### Files to Touch
- `src/client/survival/ShoulderLightClient.luau`
- `src/server/survival/DayNightService.luau`
- `assets/blender/PropsAndWorld/SHD_SHOULDER_LAMP_ARM_SPEC.md`
- `plan.md`
- `log.md`

### Verification
- Rojo sourcemap/build passed; temporary validation outputs were removed.
- Source checks confirm the mockup lens is a bright orange Neon block on the front, no second gameplay light source was added, the IK target has neutral orientation with `Transform` type, and the pole remains behind the target. Strict/AJU guardrails passed.
- Roblox Studio `F5` playtest was not run because the Studio MCP server failed to initialize.

## [gemini] 2026-12-11 - Keep Lamp IK Pole Behind Head [DONE]
### Goal
1. Clarify that the lamp lens/front is `-Z` and the rear is `+Z` in `UpperTorso` space.
2. Keep the IK pole behind the lamp head as its target moves.

### Files to Touch
- `src/client/survival/ShoulderLightClient.luau`
- `assets/blender/PropsAndWorld/SHD_SHOULDER_LAMP_ARM_SPEC.md`
- `plan.md`
- `log.md`

### Verification
- Rojo sourcemap/build passed; temporary validation outputs were removed.
- Source checks confirm Front is `-Z`, Back is `+Z`, the pole is kept `0.75` studs behind the target after every move, the spec documents the axes, and strict/AJU guardrails pass.
- Roblox Studio `F5` playtest was not run because the Studio MCP server failed to initialize.

## [gemini] 2026-12-11 - Remove Unsupported IKControl PoleWeight [DONE]
### Goal
1. Remove the unsupported `IKControl.PoleWeight` assignment causing the lamp pose tool to error during enable.
2. Keep the existing pole attachment assignment and remaining IK setup intact.

### Files to Touch
- `src/client/survival/ShoulderLightClient.luau`
- `plan.md`
- `log.md`

### Verification
- Rojo sourcemap/build passed; temporary validation outputs were removed.
- Source checks confirm `PoleWeight` is gone, `ik.Pole = pole` remains, the IK setup continues through parent assignment, and strict/AJU guardrails pass.
- Roblox Studio `F5` playtest was not run because the Studio MCP server failed to initialize.

## [gemini] 2026-12-11 - Correct Shoulder Lamp Deployment Polarity [DONE]
### Goal
1. Make the shoulder lamp arm fold while the flashlight is off and unfold while it is on.
2. Keep IK developer-panel enable/disable behavior aligned with the deployed pose.

### Files to Touch
- `src/client/survival/ShoulderLightClient.luau`
- `plan.md`
- `log.md`

### Verification
- Rojo sourcemap/build passed; temporary validation outputs were removed.
- Source checks confirm flashlight ON blends to the named open pose, OFF blends to the identity/folded pose, and the IK panel still waits for the deployed blend. Strict/AJU guardrails passed.
- Roblox Studio `F5` playtest was not run; visual runtime behavior remains unverified.

## [gemini] 2026-12-11 - SHD Lamp Arm IK Pose Tool [DONE]
### Goal
1. Add an allowlist-only in-game control panel to pose the local shoulder lamp arm with an `IKControl`.
2. Provide left/right, up/down, forward/back, and step-size controls relative to `UpperTorso`.
3. Print copyable open-target and pole vectors to the client Output window.

### Files to Touch
- `src/client/survival/ShoulderLightClient.luau`
- `assets/blender/PropsAndWorld/SHD_SHOULDER_LAMP_ARM_SPEC.md`
- `plan.md`
- `log.md`

### Design Read
- SHD developer panel using the existing Obsidian/Signal Orange palette; ENERGY 1 / RHYTHM 1 / MOTION 1 because the screen is a compact pose utility.

### Verification
- `rojo sourcemap` and `rojo build` both passed; temporary validation outputs were removed.
- Strict/AJU guardrails, six movement controls, step-size behavior, printed target/pole vectors, allowlist gating, F7 toggle, character cleanup, documentation, and balanced delimiters passed source checks.
- `git diff --check` passed.
- Roblox Studio visual `F5` playtest was not run, so live `IKControl` behavior remains unverified.

## [gemini] 2026-12-11 - Fix Shoulder Lamp Client Deployment [DONE]
### Goal
1. Move the procedural pose driver from the server to each client, which renders all player characters using the replicated flashlight state.
2. Keep the existing server-owned flashlight toggle and light source unchanged.
3. Ensure the client can discover shoulder joints that are added after the character's initial rig setup.

### Files to Touch
- `src/server/survival/DayNightService.luau`
- `src/client/survival/ShoulderLightClient.luau`
- `assets/blender/PropsAndWorld/SHD_SHOULDER_LAMP_ARM_SPEC.md`
- `plan.md`
- `log.md`

### Verification
- `rojo sourcemap` and `rojo build` both passed; temporary validation outputs were removed.
- Static checks passed for strict mode, AJU guardrails, per-client joint discovery and driving, replicated flashlight state, legacy mockup replacement, and balanced delimiters.
- Roblox Studio visual `F5` playtest was not run because the Studio MCP server fails to initialize in the sandbox.

## [gemini] 2026-12-11 - Procedural Shoulder Lamp Folding [SUPERSEDED]
### Goal
1. Replace the static shoulder lamp arm welds with AJU joints for the moving segments.
2. Blend the arm between a folded OFF pose and a deployed ON pose in `RunService.PreSimulation`.
3. Keep the existing flashlight toggle, light source, and beam aiming behavior unchanged.

### Files to Touch
- `src/server/survival/DayNightService.luau`
- `assets/blender/PropsAndWorld/SHD_SHOULDER_LAMP_ARM_SPEC.md`
- `plan.md`
- `log.md`

### Verification
- `rojo sourcemap` and `rojo build` both passed; temporary validation outputs were removed.
- Static guardrails passed: strict mode, no `Motor6D`/`.C0`/`.C1`, no zero torque, no anchored living root, no em dash, and balanced delimiters. Three AJU joints and the PreSimulation fold/deploy driver are present.
- Roblox Studio visual `F5` playtest was not run because the Studio MCP server could not initialize in the sandbox.

## [gemini] 2026-12-11 - Replace Forearm Blockout with Shoulder Arm [DONE]
### Goal
1. Replace the incorrect forearm mockup with an original articulated shoulder-mounted flashlight arm, based on `SHD_SHOULDER_LAMP_ARM_SPEC.md`.
2. Keep the existing shoulder flashlight source, toggle, and aiming behavior; the temporary arm remains visual-only.
3. Update the armor production list to classify the rig as a single UpperTorso utility export.

### Files to Touch
- `src/server/survival/BackpackService.luau`
- `src/server/survival/DayNightService.luau`
- `ARMOR_MODEL_PRODUCTION_LIST.md`
- `assets/blender/PropsAndWorld/SHD_SHOULDER_LAMP_ARM_SPEC.md`
- `plan.md`
- `log.md`

### Verification
- Rojo sourcemap and project build both succeeded; validation artifacts were written to and removed from the temporary directory.
- Static guardrails passed for both touched Luau files. The old forearm mockup is absent from runtime code; `SHDShoulderLampArm_T1` matches across code, production list, and model spec; no second gameplay light was added.
- Roblox Studio visual `F5` playtest was not run.

## [gemini] 2026-12-11 - Add Forearm Flashlight Blockout [SUPERSEDED]
### Goal
1. Add a temporary, box-part mockup for the left/right `ForearmFlashlightRig_T1` described in the armor production list.
2. Weld the mockup to the R15 lower arms and hide it when the attached limb is severed.
3. Keep the existing shoulder flashlight toggle and gameplay light unchanged, with the mockup clearly isolated for later GLB replacement.

### Files to Touch
- `src/server/survival/BackpackService.luau`
- `ARMOR_MODEL_PRODUCTION_LIST.md`
- `plan.md`
- `log.md`

### Verification
- Rojo sourcemap and project build both succeeded; generated validation artifacts were written to and removed from the temporary directory.
- Static guardrails passed for `BackpackService.luau`: `--!strict`, zero `Motor6D`, `.C0`/`.C1`, zero `MaxTorque = 0`, zero anchored living root pattern, and zero em dash. The mockup uses welded Parts only and adds no gameplay light.
- This implementation was superseded after the user clarified the design should be shoulder-mounted rather than forearm-mounted.

## [gemini] 2026-12-11 - Expand Generated Model Request Specs [DONE]
### Goal
1. Replace generic placeholders in all generated weapon and prop request specs with detailed, source-grounded production requirements.
2. Preserve truthful TBDs for dimensions or implementation details that are not established in the asset backlog or metrics.
3. Keep the workbench generator and its missing-spec safety behavior consistent with the detailed specs.

### Files to Touch
- `web-apps/asset-workbench/export_runner.py`
- `web-apps/asset-workbench/tests/test_export_runner.py`
- `assets/model-requests/*.md`
- `plan.md`
- `log.md`

### Verification
- All 14 focused asset-workbench unit tests pass; `export_runner.py` and its tests compile successfully.
- Regenerated and validated all 65 specs: 16 weapons, 49 props, and 12 two-handed weapons. Specs match the current generator, contain the required sections, and apply `Handle`/`SecondHandle` only to weapons that require them.
- Unknown dimensions and budgets remain explicit measurement/approval requirements; no Blender export or Roblox upload was run.

## [gemini] 2026-12-11 - Add Forearm Flashlight Gear [SUPERSEDED]
### Goal
1. Add a dedicated wearable forearm flashlight rig to the armor model list.
2. Specify paired left/right exports, attachment location, beam orientation, and mesh budget.
3. Keep the existing weapon/flashlight interaction and armor scope otherwise unchanged.

### Files to Touch
- `ARMOR_MODEL_PRODUCTION_LIST.md`
- `plan.md`
- `log.md`

### Verification
- The armor inventory now totals 11 sets and 16 mesh exports; the flashlight rig is specified as left/right forearm meshes.
- Static checks confirm the rig appears in the Arms slot and Blender export naming rules, while leg numbering remains sequential.

## [gemini] 2026-12-10 - Expand Workbench to All Non-Monster Models [DONE]
### Goal
1. Index weapon and prop models in the 3D asset section while excluding monsters, NPCs, and outfits.
2. Generate safe, non-overwriting Markdown request specs for each indexed asset; include a primary grip for weapons and a support grip only for two-handed weapons.
3. Upload a selected GLB and its chosen or embedded texture in one upload job, then preview model and texture asset IDs for the registry patch.

### Files to Touch
- `web-apps/asset-workbench/app.py`
- `web-apps/asset-workbench/export_runner.py`
- `web-apps/asset-workbench/index.html`
- `web-apps/asset-workbench/styles.css`
- `web-apps/asset-workbench/app.js`
- `web-apps/asset-workbench/tests/test_export_runner.py`
- `web-apps/asset-workbench/README.md`
- `tools/roblox-asset-uploader/upload_asset.py`
- `assets/model-requests/*.md`
- `plan.md`
- `log.md`

### Verification
- All 11 focused workbench unit tests pass, including the mocked combined Albedo decal + GLB upload flow.
- Python compilation, `node --check app.js`, and `npm.cmd list --depth=0` pass.
- Generated and checked all 65 request specs: 16 weapons and 49 props; no monsters; `Handle` is present on weapons and `SecondHandle` only on two-handed weapons.
- No Blender export or Roblox cloud upload was run. Browser/API localhost smoke testing remains blocked by the sandbox network policy.

## [gemini] 2026-12-10 - Add Local GLB and Exporter Intake [DONE]
### Goal
1. Let users preview a chosen local GLB without first exporting it.
2. Show embedded GLB texture maps and allow local image maps to be previewed/applied to the selected model.
3. Let users choose a Python exporter file or paste code, validate its syntax, and save it as a new approved Firearms exporter.
4. Import a chosen GLB into the selected project asset only after explicit confirmation.

### Files to Touch
- `web-apps/asset-workbench/app.py`
- `web-apps/asset-workbench/export_runner.py`
- `web-apps/asset-workbench/index.html`
- `web-apps/asset-workbench/styles.css`
- `web-apps/asset-workbench/app.js`
- `web-apps/asset-workbench/tests/test_export_runner.py`
- `web-apps/asset-workbench/README.md`
- `plan.md`
- `log.md`

### Verification
- Seven focused workbench unit tests pass, including exporter syntax/name/overwrite validation and GLB format/overwrite behavior.
- `node --check`, Python compilation, `npm.cmd list --depth=0`, and HTML/JavaScript selector wiring checks pass.
- Browser and HTTP smoke testing against `127.0.0.1:8765` were blocked by the sandbox network domain policy. No Roblox upload or Blender export was run.

## [gemini] 2026-12-10 - Build Local Blender Asset Workbench [DONE]
### Goal
1. Build a local-only web GUI that reads weapon model names and statuses from `ASSET_PRODUCTION_LIST.md`.
2. Show GLB previews for assets whose local files exist and run allowlisted Blender exporter scripts.
3. Upload generated models through the existing Roblox Open Cloud uploader without exposing credentials to the browser.
4. Offer a reviewable registry/document patch after upload and apply it only after explicit user action.

### Files to Touch
- `web-apps/asset-workbench/app.py` (new)
- `web-apps/asset-workbench/export_runner.py` (new)
- `web-apps/asset-workbench/index.html` (new)
- `web-apps/asset-workbench/styles.css` (new)
- `web-apps/asset-workbench/app.js` (new)
- `web-apps/asset-workbench/package.json` (new)
- `web-apps/asset-workbench/package-lock.json` (new)
- `web-apps/asset-workbench/.gitignore` (new)
- `web-apps/asset-workbench/README.md` (new)
- `web-apps/asset-workbench/tests/test_export_runner.py` (new)
- `ASSET_PRODUCTION_LIST.md`
- `plan.md`
- `log.md`

### Verification
- Five focused Python tests passed, including inventory parsing, exporter path allowlisting, grouped-row safety, stale-patch rejection, and patch application.
- Python syntax checks, `node --check`, and `npm.cmd list --depth=0` passed; Three.js `0.180.0` is installed.
- The app process started, but browser/API smoke testing was blocked by the sandbox network policy for `127.0.0.1`. No Blender export or Roblox cloud upload was run.

## [gemini] 2026-12-10 - Expand Firearm Asset and Animation Backlog [DONE]
### Goal
1. Reconcile existing firearm models and the four ammo pools from project source.
2. Add proposed firearm, magazine, cartridge, and ammo-container model targets.
3. Document Blender Python production requirements and firearm animation targets in one Markdown asset list.

### Files to Touch
- `ASSET_PRODUCTION_LIST.md`
- `plan.md`
- `log.md`

### Verification
- The production list now includes the existing model statuses, four ammo pools, proposed firearms and accessories, Blender Python guidance, and the firearm animation backlog.
- The workbench parser reads 34 model/accessory keys, including five Done entries and five local GLB files.

## [gemini] 2026-12-10 - Fix Cropped Bleed and Low-Energy Screen Effects [IN PROGRESS]
### Goal
1. Make the bleeding and low-energy vignette canvases cover the full display across device aspect ratios and safe-area sizes.
2. Preserve their existing edge gradients, colors, intensity, and gameplay behavior.

### Files to Touch
- `src/client/survival/VictimFeedbackClient.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`
- `plan.md`
- `log.md`

### Verification
- Both vignette builders explicitly use `ScreenInsets = Enum.ScreenInsets.None`.
- Static source check passed; edge-bound geometry passed at `320x720`, `390x844`, `616x839`, `874x402`, and `1920x1080`.
- Rojo sourcemap/build is blocked because the sandbox denied Aftman access to `C:\Users\ASUS\.aftman\auth.toml`; Roblox Studio `F5` playtest was not run.

## [gemini] 2026-12-10 - Mobile HUD Access and Sniper Scope Repair [IN PROGRESS]
### Goal
1. Move left-side throwable controls clear of Roblox chat and hide them while the Roblox menu is open.
2. Add a mobile dev-console button beside the flashlight, shown only to allowlisted Roblox UserIds.
3. Enforce the same developer allowlist on the server for every dev remote action.
4. Fix the undefined viewport reference in the sniper scope path and preserve full-canvas mask coverage.

### Files to Touch
- `src/client/PistolClient.luau`
- `src/client/ui/waist/ShdWaistHudMobileLayout.luau`
- `src/client/survival/ShoulderLightClient.luau`
- `src/client/survival/WorkbenchClient.luau`
- `src/client/survival/SurvivalClientBootstrap.luau`
- `src/server/survival/SurvivalBootstrap.luau`
- `src/shared/survival/DevAccessConfig.luau` (new)
- `plan.md`
- `log.md`

### Verification
- Luau guardrail and authorization/source invariant checks passed; mobile HUD geometry passed at `900x604`, `616x839`, `874x402`, and `676x580`.
- Rojo sourcemap/build is blocked because the sandbox denied Aftman access to `C:\Users\ASUS\.aftman\auth.toml`; Roblox Studio `F5` playtest was not run.

## [gemini] 2026-12-10 - Clean Up Mobile Duel Controls [DONE]
### Goal
1. Move the mobile PARRY/HVY control away from the harmonized ATK and Roblox jump controls.
2. Refine TOP/L/R guard selector spacing and active-state styling without changing input behavior.
3. Verify duel control rectangles do not overlap at the landscape reference viewport.

### Files to Touch
- `src/client/survival/MobileControlsClient.luau`
- `plan.md`
- `log.md`

### Verification
- `rojo sourcemap default.project.json -o sourcemap.json` passed.
- `rojo build default.project.json -o Test-map.rbxl` passed.
- Static geometry check passed at `874x402` and `676x580`; PARRY/HVY clears ATK, JUMP, DODGE, FREE, and the guard wheel. TOP/L/R targets fit and do not overlap.
- Touched-file Luau guardrail scan passed.
- Live Roblox Studio `F5` playtest was not run.

## [gemini] 2026-12-10 - Align Mobile HUD Typography with SHD Theme [DONE]
### Goal
1. Use shared SHD font and color tokens for mobile combat controls.
2. Keep existing labels, sizes, positions, behavior, and touch targets unchanged.
3. Replace equivalent hard-coded HUD font choices with the shared theme tokens.

### Files to Touch
- `src/client/survival/MobileControlsClient.luau`
- `src/client/ui/ShdWaistHudClient.luau`
- `plan.md`
- `log.md`

### Verification
- `rojo sourcemap default.project.json -o sourcemap.json` passed.
- `rojo build default.project.json -o Test-map.rbxl` passed.
- Touched-file guardrail scan passed; no direct `Enum.Font` assignments remain.
- Live Roblox Studio `F5` playtest was not run.

## [gemini] 2026-12-10 - Fix Clipped Mobile Combat Controls [DONE]
### Goal
1. Keep FIRE within the actual full-screen parent bounds when a weapon is equipped.
2. Keep the unarmed DODGE button within the same full-screen bounds.
3. Verify armed and unarmed states and remove temporary diagnostics.

### Files to Touch
- `src/client/ui/waist/ShdWaistHudMobileLayout.luau`
- `src/client/survival/MobileControlsClient.luau`
- `plan.md`
- `log.md`

## [gemini] 2026-12-10 - Keep Mobile Combat Controls Within Device Safe Area [DONE]
### Goal
1. Prevent bottom-anchored mobile combat controls from being clipped by device safe areas.
2. Preserve existing button sizes, positions, and visual styling where the viewport is already safe.
3. Verify with Rojo and targeted Luau guardrail checks.

### Files to Touch
- `src/client/survival/MobileControlsClient.luau`
- `plan.md`
- `log.md`

## [gemini] 2026-12-10 - Replace Waist HUD Mobile Layout with User-Pasted Module [DONE]
### Goal
1. Replace the existing mobile waist HUD layout module with the supplied source.
2. Preserve the module API consumed by `ShdWaistHudClient.luau`.
3. Run Rojo and targeted Luau guardrail checks.

### Files to Touch
- `src/client/ui/waist/ShdWaistHudMobileLayout.luau`
- `plan.md`
- `log.md`

## [gemini] 2026-12-10 - Create R15 Animation Asset List [DONE]
### Goal
1. Reconcile implemented R15 animation keys and asset IDs with the current source, crouch/prone spec, and production backlog.
2. Create `ANIMS_ASSET_LIST.md` with completed, remaining, and optional monster animation assets.
3. Link the focused inventory from `ASSET_PRODUCTION_LIST.md` without changing unrelated production status.

### Files to Touch
- `ANIMS_ASSET_LIST.md` (new)
- `ASSET_PRODUCTION_LIST.md`
- `plan.md`
- `log.md`

## [gemini] 2026-12-10 - UI/UX Platform Refactor (PC vs Mobile Layout Split) [DONE]
### Goal
1. Centralize platform detection & UI helpers in `src/client/ui/UiPlatform.luau`.
2. Split `ShdWaistHudClient.luau` and `ShdWeaponStripClient.luau` into dedicated PC & Mobile layout modules (Fase 1).
3. Split `WorkbenchClient.luau` into `WorkbenchPcLayout.luau` & `WorkbenchMobileLayout.luau` (Fase 2).
4. Split `LimbHUD.luau`, `DownedActionWheelClient.luau`, and `LimbReattachClient.luau` PC vs Mobile layouts (Fase 3).
5. Clean up `MobileControlsClient.luau` and separate PC vs Mobile layout constants in `DuelGuardWidgetClient.luau`, `ShdWorldArClient.luau`, and `DevToolsConsoleClient.luau` (Fase 4).

### Files to Touch
- `src/client/ui/UiPlatform.luau`
- `src/client/ui/waist/*`, `src/client/ui/ShdWaistHudClient.luau`
- `src/client/ui/weapons/*`, `src/client/ui/ShdWeaponStripClient.luau`
- `src/client/survival/ui/*`, `src/client/survival/WorkbenchClient.luau`
- `src/client/ui/limb/*`, `src/client/LimbHUD.luau`, `src/client/survival/DownedActionWheelClient.luau`, `src/client/survival/LimbReattachClient.luau`
- `src/client/survival/MobileControlsClient.luau`, `src/client/survival/DuelGuardWidgetClient.luau`, `src/client/ui/ShdWorldArClient.luau`, `src/client/ui/DevToolsConsoleClient.luau`

## [gemini] 2026-12-09 - Scout Perk `TrackScanner`, Blinking Monster Trails, Party Glow Share & Assist XP [DONE]
### Goal
1. Add `TrackScanner` perk (`SCT-TRK`) to the `Scout` branch in `MasteryConfig.luau`, `SurvivalTypes.luau`, and `MasteryService.luau`.
2. Record monster movement history (`TrackTrail_1..6`) & `TrackGoalPos` in `MonsterAiService.luau`.
3. Add `PartyScanShare` glow/weakpoint sharing & Scout Assist XP when a party member kills a scanned monster in `MonsterComponentService.luau`.
4. Render blinking ground trail circles (incoming cyan trail + outgoing amber path) and party-shared monster/weakpoint highlights in `MonsterFocusClient.luau`.

### Files to Touch
- `src/shared/survival/SurvivalTypes.luau`
- `src/shared/survival/MasteryConfig.luau`
- `src/server/survival/MasteryService.luau`
- `src/server/survival/MonsterAiService.luau`
- `src/server/survival/MonsterComponentService.luau`
- `src/client/survival/MonsterFocusClient.luau`

## [gemini] 2026-12-09 - True Area-Wide Random Spawn Points & Random Active Counts (Capped at Existing Max) [DONE]
### Goal
1. Expand `MonsterAiService.luau` from small single-point jitter to multi-anchor area pools per species across Ring 1, Ring 2, Ciliwung Gorge, and Ring 3 (`140..220` stud scatter), re-rolling area anchors on every respawn.
2. Randomize active monster counts per species (`1..maxExisting`, e.g. `1..3` StalkerHounds, `1..2` Behemoths/Wendigos/Crawlers, `1` CinderGoliath) and dynamic encounter caps in `EncounterSpawnerService.luau` (`1..MaxDynamicLurkers`, `1..MaxDynamicAlphaHounds`).
3. Randomize active Bandit Scavenger count (`2..4`, capped at 4) and expand their Ring 1 / Ring 2 area pool in `NpcDuelistService.luau`.

### Files to Touch
- `src/server/survival/MonsterAiService.luau`
- `src/server/survival/EncounterSpawnerService.luau`
- `src/server/survival/NpcDuelistService.luau`

## [gemini] 2026-12-09 - Smooth Realistic 24h Day / Afternoon (Sore) / Dusk / Night Transitions [DONE]
### Goal
1. Replace the 3-point `ClockTime` presets in `DayNightConfig.luau` (which previously caused `ClockTime` to reverse backward during Dusk and snap at Dawn) with continuous 24-hour multi-keyframe solar & atmospheric presets covering Morning (`06:15`), Midday (`12:30`), Afternoon/Sore (`15:45`), Golden Sunset (`17:30`), Blue Hour Twilight (`18:30`), Midnight (`00:30`), and Pre-Dawn (`05:00`).
2. Update `DayNightService.luau` to interpolate smoothly across keyframes every frame (`Heartbeat`) with `ClockTime % 24` monotonic progression, Jakarta latitude (`-6.3`), and `1.0s` throttled network attribute sync.

### Files to Touch
- `src/shared/survival/DayNightConfig.luau`
- `src/server/survival/DayNightService.luau`

## [gemini] 2026-12-09 - Randomize Monster & Bandit Spawns, Remove Gate Bandits, Add Bandit Wandering AI [DONE]
### Goal
1. Randomize monster initial & respawn positions around each area anchor in `MonsterAiService.luau` (excluding `SafeShelter`, water/cliffs, and building roofs/interiors).
2. Remove the two front-gate bandits (`Bandit Duelist A` & `Bandit Duelist B`) from `NpcDuelistService.luau` while keeping `Duel Test Dummy` as the stationary training target.
3. Randomize Bandit Scavenger spawn & respawn locations across Ring 1 / Ring 2 outside `SafeShelter`, add Pathfinding-backed Wandering AI (`IdlePause` -> `Walking` -> `IdlePause`), and match player ALS locomotion & animation parity (`WalkSpeed = 8.5` + `IsWalkToggled` during patrol, `11.0` during duel).

### Files to Touch
- `src/server/survival/MonsterAiService.luau`
- `src/server/survival/NpcDuelistService.luau`

## [gemini] 2026-12-09 - Align SandboxWorldBuilder & All Structure Generators to DEMNAS Terrain + Persist 1-Folder-Per-Area in Studio Editor [DONE]
### Goal
1. Re-bake `JakartaCityLayout.luau` against the new `DEMNAS 8m` + sculpted underpass terrain heightmap while protecting the 1:1 Dual-Carriageway TB Simatupang Tollway (`HighwaySplineData` + all 6 corridor sites) from overlapping buildings, trees, old 40-stud gantries, or shoulder vehicles.
2. Update `SandboxWorldBuilder.luau` so every SafeShelter wall segment, IronWallGate, Corner Bastion, Medical Station, Perk Bench, Convoy Dispatch Board, and Hero Rock samples exact local ground elevation (eliminating floating North Gate / wall gaps on sloped DEMNAS terrain).
3. Consolidate all structure generation (`SandboxWorldBuilder`, `JakartaCityPopulator`, `HighwayBuilderService`, `WorkbenchService`, `SalvageScoutService`) into `Workspace.WorldAreas` with **1 clean Folder per Area** (`Area_SafeShelter`, `Area_JakartaTollway`, `Area_Ring1_Perimeter`, `Area_Ring2_Villages`, `Area_SmugglerCamp`, `Area_Ring3_GroundZero`) so each area can be toggled/hidden in 1 click in Studio Explorer.
4. Make all runtime services idempotently reuse & wire pre-built Studio Editor structures (zero duplicate spawning on `Play (F5)`), and populate all 6 Area folders directly inside the live Studio `Edit` DataModel.

### Files to Touch
- `tools/terrain-pipeline/extract_osm_buildings.py`
- `src/server/survival/JakartaCityLayout.luau`
- `src/shared/survival/ZoneConfig.luau`
- `src/server/survival/SandboxWorldBuilder.luau`
- `src/server/survival/JakartaCityPopulator.luau`
- `src/server/survival/HighwayBuilderService.luau`
- `src/server/survival/WorkbenchService.luau`
- `src/server/survival/SalvageScoutService.luau`

## [gemini] 2026-12-09 - CinderGoliath V1.0 Ring 3 Apex Boss + Monster Carve Drops Pack V3 (Strict AJU Integration) [DONE]
### Goal
1. Export `CinderGoliath.glb` (`23` MeshParts mapped to `MutantBeast` 1K PBR atlas) from `cindergoliath_apex_boss_v1.py` and all 6 individual 3D trophy `.glb`s (`VocalSac_T1`, `CrawlerBileGland_T2`, `StalkerSinew_T1`, `BehemothCoreShard_T2`, `ApexFurnaceCore_T3`, `VolcanicSlagBarrel_T3` mapped to `MonsterCarveDrops` 1K PBR atlas) from `monster_carve_drops_pack_v3.py` in headless Blender 5.2, and visually inspect EEVEE preview renders.
2. Upload all 7 `.glb`s via Roblox Open Cloud, register their Asset IDs in `src/shared/WeaponAssets.luau`, and map their PBR families in `src/server/survival/CloudModelLoader.luau`.
3. Adapt `CinderGoliath` (`GorillaKnuckleWalker` gait, `HipHeight = 5.70`, 6 HZD destructible parts, `VolcanicGroundSlam`, `MoltenSlagCharge`, `FurnaceVentEruption`, `TailWhip`, and Ring 3 Ground Zero spawn) + Tier-3 Carve Drops (`ApexFurnaceCore_T3`, `VolcanicSlagBarrel_T3`, plus `CrawlerBileGland_T2` catalog entry & physical 3D trophy drops) natively into our strict Avatar Joint Upgrade (AJU) architecture (`AnimationConstraint.Transform` + `BallSocketConstraint` + 2-bone IK, `0 Motor6D`, `0 .C0/.C1`).
4. Push the 16 pre-sculpted underpass voxel bands (`work/voxel_bands/band_00..15.b64`) into Studio `Workspace.Terrain`, run `rojo sourcemap` + `rojo build`, run static AJU guardrails, and verify live in Studio Playtest.

### Files to Touch
- `assets/blender/Monsters/cindergoliath_apex_boss_v1.py` (new)
- `assets/blender/Monsters/monster_carve_drops_pack_v3.py` (new)
- `src/shared/WeaponAssets.luau`
- `src/server/survival/CloudModelLoader.luau`
- `src/shared/survival/SurvivalTypes.luau`
- `src/shared/survival/BackpackConfig.luau`
- `src/shared/survival/MonsterConfig.luau`
- `src/shared/survival/ProceduralMonsterAnim.luau`
- `src/server/survival/MonsterRigBuilder.luau`
- `src/server/survival/MonsterComponentService.luau`
- `src/server/survival/MonsterAiService.luau`
- `src/client/survival/MonsterAnimClient.luau`
- `src/client/ui/DevToolsConsoleClient.luau`

## [gemini] 2026-12-09 - Upload & Mount 7 Jakarta Corridor Structural Modules Across All 6 Sites [DONE]
### Goal
Export, preview, upload to Open Cloud, and mount all 7 1:1 modular corridor structures from `JAKARTA_CORRIDOR_STRUCTURES_PROD.py` (`UnderpassPortal_TwinChevron`, `TrenchWall_CurvedPrecast32`, `TunnelBox_Interior32`, `CiliwungBridge_Parapet32`, `Overpass_CrossGirder_TPier`, `TapalKuda_CurvedRamp_Seg`, `TollwayMedian_DualJersey32`) across all 6 South Jakarta road sites simultaneously:
1. Register Open Cloud asset IDs in `src/shared/WeaponAssets.luau` and `JakartaTollway` PBR mapping in `src/server/survival/CloudModelLoader.luau`.
2. Wire child hooks (`LampHead*` -> night `SpotLight`, `TunnelLight_*` -> 24/7 warm `PointLight`, `PortalBanner` -> `SurfaceGui` underpass sign) and place all 6 site structures in `src/server/survival/HighwayBuilderService.luau` and `src/server/survival/JakartaCityPopulator.luau`.

### Files to Touch
- `assets/blender/PropsAndWorld/JAKARTA_CORRIDOR_STRUCTURES_PROD.py`
- `src/shared/WeaponAssets.luau`
- `src/server/survival/CloudModelLoader.luau`
- `src/server/survival/HighwayBuilderService.luau`
- `src/server/survival/JakartaCityPopulator.luau`

## [gemini] 2026-12-09 - Pre-Sculpt Watertight Underpass Trenches & Solid-Core Tunnel Hills (Site 1 & Site 6) [DONE]
### Goal
Prepare `Workspace.Terrain` and spline/bore carving for earth-covered underpasses (`Site 1: Underpass Rancho / Tanjung Barat` & `Site 6: Underpass Pasar Minggu Raya`) ahead of the 7 new Blender `.glb` corridor modules:
1. Sculpt sunken approach ramps (`~185` studs West/East on Site 1; North/South trenches on Site 6) directly in `build_gaea_terrain.py` while keeping `>= 26` studs (`~10+` studs solid roof cap above `16.2`-stud bore) of earth + cross-road asphalt over the covered tunnel sections.
2. Extend `bottomVyActive` solid voxel core down below tunnel floor (`vy <= 4` on Site 1, `vy <= 0` on Site 6) in `studio_write_voxels.luau` so 3D tunnel bore cuts never expose hollow thin-shell voids.
3. Align `extract_tollway_splines.py` smooth ramp-to-bore elevation profile (`Layer = -1` inside `X = 318..680`) and carve bounded-height 3D tunnel bores in `HighwayBuilderService.luau` without puncturing the hilltop/U-turn above.

### Files to Touch
- `tools/terrain-pipeline/build_gaea_terrain.py`
- `tools/terrain-pipeline/studio_write_voxels.luau`
- `tools/terrain-pipeline/extract_tollway_splines.py`
- `src/shared/survival/JakartaTerrainData.luau`
- `src/server/survival/JakartaTerrainGrid.luau`
- `src/shared/survival/HighwaySplineData.luau`
- `src/server/survival/HighwayBuilderService.luau`

## [gemini] 2026-12-09 - Floating Minimalist DevTools Console + World Time Control (Day / Dusk / Night / Freeze) [IN PROGRESS]
### Goal
Move DevTools out of Menu `[M]` into a minimalist, user-intuitive floating console (`DevToolsConsoleClient.luau`) toggled with `[F8]` or the `[F8] DevTools` button in `[M]`, and add World Time controls:
1. **DayNightService & Server (`DayNightService.luau`, `SurvivalBootstrap.luau`)**:
   - Expose `DayNightService.SetPhase(phase)` (`"Day" | "Dusk" | "Night"`) and `DayNightService.SetTimeFrozen(frozen)` and wire `SetWorldTime` / `ToggleTimeFreeze` in `DevToolsAction`.
2. **Floating Minimalist Console (`DevToolsConsoleClient.luau`)**:
   - Standalone `ScreenGui` (`~460x540` desktop, responsive mobile) with `[X]` / `[F8]` close, instant live search bar across all commands, 5 clean tabs (`Weapons`, `Items`, `Monsters`, `Time`, `Player`), `Items` sub-filters (`Meds & Gadgets`, `Ammo & Gold`, `City & Bio Drops`), `Monsters` 3 AI modes (`Hostile`, `Idle Patrol`, `Stand Still`), and `Time` controls (`Day`, `Dusk`, `Night`, `Freeze Time`).
3. **Menu `[M]` Cleanup (`LimbHUD.luau`, `SurvivalClientBootstrap.luau`)**:
   - Restore Menu `[M]` to 6 clean tabs (`Body..Settings`), keep `[F8] DevTools` button at bottom-left to open the floating console (and close `[M]` cleanly so the 3D world is visible behind the console).

### Files to Touch
- `src/server/survival/DayNightService.luau`
- `src/server/survival/SurvivalBootstrap.luau`
- `src/client/ui/DevToolsConsoleClient.luau` (new)
- `src/client/LimbHUD.luau`
- `src/client/survival/SurvivalClientBootstrap.luau`

## [gemini] 2026-12-09 - Add MonsterAiService Compatibility Hooks (SpawnMonster, ReportNoise, ApplyHit) & Archetype Attribute [DONE]
### Goal
Verify existing gun (`PistolService.luau`) & melee (`MeleeService.luau`) monster hit/noise hooks and expose `MonsterAiService.SpawnMonster`, `MonsterAiService.ReportNoise`, `MonsterAiService.ApplyHit`, plus `Archetype` attribute compatibility on spawned monster models.

### Files to Touch
- `src/server/survival/MonsterAiService.luau`
- `src/server/survival/MonsterComponentService.luau`

## [gemini] 2026-12-09 - Adapt Monster Rig & Procedural Anim (RukoLurker, CiliwungCrawler, NocturnalAlphaHound) to AJU [DONE]
### Goal
Adapt the distinct gait, anatomy, and part-break procedural behaviors from `BeyondWall_MonsterRig_And_AI_Luau` (`AcousticCrawler` for `RukoLurker`, `SprawledAmphibian` S-curve slither/rowing for `CiliwungCrawler`, and 1.14x scaled `NocturnalAlphaHound`) into our native **Avatar Joint Upgrade (AJU)** `AnimationConstraint.Transform` + 2-bone analytical IK pipeline (`0 Motor6D`, `0 .C0/.C1`).

### Files to Touch
- `src/shared/survival/ProceduralMonsterAnim.luau`
- `src/server/survival/MonsterRigBuilder.luau`
- `src/client/survival/MonsterAnimClient.luau`
- `src/server/survival/MonsterComponentService.luau`

## [gemini] 2026-12-09 - Center Stats Value Label Alignment in LimbHUD [DONE]
### Goal
Center `valL.TextXAlignment` (`Enum.TextXAlignment.Center`) on the Agent Stats row in `LimbHUD.luau` so the stat point value sits centered between the `-` and `+` buttons.

### Files to Touch
- `src/client/LimbHUD.luau`

## [gemini] 2026-12-09 - DataStore PlayerProfileService, Open-World Persistence & SHD Combat-Tag System [DONE]
### Goal
Implement full `DataStoreService` persistence (`PlayerProfileService.luau`) with automatic Studio/Live scope isolation (`Studio_v1` + Mock fallback vs `Live_v1`), session locking (`UpdateAsync` + 180s stale-lock lease), schema `v1` migration/sanitization, open-world coordinate + limb/vitality/severed-arm resume (`0 HumanoidRootPart.Anchored = true`), 15s Combat-Tag + Anti-Bleed-Log + Anti-Bounty-Log rules (physical `DroppedSalvage` satchel drop + Warden bounty payout), SHD `WANTED`-style HUD `COMBAT TAG` card, Settings `[M]` persistence, and `DevTools [F8]` `Force Save Profile` & 2-click `Wipe / Reset Profile` controls.

### Files to Touch
- `src/shared/survival/SurvivalTypes.luau`
- `src/shared/survival/SurvivalRemotes.luau`
- `src/server/survival/PlayerProfileService.luau` (new)
- `src/server/survival/MasteryService.luau`
- `src/server/survival/BackpackService.luau`
- `src/server/survival/BountyCrimeService.luau`
- `src/server/survival/MedicalService.luau`
- `src/server/survival/ThrowableService.luau`
- `src/server/survival/WorkbenchService.luau`
- `src/server/LimbHealthService.luau`
- `src/server/PistolService.luau`
- `src/server/survival/MeleeService.luau`
- `src/server/survival/DuelCombatService.luau`
- `src/server/survival/SurvivalBootstrap.luau`
- `src/client/ui/PerformanceTierClient.luau`
- `src/client/ui/ShdWaistHudClient.luau`
- `src/client/LimbHUD.luau`

## [gemini] 2026-12-09 - Survival Horror Balancing Batch 3: 20m Day/Night Cycle, SHD Shoulder Flashlight `[F]`, Dynamic Encounter Spawner, `RukoLurker` V5.0, `WendigoWalker` V6.0, `Nocturnal Alpha Hound` & `Bandit Scavengers` [DONE]
### Goal
Execute Batch 3 of `survival_horror_balancing_spec.md`:
1. **Blender 5.2 3D PBR Assets + EEVEE Contact Sheet + Open Cloud Upload (`build_rukolurker_and_bandit.py`, `WeaponAssets.luau`, `CloudModelLoader.luau`)**:
   - Build watertight 17-Part `RukoLurker.glb` (blind hunched indoor mutant with flared acoustic ear-crests, long claws, `Comp_AcousticCrest`, `Comp_VocalSac` -> `VocalSac_T1`, and leg tendons) mapped to `MutantBeast` 1K 4-Map PBR.
   - Build `BanditHeadMask.glb` (scrap hood + respirator mask) and `BanditChestRig.glb` (welded tactical scrap vest) mapped to `FrontierFort` 1K 4-Map PBR.
   - Visually inspect EEVEE contact sheet and upload via Open Cloud.
2. **20-Minute Day/Night Cycle & SHD Shoulder Flashlight `[F]` (`DayNightConfig.luau`, `DayNightService.luau`, `ShoulderLightClient.luau`)**:
   - 20-minute cycle (`11m Day -> 2m Dusk + Watchtower Siren -> 7m Pitch-Dark Night + Night Drop Bonus`).
   - `[F]` / Mobile `Light` shoulder spotlight with night stealth bonus when turned off (`SurvivalFlashlightOn = false`).
3. **Monster #1 `RukoLurker`, `Nocturnal Alpha Hound` & Dynamic Proximity Spawner (`MonsterConfig.luau`, `ProceduralMonsterAnim.luau`, `MonsterAiService.luau`, `MonsterComponentService.luau`, `EncounterSpawnerService.luau`, `SalvageScoutService.luau`)**:
   - Register `RukoLurker` (short 16-stud blind sight range, 1.65x acoustic sensitivity, shrieks to alert nearby Hounds when shot with loud guns) and `NocturnalAlphaHound` (1.14x nocturnal pack hunter with severe bleed and night stealth response).
   - Dynamic proximity encounter spawner around active players (150-270 studs) with automatic distant despawn (> 380 studs) to keep RAM/CPU low.
4. **Bandit Scavengers Outfit & Loot (`NpcDuelistService.luau`, `DownedInteractionService.luau`, `Batch3Bootstrap.server.luau`, `Batch3ClientBootstrap.client.luau`)**:
   - Equip Bandit Duelists + Ring 1 Scavenger with `BanditHeadMask` & `BanditChestRig` and award city mechanical salvage on `Rob`.
5. **Rojo Build + Static AJU Guardrails + Live Studio Verification**.

### Files to Touch
- `assets/blender/Monsters/build_rukolurker_and_bandit.py` (new)
- `src/shared/WeaponAssets.luau`
- `src/server/survival/CloudModelLoader.luau`
- `src/shared/survival/DayNightConfig.luau` (new)
- `src/shared/survival/MonsterConfig.luau`
- `src/shared/survival/ProceduralMonsterAnim.luau`
- `src/server/survival/MonsterAiService.luau`
- `src/server/survival/MonsterComponentService.luau`
- `src/server/survival/SalvageScoutService.luau`
- `src/server/survival/DayNightService.luau` (new)
- `src/server/survival/EncounterSpawnerService.luau` (new)
- `src/server/survival/NpcDuelistService.luau`
- `src/server/survival/DownedInteractionService.luau`
- `src/server/Batch3Bootstrap.server.luau` (new)
- `src/client/survival/ShoulderLightClient.luau` (new)
- `src/client/Batch3ClientBootstrap.client.luau` (new)

## [gemini] 2026-12-08 - DevTools V2 Console (Menu [M] Tab 7 Submenus: Weapons, Specific Items/Drops, Passive-Idle Monster Spawner, Player State) [DONE]
### Goal
Replace the legacy `DevPanel` in `LimbHUD.luau` with a full **Tab 7: DEVTOOLS** inside Menu `[M]` featuring 4 submenus (`WEAPONS`, `ITEMS`, `MONSTERS`, `PLAYER`):
1. **Remote & Server Validation (`SurvivalRemotes.luau`, `SurvivalBootstrap.luau`)**:
   - Add `DevToolsAction` RemoteEvent gated to Studio / Place Creator (`RunService:IsStudio() or player.UserId == game.CreatorId or game.CreatorId == 0`) for giving specific weapons, specific meds/gadgets/ammo/16 materials 1-by-1, credits, spawning/clearing monsters, and healing/leveling/testing injuries.
2. **Monster Spawner with `AI Hostile: ON / OFF (Idle)` (`MonsterAiService.luau`)**:
   - Add `SpawnDevMonster(speciesId, spawnCF, passiveIdle)` and `ClearDevMonsters()`; when `DevPassiveIdle == true`, the monster stands idle without chasing or attacking.
3. **Menu `[M]` Tab 7 Submenus UI (`LimbHUD.luau`)**:
   - Remove old `DevPanel` (`Reset HP`, `Recover`, `Target`, `-Head`, etc.) and wire `[F8]` / bottom-left DevTools button to open Tab `7. DEVTOOLS` with submenus (`WEAPONS`, `ITEMS` with `Meds & Gadgets` / `Ammo` / `City & Bio Drops` 1-by-1, `MONSTERS` with `AI Hostile` toggle, and `PLAYER`).

### Files to Touch
- `src/shared/survival/SurvivalRemotes.luau`
- `src/server/survival/MonsterAiService.luau`
- `src/server/survival/SurvivalBootstrap.luau`
- `src/client/LimbHUD.luau`

## [lead] 2026-12-08 - Replace world hiding with private Armory terminal view [DONE]
### Goal
Opening `[M]` should show the local player a private client-only Armory room, while the real avatar stays at its world position and nearby players see the scan pose plus a holographic body HUD.
### Design Read
Private SHD field terminal for survival players, using the existing slate and amber palette and scan HUD language; ENERGY 2 / RHYTHM 2 / MOTION 2. Room walls isolate the avatar from the live map, while the replicated scan display remains visible to nearby observers.
### Changes
1. Remove terminal world-part, humanoid-label, billboard, and corridor transparency/suppression behavior.
2. Render a local avatar clone and Armory room at a private stage location; point the terminal camera at it and restore the normal camera on close.
3. Play the scan animation once from the server and hold its final pose until terminal close.
4. Show a client-rendered holographic body HUD to observers while the server marks the avatar in the terminal.
### Files to Touch
- `src/client/ui/ShdStageAtmosphere.luau`
- `src/client/ui/TerminalScanObserverClient.luau`
- `src/client/SmoothCameraController.luau`
- `src/client/LimbHUD.luau`
- `src/client/init.client.luau`
- `src/shared/ActiveRagdollController.luau`
- `src/server/survival/SurvivalBootstrap.luau`
- `plan.md`
- `log.md`
### Verification
- PASS: targeted static checks confirm the Armory scene uses a local clone, contains no world transparency/suppression path, and preserves the scan track.
- PASS: modified Luau files retain `--!strict`, balanced delimiters, and no new AJU guardrail violations; HUD text contrast is 11.80:1 and 9.61:1.
- BLOCKED: Rojo sourcemap stopped when Aftman could not open `C:\Users\ASUS\.aftman\auth.toml`; build was not reached.
- NOT RUN: Roblox Studio `F5` playtest; runtime behavior still needs in-Studio verification.

## [lead] 2026-12-08 - Restore world props when closing terminal [DONE]
### Goal
World buildings and props remain hidden after closing `[M]` because the normal `LimbHUD:Close()` path does not deactivate the SHD stage.
### Changes
1. Deactivate `StageAtmosphere` on normal terminal close so saved world visibility is restored and its descendant listener is disconnected.
2. Verify both terminal open and close call the matching stage lifecycle methods.
### Files to Touch
- `src/client/LimbHUD.luau`
- `plan.md`
- `log.md`
### Verification
- PASS: targeted regression check confirms `Open()` activates the stage, `Close()` deactivates it, and stage deactivation restores saved part visibility and disconnects the descendant listener.
- PASS: `git diff --check`.
- NOT RUN: live Studio Play validation; the Studio MCP could not initialize in this environment.
- BLOCKED: Rojo validation remains unavailable because prior sandbox access to `C:\Users\ASUS\.aftman\auth.toml` was denied.

## [lead] 2026-12-08 - Isolate SHD terminal stage and hold local idle [DONE]
### Goal
Opening `[M]` leaves NPCs, other players, and small world props visible around the local avatar. Keep only the local avatar and SHD stage visible, force the local locomotion layer to `ALS_Idle`, and restore hidden world parts and billboards when the stage closes or is destroyed.
### Changes
1. Track and hide non-local Workspace `BasePart`s and billboards while the stage is active, including newly spawned objects.
2. Keep the local avatar and SHD stage contents visible.
3. Remove the hand-to-ear menu pose, force the local locomotion blend to `ALS_Idle`, and stop pending locomotion transitions while the menu is open.
4. Restore hidden world-part transparency and billboard enabled states on stage close and destruction; verify helper wiring and static guardrails.
### Files to Touch
- `src/client/ui/ShdStageAtmosphere.luau`
- `src/shared/ActiveRagdollController.luau`

### Verification
- PASS: static regression checks confirm world BaseParts, NPC Humanoids, and billboards are hidden while preserving the local avatar, camera contents, and SHD stage; saved state is restored on close/Destroy.
- PASS: static regression checks confirm the local ALS layer targets `ALS_Idle`, pending locomotion transitions stop, and the menu hand-to-ear pose is removed.
- PASS: both changed Luau files retain `--!strict`, project AJU guards, and balanced delimiters.
- NOT RUN: live Studio Play validation. The Studio MCP could not initialize in this environment.
- BLOCKED: Rojo build/sourcemap validation. Aftman access to `C:\Users\ASUS\.aftman\auth.toml` was denied by the sandbox in the preceding validation attempt.

## [lead] 2026-12-08 - Fix SHD stage nil helper calls [DONE]
### Goal
Fix the client errors when opening the `[M]` terminal and during its render-step update. Studio reports nil function calls in `ShdStageAtmosphere.SetActive` and `Step`; both call `suppressNearbyHumanoids`, while the implemented helper is named `suppressOtherHumanoids`.
### Changes
1. Replace both stale helper references with the implemented helper name.
2. Verify the source references and static guardrails.
3. Attempt Rojo and Studio validation; both remain blocked by environment access.
### Files to Touch
- `src/client/ui/ShdStageAtmosphere.luau`

### Verification
- PASS: one helper definition, both calls use it, and no stale helper reference remains.
- PASS: `--!strict`, project AJU guardrails, and delimiter balance.
- BLOCKED: `rojo sourcemap` and `rojo build` cannot access `C:\Users\ASUS\.aftman\auth.toml` (`Access is denied`).
- NOT RUN: Studio Play validation; the Studio bridge failed to initialize and Computer Use did not expose a Studio window.

## [lead] 2026-12-08 - Locomotion feel: default Walk gait, gradual Walk->Sprint ramp, smooth stop, mobile analog speed [REVERTED]
### Goal
Player movement currently defaults to a Jog gait (16 stud/s) with instant WalkSpeed snaps on Shift sprint and on stop, and mobile slow-walk plays the Walk animation at Jog speed (foot sliding). Rework the ALS v4 gait so: default movement is the `[Z]` Walk (8.5 stud/s), holding LeftShift gradually ramps Walk -> Run -> Sprint (22 stud/s), stopping eases back down with the StopPlant brake, and mobile thumbstick deflection maps continuously to walk speed with the sprint tether/pill granting full Sprint.
### Changes
1. `src/shared/survival/DuelConfig.luau`: add `AccelRampStudsPerSec` / `DecelRampStudsPerSec` / `MinAnalogWalkSpeed` to `Locomotion`.
2. `src/shared/RagdollConfig.luau`: expose the new ramp/analog fields on `AlsLocomotion` and lower `StopPlantMinPeakSpeed` 12.2 -> 5.0 so walk-speed stops also play the brake transition.
3. `src/server/survival/DuelCombatService.luau`: `syncHealthyPlayerGaitSpeed` now ramps WalkSpeed toward the target (default Walk, Sprint when sprinting, analog-mapped when mobile steering) instead of snapping; add `AnalogMoveSpeed` fighter state + `AnalogMoveSpeed` DuelAction handler.
4. `src/shared/ActiveRagdollController.luau`: `_stepAlsLocomotionLayer` now defaults to Walk, blends Walk -> Run -> Sprint while sprinting, ramps WalkSpeed smoothly, and maps mobile analog magnitude to walk speed.
5. `src/client/survival/MobileControlsClient.luau` + `SurvivalClientBootstrap.luau`: replace the binary `MobileAnalogWalk` flag with a continuous `MobileAnalogMagnitude` (0..1) pushed to the ALS layer and replicated to the server via `DuelAction("AnalogMoveSpeed", mag)`.
### Files to Touch
- `src/shared/survival/DuelConfig.luau`
- `src/shared/RagdollConfig.luau`
- `src/server/survival/DuelCombatService.luau`
- `src/shared/ActiveRagdollController.luau`
- `src/client/survival/MobileControlsClient.luau`
- `src/client/survival/SurvivalClientBootstrap.luau`

## [claude] 2026-12-08 - Fix `StalkerHound` renders white in Studio (broken RoughnessMap asset) [DONE]
### Goal
Live `F5` check of the re-imported monsters: `ArmoredBehemoth` v5 renders correctly, but every `StalkerHound` renders flat white. Isolated in Studio by rebuilding the SurfaceAppearance map by map: Color, Normal and Metalness are fine, adding RoughnessMap `104344463581161` turns the whole SA white (swapping in the Behemoth roughness renders correctly). The local PNG is valid, so the uploaded asset is bad on Roblox's side.
1. Re-upload `textures_v4_1/StalkerHound_Roughness.png` via `upload_asset.py`.
2. Point `WeaponAssets.luau` + `PbrSurfaceAppearances.model.json` at the new ID.
3. `rojo sourcemap` + `rojo build` + guardrails, then re-verify the Hound in Studio `Play`.

### Files to Touch
- `src/shared/WeaponAssets.luau`
- `src/shared/PbrSurfaceAppearances.model.json`

## [claude] 2026-12-08 - Re-import `StalkerHound` v4.1 + `ArmoredBehemoth` v5 Mech Taurus (take over gemini monster bake) [DONE]
### Goal
User asked to redo the monster import that errored. Root causes found: `export_v4_1_monsters.py` still ran the old `armoredbehemoth_v4_1_model_only.py` instead of the new `armoredbehemoth_mech_taurus_v5.py`, and `clear_scene()` left materials/images/collections from the first monster in `bpy.data` between the two runs.
1. Point the exporter at `stalkerhound_v4_1_model_only.py` + `armoredbehemoth_mech_taurus_v5.py`, purge all datablocks between monsters, validate part names / 1 primitive per mesh / UpperTorso center.
2. Bake + export both `.glb` + 4 PBR maps, inspect previews, upload via Open Cloud, update `WeaponAssets.luau` IDs.
3. `rojo sourcemap` + `rojo build` + guardrails; Studio `F5` check stays with user.

### Files to Touch
- `assets/blender/Monsters/export_v4_1_monsters.py`
- `src/shared/WeaponAssets.luau`
- `src/shared/PbrSurfaceAppearances.model.json` (dedicated `StalkerHound` / `ArmoredBehemoth` SurfaceAppearance)
- `src/server/survival/CloudModelLoader.luau` (stop mapping both monsters to the old `MutantBeast` atlas)

## [gemini] 2026-12-08 - Fix Multi-Material glTF Split & Bake Dedicated `1024x1024` 4-Map PBR Atlases for `StalkerHound` v4.1 (`23` Parts) & `ArmoredBehemoth` v4.1 (`25` Parts) [IN PROGRESS]
### Goal
Fix the broken/missing geometry and mismatched texture on `StalkerHound` v4.1 and `ArmoredBehemoth` v4.1 caused by exporting 11-material procedural Blender meshes directly to `.glb` (which split each limb/torso into up to 10 glTF primitives and caused `MonsterRigBuilder` to drop 9 of 10 primitives while mapping unbaked UVs onto `MutantBeast`):
1. **Cycles UV-Atlas 4-Map `1024x1024` PBR Bake & Single-Material `.glb` Export (`assets/blender/Monsters/export_v4_1_monsters.py`)**:
   - Run `stalkerhound_v4_1_model_only.py` (23 parts) and `armoredbehemoth_v4_1_model_only.py` (25 parts) through the shared-UV-atlas Cycles baker (`RobloxAtlasUV`, `1024x1024` 24-bit RGB `Albedo` with baked emissive, OpenGL `+Y` `Normal`, `Metalness`, `Roughness`), consolidate every object onto 1 unified export material (`Primitives created: 1` per part = exact 23 / 25 `MeshPart`s), and render verification previews.
2. **Open Cloud Upload & 4-Map `SurfaceAppearance` Wiring (`WeaponAssets.luau`, `PbrSurfaceAppearances.model.json`, `CloudModelLoader.luau`, `MonsterRigBuilder.luau`)**:
   - Upload the 2 single-material `.glb` models and 8 24-bit RGB `1024x1024` `Image` maps via Open Cloud, register dedicated `StalkerHound` and `ArmoredBehemoth` `SurfaceAppearance` templates in `PbrSurfaceAppearances.model.json` & `CloudModelLoader.luau` (also restoring `FrontierRifle` & `HeavySniper`), and restore `CloudModelLoader.ApplyPbrToPart` + `DoubleSided = true` in `MonsterRigBuilder.luau` (plus multi-primitive safety guard if any child sub-part ever exists).
3. **Live Studio MCP Playtest & Close-Up Camera Verification on Both Monsters**.

### Files to Touch
- `assets/blender/Monsters/export_v4_1_monsters.py`
- `src/shared/WeaponAssets.luau`
- `src/shared/PbrSurfaceAppearances.model.json`
- `src/server/survival/CloudModelLoader.luau`
- `src/server/survival/MonsterRigBuilder.luau`
- `ASSET_PRODUCTION_LIST.md`

## [gemini] 2026-12-08 - Menu [M] Client-Only SHD Obsidian Void (Opsi B + Wireframe Transition) & 3rd-Person [C] Ear-Comms Pose + Floating Skeleton HUD Hologram [DONE]
### Goal
Isolate Menu `[M]` into a client-only 3D **Opsi B: SHD Obsidian Void** showcase stage with a **wireframe transition** and **Live R15 Avatar Mannequin Clone**, while keeping the real character at its last world position:
1. **Server & Remotes (`SurvivalTypes.luau`, `SurvivalRemotes.luau`, `SurvivalBootstrap.luau`)**:
   - Add `InMenuTerminal = "SurvivalInMenuTerminal"` attribute and `TerminalState` RemoteEvent so the server replicates `[M]` open/close state cleanly and clears it on `CharacterRemoving` / `Died` / `FullRagdoll` / `DownedState`.
2. **3rd-Person `[C]` Ear-Comms Pose (`ActiveRagdollController.luau`)**:
   - When `SurvivalInMenuTerminal == true` in `ActiveWalk`, hold right arm to the right ear/temple earpiece via `ArmIK:SolveGripInTorso` + subtle `Neck` tilt (`AnimationConstraint.Transform`, `0 Motor6D`).
3. **Client-Only Obsidian Void Stage + Wireframe Transition + Live R15 Mannequin (`ShdStageAtmosphere.luau`, `SmoothCameraController.luau`, `LimbHUD.luau`)**:
   - Build enclosed Opsi B SHD Obsidian Void at `(hrp.X, 1450, hrp.Z)` with live R15 mannequin clone, `ForceField` wireframe transition pulse on open/close, `#FF700C` obsidian grid, and camera framing on the stage mannequin.
4. **3rd-Person Floating Skeleton HUD Hologram (`ShdWorldArClient.luau`)**:
   - Render a floating 3D `SurfaceGui` wireframe Skeleton HUD `~2.1` studs in front of characters with `SurvivalInMenuTerminal == true` (skeleton/wireframe only, zero private stats).

### Files to Touch
- `src/shared/survival/SurvivalTypes.luau`
- `src/shared/survival/SurvivalRemotes.luau`
- `src/server/survival/SurvivalBootstrap.luau`
- `src/shared/ActiveRagdollController.luau`
- `src/client/ui/ShdStageAtmosphere.luau`
- `src/client/SmoothCameraController.luau`
- `src/client/LimbHUD.luau`
- `src/client/ui/ShdWorldArClient.luau`

## [gemini] 2026-12-08 - Survival Horror Balancing Batch 2: Scouting Focus Scan `[C]` Salvage Echo, `Unsecured Salvage` Extraction & Gear Clank, 3D `ArtisanWorkbench` & `SalvageCrate`, Hybrid Crafting (UI B+C) & Tactical Gadgets [DONE]
### Goal
Execute Batch 2 of the approved `survival_horror_balancing_spec.md` alongside the user-selected **Hybrid B + C UI Direction** (`Diegetic Field Schematic + Tactile Hold-to-Forge 0.9s & Material Origin Guide`):
1. **Blender 5.2 3D PBR Assets + EEVEE Contact Sheet + Open Cloud Upload (`build_batch2_workbench_salvage.py`, `WeaponAssets.luau`, `CloudModelLoader.luau`, `ASSET_PRODUCTION_LIST.md`)**:
   - Build watertight `ArtisanWorkbench.glb` (welded steel gunsmith & bio-specimen forge bench with bench vise, welding cylinder, tool pegboard, grinder & overhead work-lamp hood) and `SalvageCrate.glb` (padlocked steel-ribbed tactical supply cache) mapped directly to the shared `FrontierFort` `1024x1024` 4-Map PBR atlas (`0` extra texture uploads).
   - Render and inspect EEVEE contact sheet (`preview_batch2_workbench_salvage.png`), upload both `.glb` models via Open Cloud, and register AssetIds in `WeaponAssets.luau` + `CloudModelLoader.luau`.
2. **City Mechanical Salvage, Hybrid Recipes & Extraction Config (`SurvivalTypes.luau`, `BackpackConfig.luau`, `WorkbenchConfig.luau`)**:
   - Register City Mechanical Salvage (`ScrapReceiver_T1`, `TemperedSpring_T1`, `SalvagedPowder_T1`) and Clean-Tear Bio Organs (`VocalSac_T1` plus existing T1/T2 monster organs) with per-material origin scouting/harvest hints.
   - Author Hybrid Crafting recipes: Permanent Weapons (`TacticalHatchet`, `BlockSMG`, `BlockShotgun`, `FrontierRifle`, `HeavySniper`), Reserve Ammo Packs (`Light +12`, `Shell +6`, `Heavy +5`, `AntiMateriel +3`), and Tactical Tools (`ImprovisedSuppressor` `12` quiet shots, `AcidVial`, `DecoyCan`, `FieldMedkit`).
3. **Scouting Salvage Caches, `Unsecured Salvage` Extraction & Sprint Gear Clank (`BackpackService.luau`, `SalvageScoutService.luau`, `MonsterAiService.luau`)**:
   - Separate `Secured Locker Materials` from `Unsecured Expedition Salvage` (`UnsecuredSalvageCount`); auto-bank unsecured salvage upon entering `SafeShelter`, emit `42`-stud `Sprint Gear Clank` acoustic pulses when sprinting outside Shelter with `>= 4` unsecured items, and drop a lootable/recoverable `DroppedSalvageSatchel` when downed or killed outside Shelter.
   - Populate physical 3D `SalvageCrate` caches across enterable Ruko, Kampung 2F houses, Wrecked Pickups/Minibuses, Bridge approaches, and Ring 3 Scorched Shells (`Hold [E] 2.0s` pry + `24`-stud faint metallic noise).
4. **`ArtisanWorkbench` Server Crafting, `ImprovisedSuppressor` & 1-Slot Throwables (`WorkbenchService.luau`, `ThrowableService.luau`, `MonsterComponentService.luau`, `BountyCrimeService.luau`, `SurvivalBootstrap.luau`)**:
   - Spawn 3D `ArtisanWorkbench` inside `SafeShelter` and `SmugglerCamp`, validate & execute all Hybrid Crafting recipes server-authoritatively, intercept `BlockPistol`/`BlockSMG` gunshots when `SuppressorShots > 0` (`90/135 -> 28` studs for `12` shots), and implement `[Q]` / Mobile 1-slot contextual throwables (`DecoyCan` acoustic lure & `AcidVial` corrosive armor tear + `+45%` melee tear softening).
5. **Hybrid B + C `ArtisanWorkbench` UI, Focus Scan `[C]` Salvage Echoes & Extraction/Gadget HUD (`WorkbenchClient.luau`, `WorkbenchBootstrap.client.luau`)**:
   - Build the user-selected Hybrid B + C interface (Split City Mechanical Left + Monster Clean-Tear Right schematic converging on the forged item, clickable origin scouting guides, `0.9s` `Hold-to-Forge` clip-path sweep for permanent weapons vs instant tactile tap for ammo/gadgets, PC & Mobile responsive layout), `[C]` Amber Sonar Salvage Echo pings, and top/bottom Extraction + `[Q]` Throwable + `Suppressor` durability HUD.
6. **Rojo Build + Static AJU Guardrails + Live Studio MCP End-to-End Verification**.

### Files to Touch
- `assets/blender/PropsAndWorld/build_batch2_workbench_salvage.py` (new)
- `src/shared/WeaponAssets.luau`
- `src/server/survival/CloudModelLoader.luau`
- `ASSET_PRODUCTION_LIST.md`
- `src/shared/survival/SurvivalTypes.luau`
- `src/shared/survival/BackpackConfig.luau`
- `src/shared/survival/WorkbenchConfig.luau` (new)
- `src/server/survival/BackpackService.luau`
- `src/server/survival/MonsterComponentService.luau`
- `src/server/survival/MonsterAiService.luau`
- `src/server/survival/BountyCrimeService.luau`
- `src/server/survival/SalvageScoutService.luau` (new)
- `src/server/survival/WorkbenchService.luau` (new)
- `src/server/survival/ThrowableService.luau` (new)
- `src/server/survival/SurvivalBootstrap.luau`
- `src/client/survival/WorkbenchClient.luau` (new)
- `src/client/WorkbenchBootstrap.client.luau` (new)

## [gemini] 2026-12-08 - Mobile Optimization (3-4 GB RAM, 3D Lite HUD, Zero Auto-Downgrade) + Layout B 6-Tab [M] (`5. SQUAD` & `6. SETTINGS` Varian 2) & Co-op Party Anti-Friendly-Fire [DONE]
### Goal
Execute the approved `implementation_plan.md` for 3-4 GB RAM Mobile Optimization (`45-60 FPS`, `< 900 MB` Client RAM, world-space `3D Lite` Waist HUD, manual presets without auto-downgrade), **Layout B** 6-Tab `[M]` Terminal (`5. SQUAD` & `6. SETTINGS` Varian 2), and **4-Player Co-op Party System** (100% Anti-Friendly-Fire + Bullet Raycast Pass-Through + Zero-Highlight `ShdSquadChevron` Billboard):
1. **Wave 1 (Zero-Conflict Foundation, RAM/Audio Diet, CPU/GPU LOD, VFX Pools & Party Modules)**:
   - Manual Performance Preset Engine (`PerformanceConfig.luau`, `PerformanceTierClient.luau`: `Lite` / `Balanced` / `High`, zero auto-downgrade, live audio bus & camera sensitivity multipliers).
   - Client RAM & Startup Diet (`-250 KB` shared Luau heap by relocating `JakartaCityLayout.luau` & `JakartaTerrainGrid.luau` to `src/server/survival/`, clutter `CastShadow = false` in `JakartaCityPopulator.luau`, `384/2048` Opportunistic streaming & `"ShdWorldBillboard"` tags in `SandboxWorldBuilder.luau`, ~22-sound Tiered Lazy Audio Preload + 20-channel spatial emitter pool in `SwordAudioClient.luau`).
   - Per-Frame CPU & Mobile GPU Optimization (3-tier distance/frustum LOD in `MonsterAnimClient.luau`, `0.50s` cached `refreshLegMetrics` in `ProceduralFootIK.luau`, `SetLiteMode` single-plane 3D Lite + `CFrame` epsilon guard in `ShdHoloPlane3D.luau`, `O(1)` tag lookup + `12 Hz` corridor fade + preset stage gating in `ShdStageAtmosphere.luau`, 28-spark `BulkMoveTo` ring pool + 10-slot damage `BillboardGui` pool + prioritized weakpoint highlights in `MonsterFocusClient.luau`, dynamic cube cap in `BloodCubeFx.luau`).
   - Co-op Party Core (`PartyConfig.luau`, `SurvivalRemotes.luau`, `PartyService.luau`, `PartyHudClient.luau`, `RigUtils.luau` party helpers, `DuelClient.luau` lock-on skip, `DownedActionWheelClient.luau` `Rob`/`Execute` ally guard, `SmoothCameraController.luau` user sensitivity scale, `SurvivalClientBootstrap.luau`, `SurvivalHudClient.luau`, `init.client.luau`, `init.server.luau`).
2. **Wave 2 (Shared Combat & 6-Tab `[M]` Terminal Integration once Batch 1 claims clear)**:
   - `ActiveRagdollController.luau` (`Observer` 30 Hz interleaving + `ObserverFootIkMaxDist`), `ShdWaistHudClient.luau` (live `3D Lite` preset binding), `PistolService.luau` & `PistolClient.luau` (party bullet pass-through), `DownedInteractionService.luau` (authoritative `Rob`/`Execute` ally block), and `LimbHUD.luau` (Layout B 6-Tab `5. SQUAD` + `6. SETTINGS` Varian 2).
3. **Rojo Build + Static AJU Guardrails + Live Studio MCP Telemetry + Parallel 2-Axis `code-review`**.

### Files to Touch
- `src/shared/PerformanceConfig.luau` (new)
- `src/client/ui/PerformanceTierClient.luau` (new)
- `src/shared/survival/JakartaCityLayout.luau` (move to server)
- `src/server/survival/JakartaCityLayout.luau` (new)
- `src/server/survival/JakartaCityPopulator.luau`
- `tools/terrain-pipeline/extract_osm_buildings.py`
- `src/server/survival/JakartaTerrainGrid.luau` (new)
- `src/shared/survival/JakartaTerrainData.luau`
- `tools/terrain-pipeline/build_gaea_terrain.py`
- `src/server/survival/SandboxWorldBuilder.luau`
- `src/client/survival/SwordAudioClient.luau`
- `src/client/survival/MonsterAnimClient.luau`
- `src/shared/ProceduralFootIK.luau`
- `src/client/ui/ShdHoloPlane3D.luau`
- `src/client/ui/ShdStageAtmosphere.luau`
- `src/client/survival/MonsterFocusClient.luau`
- `src/client/BloodCubeFx.luau`
- `src/shared/RigUtils.luau`
- `src/shared/survival/PartyConfig.luau` (new)
- `src/shared/survival/SurvivalRemotes.luau`
- `src/server/survival/PartyService.luau` (new)
- `src/server/init.server.luau`
- `src/client/survival/PartyHudClient.luau` (new)
- `src/client/survival/DuelClient.luau`
- `src/client/survival/DownedActionWheelClient.luau`
- `src/client/SmoothCameraController.luau`
- `src/client/survival/SurvivalClientBootstrap.luau`
- `src/client/survival/SurvivalHudClient.luau`
- `src/client/init.client.luau`
- *(Wave 2 after claim release)*: `src/shared/ActiveRagdollController.luau`, `src/client/ui/ShdWaistHudClient.luau`, `src/server/PistolService.luau`, `src/client/PistolClient.luau`, `src/server/survival/DownedInteractionService.luau`, `src/client/LimbHUD.luau`

## [gemini] 2026-12-08 - Survival Horror Balancing Batch 1: 3-Slot Free Loadout, Finite Reserve Ammo, Focus Sway, Limb Trauma Gun Penalty, CQB Guard Grazing, Acoustic Aggro, Blood Scent & Finisher/Med Rework [DONE]
### Goal
Execute Batch 1 of the approved `survival_horror_balancing_spec.md` (`/grill-me` locked spec) across shared configs, server combat/medical/monster/crime services, and 3D Waist/Mobile/Terminal HUDs:
1. **3-Slot Free Loadout & Finite Reserve Ammo Economy (`SurvivalTypes.luau`, `BackpackConfig.luau`, `BackpackService.luau`, `PistolService.luau`, `ShdWeaponStripClient.luau`, `ShdWaistHudClient.luau`, `LimbHUD.luau`)**:
   - Switch active weapon hotbar from 4 slots to **3 Free Slots** (`[1-3]`), starting new survivors with `ScrapCleaverBlade` + `BlockPistol` (`12` rounds in mag, `0` reserve; remaining firearms/blades locked behind `StarterOwned = false` for Batch 2 `ArtisanWorkbench` crafting, with `BackpackService.UnlockWeapon` ready).
   - Enforce authoritative per-type Reserve Ammo caps (`Light = 48`, `Shell = 16`, `Heavy = 15`, `AntiMateriel = 10`), difference-only Reload consumption, reserve-backed `Perfect Dodge Tactical Top-Up`, Safe Shelter `6 Light` emergency floor when total ammo across mag + reserve is `0`, Bandit/PvP Downed `Rob` ammo scavenging, and live `Mag/Reserve` HUD indicators.
2. **Focus Settling Sway, 15-Limb Arm Trauma & Low-Stamina Gun Penalties, Anti-One-Tap & PvP Downed Gate (`WeaponConfig.luau`, `LimbHealthService.luau`, `PistolService.luau`, `PistolClient.luau`)**:
   - Replace `0.0` moving laser spread with movement/sprint bloom that settles over `FocusSettleSec` (`~0.35s`) when still or walking (`[Z]`), plus right-arm trauma sway, low-stamina (`< 30`) tremor, left-arm fracture `2x` recoil & `+45%` reload/pump slowdown, and 2-handed firearm block when either arm is severed.
   - Gate `HeadshotInstantRagdoll` on `BlockPistol` & `BlockSMG` to `Head` HP `<= 0` or `<= 12` studs, and apply the PvP `AgonyCurl` Downed Gate on non-severed ranged player kills.
3. **CQB Melee Reload Cancel & Directional Guard Bullet Grazing (`DuelConfig.luau`, `DuelCombatService.luau`, `MeleeService.luau`, `PistolService.luau`, `PistolClient.luau`)**:
   - Melee strikes landing within `<= 5.5` studs of a gun-wielder cancel active `Reload`/pump and trigger `CqbAimPunchSeq` camera flinch.
   - Blade fighters holding active frontal `DuelGuard` graze incoming `Light` rounds (`32%` damage at `16` Stamina cost + clash sparks).
4. **Acoustic Gunshot Aggro, Blood Scent Tracking, Clean Tear vs Ruined `AcidSac`, Finisher Adrenaline & Shelter Med Cap (`MonsterConfig.luau`, `MonsterAiService.luau`, `MonsterComponentService.luau`, `MedicalConfig.luau`, `MedicalService.luau`, `DownedInteractionService.luau`, `CrimeConfig.luau`, `BountyCrimeService.luau`, `ActiveRagdollController.luau`, `SurvivalBootstrap.luau`)**:
   - Broadcast gunshot noise (`Pistol 90`, `SMG 135`, `Shotgun 210`, `Rifle 215`, `HeavySniper 240` studs) to alert nearby monsters and expand Ring 1 `Watchtower` witness detection by `2.5x`.
   - Double `StalkerHound` aggro detection range (`2.0x`) against actively bleeding targets (`IsBleeding == true` outside Adrenaline suppression); make firearms always detonate & ruin `ElementalSac` drops while melee blades perform `Clean Tear`.
   - Rework Blade/Unarmed Finishers to grant `+8` Vitality, `+45` Stamina, and `10s` `AdrenalineSuppressUntil` (pauses bleed drain & non-crawl leg limp without curing wounds); require `1` real chambered round + full gunshot noise for `Finisher_GunExec`; cap free Safe Shelter medical restock to `2 Bandage / 1 Splint / 0 FieldMedkit`.
5. **Rojo Build + Static AJU Guardrails Verification**.

### Files to Touch
- `src/shared/survival/SurvivalTypes.luau`
- `src/shared/survival/BackpackConfig.luau`
- `src/shared/WeaponConfig.luau`
- `src/shared/survival/DuelConfig.luau`
- `src/shared/survival/MonsterConfig.luau`
- `src/shared/survival/MedicalConfig.luau`
- `src/shared/survival/CrimeConfig.luau`
- `src/shared/ActiveRagdollController.luau`
- `src/server/LimbHealthService.luau`
- `src/server/survival/BackpackService.luau`
- `src/server/PistolService.luau`
- `src/server/survival/DuelCombatService.luau`
- `src/server/survival/MeleeService.luau`
- `src/server/survival/MonsterComponentService.luau`
- `src/server/survival/MonsterAiService.luau`
- `src/server/survival/MedicalService.luau`
- `src/server/survival/DownedInteractionService.luau`
- `src/server/survival/BountyCrimeService.luau`
- `src/server/survival/SurvivalBootstrap.luau`
- `src/client/PistolClient.luau`
- `src/client/ui/ShdWeaponStripClient.luau`
- `src/client/ui/ShdWaistHudClient.luau`
- `src/client/LimbHUD.luau`

## [gemini] 2026-12-08 - Heavy Sniper .50 BMG (Direct 6x SHD Scope) + Clean ADS & Varian 2 Curved-Arc Crosshair Hit Vitals [DONE]
### Goal
Implement the playable `.50 BMG` Heavy Anti-Materiel Sniper (`HeavySniper` / `"APEX .50 BMG"`), Direct 1st-Person 6x SHD Ballistic Scope on ADS, Clean ADS (`0` 3D Waist HUD clutter even while shooting/reloading), and **Varian 2 (Curved Left Arc)** Crosshair-Side Hit Vitals across all firearms:
1. **3D PBR Heavy Sniper Model (`assets/blender/Firearms/build_heavy_sniper.py`, `WeaponAssets.luau`, `CloudModelLoader.luau`)**:
   - Build a watertight `.50 BMG` anti-materiel sniper `.glb` in Blender 5.2 mapped to the existing `Firearms` `1024x1024` 4-Map PBR UV atlas (fluted long barrel, arrowhead `.50` muzzle brake, tactical long-range optic + sunshade, bolt handle, folded twin bipod, `.50 BMG` box magazine, skeletonized cheek-rest stock), inspect EEVEE contact sheet, upload via Open Cloud, and register in `WeaponAssets.luau` + `CloudModelLoader.luau`.
2. **Shared & Server `.50 BMG` Ballistics & Backpack Integration (`WeaponConfig.luau`, `RagdollConfig.luau`, `BackpackConfig.luau`, `PistolService.luau`)**:
   - Bolt-action `.50 BMG` (`MagSize = 5`, `FireRate = 1.25`, `ReloadDuration = 2.65`, `MaxRange = 560`, `BaseDamage = 92`, `HeadshotMultiplier = 2.6`, `TearPower = 85` for 1-shot monster armor shatter and high-caliber limb dismemberment on `0` limb HP, `DirectScope = true`, `ScopeFov = 16.0`), available in `DefaultReserveWeapons` for hotbar swapping via `[M] -> Backpack & Loot`.
3. **Direct 1st-Person 6x SHD Scope, Clean ADS & Varian 2 Curved-Arc Hit Vitals (`ShdUiTheme.luau`, `ShdWaistHudClient.luau`, `SmoothCameraController.luau`, `PistolClient.luau`, `SwordAudioClient.luau`, `MobileControlsClient.luau`)**:
   - Holding `RMB` / tapping Mobile `ADS` with `HeavySniper` transitions directly into the 1st-person 6x SHD Ballistic Scope (`FOV = 16`, local character & weapon faded via `LocalTransparencyModifier`, FOV-scaled mouse sensitivity, `RNG // XXXm` live rangefinder, Weakpoint/Headshot detection, `BOLT` chambering bar, and organic breath sway stabilized via `LeftShift` / contextual Mobile `[STEADY]` button).
   - **Clean ADS**: Completely hide `ShdWaistHudClient` whenever `ShdIsAiming == true` (even while shooting, chambering, or spending stamina).
   - **Varian 2 (Curved Left Arc)**: Render a sleek curved SHD segmented arc on the left of the crosshair (`#FF6A00` Orange / `#F84452` Critical Red + `%` & `HIT`/`BLEED` tag) ONLY when taking a hit / losing HP / critically bleeding while in ADS (`2.6s` hold, then hides cleanly).
4. **Rojo Build + Static AJU Guardrails + Parallel 2-Axis `code-review` + Live Studio Playtest QA**.

### Files to Touch
- `assets/blender/Firearms/build_heavy_sniper.py` (new)
- `src/shared/WeaponAssets.luau`
- `src/shared/WeaponConfig.luau`
- `src/shared/WeaponAnimations.luau`
- `src/shared/RagdollConfig.luau`
- `src/shared/ActiveRagdollController.luau`
- `src/shared/survival/BackpackConfig.luau`
- `src/server/survival/CloudModelLoader.luau`
- `src/server/PistolService.luau`
- `src/client/ui/ShdUiTheme.luau`
- `src/client/ui/ShdWeaponStripClient.luau`
- `src/client/ui/ShdWaistHudClient.luau`
- `src/client/SmoothCameraController.luau`
- `src/client/PistolClient.luau`
- `src/client/survival/SwordAudioClient.luau`
- `src/client/survival/MobileControlsClient.luau`
- `src/client/survival/QuickDodgeClient.luau`
- `ASSET_PRODUCTION_LIST.md`

## [gemini] 2026-12-08 - V3 SHD UI/UX Overhaul: Reactive Compact 3D Waist HUD, Mobile Ide-3, 4-Tab Menu [M] (Armor, Backpack, Stats +/-, Mastery Tree), Progression Backend & All Visual Bug Fixes [DONE]
### Goal
Execute the approved V3 UI/UX & Progression Overhaul (`implementation_plan.md`) plus all 6 audited visual/interaction bug fixes without touching active ALS file claims:
1. **Progression, Leveling, Stat Points, Backpack & Armor Backend**:
   - Expand `MasteryConfig` & `MasteryService` with **Agent Leveling (`AgentLevel`, `AgentXp`, `AgentNextXp`)**, **Stat Point Economy (`3` starter SP + `+2 SP` per Agent Level + `+1 SP` per Mastery Track Level)**, live **`+` / `-` Stat Allocation & Safe-Shelter Respec** across `VIT`, `END`, `STR`, `PRC`, `AGI`, and a **15-Node 3-Tier Connected Mastery Skill Tree** across `Breaker`, `Medic`, `Scout`, `Warden`, `Artisan`.
   - Build `BackpackConfig` & `BackpackService` managing **4 Active Hotbar Weapon Slots**, **Reserve Weapons in Backpack** (adding playable `FrontierRifle` & `TacticalHatchet`), **Real Harvested Monster Loot** from torn components & corpse carves (`MonsterComponentService`), Safe-Shelter loot selling, and **4-Slot Regional Armor Loadout** (`Head`, `Chest`, `Arms`, `Legs`, T1 Starter + craftable T2 Monster Armor) applying real regional mitigation in `LimbHealthService`.
2. **Reactive Compact Varian 3 Combat HUD, Conditional Medical Pills, Persistent `[M]`, Mobile Ide-3 & Top-Right Telemetry**:
   - **Reactive 3D Waist HUD (`ShdWaistHudClient`)**: Auto-reveals immediately whenever Health (`Vitality`/Limb HP) or Stamina updates (or during weapon fire/switch/injury) and smoothly fades out once full & calm; **Medical Pills (`B / S / M`) appear ONLY when wounded/bleeding**, while the **`[M]` button stays persistent**.
   - **PC**: Compact Varian 3 (`248px`, extra-bold fonts, 6-Square Boxy Injury Body Icon, 3 Orange HP Blocks, 4 Horizontal Weapon+Ammo Slots `[1-4]`, `[Q]` Quick-Swap, zero 2D bottom bar).
   - **Mobile (Ide-3)**: 1-row sleek 3D Waist Vitals + Right-Thumb Quick-Swap Weapon Dock above `SCAN/RLD` + Centered Enlarged `[M]` & conditional `B / S / M` touch bar (`56x50px`).
   - **Top-Right SHD Telemetry**: Zone, Gold, Rogue Bounty, Witness `[K]`, and Toasts aligned top-right (100% clear of Roblox Top-Left Unibar).
3. **4-Tab Menu `[M]` (`Armor Loadout`, `Backpack & Loot`, `Agent Stats +/-`, `Mastery Tree`) + Spacious Mobile Responsive Layout**:
   - Diegetic 3D Avatar Limb Triage (`0` glow when healthy, blinking Yellow `Highlight` when damaged, blinking Red `Highlight` when broken/bleeding), Backpack camera transition, and non-cramped Mobile single-topbar layout.
4. **All 6 Visual & Functional Bug Fixes + Rojo Build + Parallel 2-Axis `code-review` + Live Studio Playtest**.

### Files to Touch
- `src/shared/survival/BackpackConfig.luau` (new)
- `src/shared/survival/MasteryConfig.luau`
- `src/shared/survival/SurvivalTypes.luau`
- `src/shared/survival/SurvivalRemotes.luau`
- `src/shared/WeaponConfig.luau`
- `src/shared/survival/MeleeConfig.luau`
- `src/server/survival/BackpackService.luau` (new)
- `src/server/survival/MasteryService.luau`
- `src/server/survival/MonsterComponentService.luau`
- `src/server/survival/BountyCrimeService.luau`
- `src/server/survival/MedicalService.luau`
- `src/server/survival/DuelCombatService.luau`
- `src/server/LimbHealthService.luau`
- `src/server/PistolService.luau`
- `src/server/survival/MeleeService.luau`
- `src/server/survival/SurvivalBootstrap.luau`
- `src/client/ui/ShdUiTheme.luau`
- `src/client/ui/ShdWeaponStripClient.luau`
- `src/client/ui/ShdWaistHudClient.luau`
- `src/client/ui/ShdStageAtmosphere.luau`
- `src/client/ui/SpatialProjector.luau`
- `src/client/ui/ShdWorldArClient.luau`
- `src/client/SmoothCameraController.luau`
- `src/client/LimbHUD.luau`
- `src/client/PistolClient.luau`
- `src/client/init.client.luau`
- `src/client/survival/SurvivalClientBootstrap.luau`
- `src/client/survival/DuelClient.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`
- `src/client/survival/SurvivalHudClient.luau`
- `src/client/survival/VictimFeedbackClient.luau`
- `src/client/survival/MonsterHudClient.luau`

## [gemini] 2026-12-08 - ALS v4 Stationary Idle Stance World-Space Foot Pinning & Multi-Avatar Auto-Grounding [DONE]
### Goal
Fix stationary Idle foot floating (`+0.051..+0.126` studs above floor on tall/custom `HipHeight` avatars) and breathing foot sliding (`0.086..0.103` studs XZ drift per breath cycle) while preserving 100% jitter-free pure-FK running on flat ground:
1. **Stationary Idle World-Space XZ + Heading Foot Lock & Feedback-Free Pelvis Auto-Grounding (`ProceduralFootIK.luau`)**:
   - Add `TerrainLockedHeading` and `SmoothedIdlePlantAlpha` (`idlePlantTarget`) to `StepHealthyTerrainIK` so stationary grounded characters pin both feet to fixed world `(X, Y, Z)` floor coordinates and fixed toe heading (`0.000` stud float, `0.0000` stud XZ drift) across Unarmed, Melee (`ScrapCleaverBlade`), and Firearm (`BlockPistol`/`BlockSMG`/`BlockShotgun`) idle stances while allowing natural pelvis/chest breathing above the pinned feet.
   - Compute exact rotated `FootPart` bottom-sole FK coordinates and feedback-free `idleFloatDrop` (`-max(0, max(lFloatGap, rFloatGap) + slack)`) so tall/custom `HipHeight` avatars automatically lower `LowerTorso` until both soles rest flush on the floor with comfortable athletic knee bend, while fading `SmoothedIdlePlantAlpha -> 0` immediately on movement/turn-in-place so flat-ground Walk/Jog/Sprint remains 100% pure 60fps FK.
2. **ALS Idle Plant Gating (`ActiveRagdollController.luau`)**:
   - Compute `idlePlantTarget` in `_stepAlsPostWeaponPass` (active when grounded, not steering, low planar speed, not in `ALS_TurnInPlace` / `ALS_JumpStart` / active `ALS_StopPlant` slide, and not rapidly spinning root yaw in unarmed Shift-Lock) and pass it into `StepHealthyTerrainIK`.
3. **Live Studio MCP Red -> Green Verification & Code Review**.

### Files to Touch
- `src/shared/ProceduralFootIK.luau`
- `src/shared/ActiveRagdollController.luau`

## [gemini] 2026-12-08 - ALS v4 Post-Action Transitions, Camera/Movement Rotation Unlock & Multi-Scale Avatar Anti-Jitter [DONE]
### Goal
Fix the 3 playtest regressions on the Full Hybrid ALS v4 Locomotion System per approved `implementation_plan.md`:
1. **Live Multi-Scale R15 Calibration & Anti-Jitter Terrain Foot IK (`ProceduralFootIK.luau`)**:
   - Recompute live R15 attachment bone vectors (`HipAttach1 -> KneeAttach0`, `KneeAttach1 -> AnkleAttach0`), `ThighLength`, `ShinLength`, `SoleOffset`, and `LegScale` per frame so delayed `HumanoidDescription` scaling, `Character:ScaleTo()`, and custom avatar packages (Woman, Boy, Rthro, Blocky, `0.70x-1.35x`) solve with exact 3D attachment offsets and zero knee-inward pops.
   - Self-calibrate `SmoothedFkStanceReachY`, replace the discontinuous `0/1` `uphillClipDemand` switch with a smooth continuous ramp, enforce a flat-ground deadzone (`terrainDemand = 0` on level floors), and clear all terrain lock state in `ProceduralFootIK:Reset()`.
2. **Rotation Unlock, Shift-Lock 4-Way Strafe & Upper-Body Medical Walk Layering (`ActiveRagdollController.luau`, `PistolClient.luau`)**:
   - Fix permanent `IsCatchStepping` / `AutoRotate = false` latch after `TriggerMicroStaggerStep` hits in `ActiveWalk` and `fromStumble` recovery, add Roblox Shift-Lock detection into `lookingMode` (+ Shift-Lock Sprint `RotationType` override), and smoothly drive `Velocity-Direction` root yaw toward camera-relative `MoveDirection`.
   - Split `_hasLowerBodyWorldOverride()` so upper-body medical actions (`Med_ApplyBandage`, `Med_UseMedkit`, `Limb_ReattachSelf`) keep ALS leg locomotion and limp/stumble leg stepping active during slow-walk, reorder `_stepProceduralWorldActions` before `_stepAlsLocomotionLayer`, reset procedural transforms + `FootIK` on world/crawl/limp/recovery exit, and scale ALS stride speed + bob offsets by live avatar scale.
3. **Post-Revive `ActiveWalk` & Leg Brace (`DownedInteractionService.luau`)**:
   - Brace revived legs up to at least `65%` of `LimbMaxHealth` (`LimbConfig.InjuredThresholdRatio + 0.05`, above `60%` limp threshold) and unconditionally transition revived victims into `ActiveWalk`.
4. **Live Studio MCP Red -> Green Telemetry & Parallel 2-Axis `code-review` (`Standards` + `Spec`)**.

### Files to Touch
- `src/shared/ProceduralFootIK.luau`
- `src/shared/ActiveRagdollController.luau`
- `src/client/PistolClient.luau`
- `src/server/survival/DownedInteractionService.luau`

## [gemini] 2026-12-08 - Milestone 2 (`Batch 2C`): Pos Outlaw `SmugglerCamp` Ciliwung, Vegetasi Hutan Kota & Reruntuhan Hangus `Ring 3` (`1024x1024` 4-Map PBR) [DONE]
### Goal
Execute Batch 2C (final batch of Milestone 2 `implementation_plan.md`) to bring the secret East Ciliwung `SmugglerCamp` terrace `(2192.0, -12.0, 576.0)` to life, wrap South Jakarta streets & parks in overgrown tropical banyan trees and banana/fern underbrush, and line the `Ring 3` South Breach volcanic foothills (`Z = -1000 .. -1840`) with scorched concrete building skeletons:
1. **`JakartaFoliageAndCamp` `1024x1024` 4-Map PBR Family (`tools/pbr-pipeline/build_all_pbr_1k.py`, `upload_pbr_maps.py`, `manifest_pbr_1k.json`, `src/shared/PbrSurfaceAppearances.model.json`)**:
   - Bake `1024x1024` Albedo, Normal (OpenGL `+Y`), Metalness, and Roughness maps for mossy tropical banyan bark, veined banyan/banana foliage leaves, weathered olive/blue smuggler tarp fabric, stenciled contraband timber crates, fire-blackened rusted oil-drum steel with glowing ember slots, outlaw wanted posters/zinc board, and charred volcanic concrete with thin glowing ember fissures; upload 4 direct `Image` assets via Open Cloud.
2. **7 Watertight 3D `.glb` Models in Blender 5.2 + EEVEE 1K PBR Contact Sheet + Open Cloud Upload (`assets/blender/JakartaWorld/build_jakarta_batch2c_assets.py`)**:
   - `SmugglerTarpCanopy` (`2-3` open-sided bamboo/pipe tarp shelters on the `SmugglerCamp` terrace).
   - `ContrabandCrateStack` (`6-8` waist/chest-high wooden & ammo crate cover clusters at `SmugglerCamp` & suspension bridge landing).
   - `BurningOilDrum` (`4-5` rusted fire-pit oil drums with ember slots + warm orange `PointLight`, `0` heavy particle emitters).
   - `OutlawBountyBoard` (`1` landmark timber/corrugated-zinc Wanted Bounty board at `SmugglerCamp`).
   - `TropicalBanyanTree` (`~110-150` large Jaksel banyan/trembesi street & park trees with aerial roots; `CanCollide = true` strictly on lower trunk cylinder).
   - `TropicalUnderbrushCluster` (`~140-180` wild banana/fern/vine clusters along ruined walls & road shoulders; `CanCollide = false`).
   - `Ring3ScorchedShell` (`~16-22` charred volcanic concrete building skeletons along `Z = -1000 .. -1840` South Breach foothills).
3. **Layout Generator, Foliage & `SmugglerCamp` Placement + Analytical Colliders (`tools/terrain-pipeline/extract_osm_buildings.py`, `JakartaCityLayout.luau`, `WeaponAssets.luau`, `CloudModelLoader.luau`, `JakartaCityPopulator.luau`)**:
   - Place all Batch 2C structures with 9-point road/water/zone exclusion assertions, wire `PointLight` on `BurningOilDrum`, suppress indoor 3D grass blades inside enterable Ruko/Kampung floors via non-destructive `Terrain:ReplaceMaterial(Grass -> Ground)`, and keep `TropicalUnderbrushCluster` `CanCollide = false`.
4. **Live Studio MCP Playtest, `SceneAnalysisService`, Parallel 2-Axis `code-review` (`Standards` + `Spec`) & `save_place`**.

### Files to Touch
- `tools/pbr-pipeline/build_all_pbr_1k.py`
- `tools/pbr-pipeline/upload_pbr_maps.py`
- `tools/pbr-pipeline/manifest_pbr_1k.json`
- `assets/blender/JakartaWorld/build_jakarta_batch2c_assets.py` (new)
- `tools/terrain-pipeline/extract_osm_buildings.py`
- `src/shared/WeaponAssets.luau`
- `src/shared/PbrSurfaceAppearances.model.json`
- `src/shared/survival/JakartaCityLayout.luau`
- `src/server/survival/CloudModelLoader.luau`
- `src/server/survival/JakartaCityPopulator.luau`
- `ASSET_PRODUCTION_LIST.md`
- `docs/HANDOFF.md`

## [gemini] 2026-12-07 - Milestone 2 (`Batch 2B`): Ruko Raya Pasar Minggu, Permukiman Kampung Pejaten/Condet & Gang Portals (`1024x1024` 4-Map PBR) [DONE]
### Goal
Execute Batch 2B of the approved Milestone 2 `implementation_plan.md` to populate the `474` collector & kampung streets across South Jakarta (`Ring 1` & `Ring 2: Outer Villages` Pejaten, Tanjung Barat, Pasar Minggu, and Condet) with enterable CQB Ruko shophouses, breached Kampung houses, merged low-draw-call row/cluster blocks, and iconic black-yellow Gang Portals:
1. **`JakartaKampungRuko` `1024x1024` 4-Map PBR Family (`tools/pbr-pipeline/build_all_pbr_1k.py`, `upload_pbr_maps.py`, `manifest_pbr_1k.json`, `src/shared/PbrSurfaceAppearances.model.json`)**:
   - Bake `1024x1024` Albedo, Normal (OpenGL `+Y`), Metalness, and Roughness maps for damp mossy Jaksel plaster, exposed terracotta red brick, rusted horizontal-ribbed rolling doors, weathered scalloped clay `genteng` roof tiles, corrugated `seng` zinc awnings, aged timber frames, and black-yellow hazard portal steel; upload 4 direct `Image` assets via Open Cloud.
2. **5 Watertight 3D `.glb` Models in Blender 5.2 + EEVEE 1K PBR Contact Sheet + Open Cloud Upload (`assets/blender/JakartaWorld/build_jakarta_batch2b_assets.py`)**:
   - `RukoRollingDoor_Enterable` (2-story shophouse with half-busted rolling-door front entrance + rear escape doorway + `>= 13.5`-stud interior ceiling headroom + `-6.5`-stud hillside plinth).
   - `RukoRowBlock_Closed` (merged 3-ruko commercial street block with varied zinc canopies & heights in 1 `MeshPart`).
   - `KampungHouse_Breached` (enterable 1-2 story Jaksel house with peeling plaster/brick, clay-tile roof, `>= 13.2`-stud ceiling headroom, front/rear doorways + breached side wall for Quick Dodge CQB).
   - `KampungClusterBlock` (merged 3-house residential block for ultra-low draw-call village density).
   - `JakartaKampungPortal` (bent-open black-yellow steel neighborhood portal `>= 14.5`-stud vertical & `22`-stud horizontal passage + octagonal precast concrete PLN utility pole).
3. **OSM Batch 2B Lot Promotion, Gang Portal Solver & Oriented-2D Footprint Verifier (`tools/terrain-pipeline/extract_osm_buildings.py`, `src/shared/survival/JakartaCityLayout.luau`)**:
   - Promote the OSM residential & commercial polygons into non-overlapping `RukoRollingDoor_Enterable`, `RukoRowBlock_Closed`, `KampungHouse_Breached`, `KampungClusterBlock`, and `JakartaKampungPortal` entries with 9-point oriented-2D road/water/zone exclusion assertions and unburied interior floor anchoring (`Pos.Y = max_y - 0.2`).
4. **Enterable CQB Analytical Box Colliders & District Streaming (`WeaponAssets.luau`, `CloudModelLoader.luau`, `JakartaCityPopulator.luau`)**:
   - Build doorway-framed analytical `Part` wall/floor/ceiling colliders (`CanCollide = true, Transparency = 1` once visual mounts) paired with `CanCollide = false, CanQuery = true` 1K PBR `MeshPart`s so R15 Active Ragdoll & 3rd-person cameras enter/exit every breached Ruko and Kampung house cleanly.
5. **Live Studio MCP Playtest, `SceneAnalysisService`, Parallel 2-Axis `code-review` (`Standards` + `Spec`) & `save_place`**.

### Files to Touch
- `tools/pbr-pipeline/build_all_pbr_1k.py`
- `tools/pbr-pipeline/upload_pbr_maps.py`
- `tools/pbr-pipeline/manifest_pbr_1k.json`
- `assets/blender/JakartaWorld/build_jakarta_batch2b_assets.py` (new)
- `tools/terrain-pipeline/extract_osm_buildings.py`
- `src/shared/WeaponAssets.luau`
- `src/shared/PbrSurfaceAppearances.model.json`
- `src/shared/survival/JakartaCityLayout.luau`
- `src/server/survival/CloudModelLoader.luau`
- `src/server/survival/JakartaCityPopulator.luau`
- `ASSET_PRODUCTION_LIST.md`
- `docs/HANDOFF.md`

## [gemini] 2026-12-07 - Milestone 2 (`Batch 2A`): South Jakarta OSM City Layout, Ciliwung 3D Bridges, TB Simatupang High-Rises & Arterial Street Cover (`1024x1024` 4-Map PBR) [DONE]
### Goal
Execute Batch 2A of the approved Milestone 2 `implementation_plan.md` to populate the `8,192 x 8,192`-stud (`2.3 km x 2.3 km`) South Jakarta & Ciliwung map with real-world OpenStreetMap building footprints, 3D Ciliwung bridges, TB Simatupang office towers with walk-under lobbies, highway gantries, and tactical street cover:
1. **OSM Building Footprint Extractor, Ciliwung Bridge Solver & Exclusion Verifier (`tools/terrain-pipeline/extract_osm_buildings.py`, `src/shared/survival/JakartaCityLayout.luau`)**:
   - Query Overpass OSM `way["building"]` polygons inside the South Jakarta bbox (`Lat -6.3084..-6.2876, Lon 106.8391..106.8599`, cached to `osm_jaksel_buildings.json`).
   - Solve exact span, elevation, and yaw for **3 Ciliwung 3D Bridges** (`2x CiliwungHighwayBridge` at Tanjung Barat / Lenteng Agung crossings + `1x CondetSuspensionFootbridge` connecting to `SmugglerCamp` `(2192, -12, 576)`).
   - Smart-filter and cluster OSM buildings & arterial street cover (`SimatupangGlassTower`, `SimatupangMidOffice`, `JakartaHighwaySignGantry`, `WreckedTacticalPickup`, `WreckedJakartaMinibus`, `JakartaJerseyBarrier`, plus pre-tagged slots ready for Batch 2B/2C), asserting `0` collisions with roadbeds, Ciliwung water, `SafeShelter`, `ConvoyDropOffBoard`s, and `MonsterConfig.SpawnPoints`.
2. **2 New `1024x1024` 4-Map PBR Families (`JakartaHighrise` & `JakartaInfrastructure` = 8 Maps) (`tools/pbr-pipeline/build_all_pbr_1k.py`, `upload_pbr_maps.py`, `manifest_pbr_1k.json`)**:
   - Bake `1024x1024` Albedo, Normal (OpenGL `+Y`), Metalness, and Roughness maps for mossy brutalist concrete, cracked highrise glass, lobby granite, bridge asphalt, rusted green JORR highway signage, and burned-out Jakarta vehicle metal/rubber; upload via Open Cloud.
3. **8 Watertight 3D Models via Forma / Blender 5.2 + EEVEE Contact Sheets + Open Cloud Upload (`assets/blender/JakartaWorld/build_jakarta_batch2a_assets.py`)**:
   - Build, visually inspect multi-angle EEVEE contact sheets (`preview_batch2a_structures.png`, `preview_batch2a_street.png`), and upload `CiliwungHighwayBridge`, `CondetSuspensionFootbridge`, `SimatupangGlassTower` (10-story facade + open `16`-stud walk-under pillared drop-off lobby), `SimatupangMidOffice` (5-story brutalist office + open ground canopy), `JakartaHighwaySignGantry`, `WreckedTacticalPickup`, `WreckedJakartaMinibus`, and `JakartaJerseyBarrier`.
4. **`512 x 512`-Stud District Streaming Populator & Analytical Box Colliders (`WeaponAssets.luau`, `PbrSurfaceAppearances.model.json`, `CloudModelLoader.luau`, `JakartaCityPopulator.luau`, `SandboxWorldBuilder.luau`)**:
   - Group structures into `512 x 512`-stud District `Model` chunks under `Workspace.FrontierWorld.CityDistricts` with `task.wait()` chunked startup, full 4-map PBR application (`0 SmoothPlastic`), and crisp analytical `Part` colliders (`CanCollide = true, Transparency = 1`) for bridge decks/parapets, walk-under tower lobbies, and tactical vehicle/barrier cover.
5. **Verification & Parallel 2-Axis `code-review` (`Standards` + `Spec`)**.

### Files to Touch
- `tools/terrain-pipeline/extract_osm_buildings.py` (new)
- `tools/pbr-pipeline/build_all_pbr_1k.py`
- `tools/pbr-pipeline/upload_pbr_maps.py`
- `tools/pbr-pipeline/manifest_pbr_1k.json`
- `assets/blender/JakartaWorld/build_jakarta_batch2a_assets.py` (new)
- `src/shared/WeaponAssets.luau`
- `src/shared/PbrSurfaceAppearances.model.json`
- `src/shared/survival/JakartaCityLayout.luau` (new)
- `src/server/survival/CloudModelLoader.luau`
- `src/server/survival/JakartaCityPopulator.luau` (new)
- `src/server/survival/SandboxWorldBuilder.luau`
- `ASSET_PRODUCTION_LIST.md`
- `docs/HANDOFF.md`

## [gemini] 2026-12-07 - Auto-Landscape Mobile Screen Orientation Lock (`LandscapeSensor`) [DONE]
### Goal
Force automatic Landscape orientation (`Enum.ScreenOrientation.LandscapeSensor`) immediately when any iOS/Android mobile or tablet user joins the experience, with zero file-claim conflict against active ALS locomotion work:
1. **Rojo DataModel `StarterGui` Property (`default.project.json`)**: Set `StarterGui.ScreenOrientation = "LandscapeSensor"` so Roblox mobile clients enter Landscape right from the join/loading screen and fresh `.rbxl` builds always preserve it.
2. **Runtime Client Orientation Guard (`src/client/MobileLandscapeLock.client.luau`)**: Standalone `--!strict` `LocalScript` in `StarterPlayerScripts.Client` enforcing `PlayerGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor` on join and snapping back if anything attempts to switch to `Portrait` or `Sensor`.
3. **Studio `Edit` DataModel Sync, `rojo build` Verification & `save_place`**.

### Files to Touch
- `default.project.json`
- `src/client/MobileLandscapeLock.client.luau` (new)

## [gemini] 2026-12-07 - Full Hybrid ALS v4 Locomotion System (13 Blender 5.2 60fps Clips + Dual-Mode Rotation + Smart-Shift/PUBG Mobile Sprint + Terrain Foot IK) [DONE]
### Goal
Implement the approved `implementation_plan.md` specification for the Full Hybrid ALS v4 Locomotion System across all Players and Humanoid NPCs (`Bandit Duelists` & `Wander NPC`):
1. **Blender 5.2 Real-R15 60fps ALS Clip Pack & Deterministic FK Verifier (`build_r15_batch4_als.py`, `verify_batch4_als_clips.py`)**:
   - Author 13 grounded & airborne 60fps R15 clips (`ALS_Idle` `Idle`, `ALS_Walk_Fwd`, `ALS_Run_Fwd`, `ALS_Run_Bwd`, `ALS_Strafe_L`, `ALS_Strafe_R`, `ALS_Sprint_Fwd`, `ALS_TurnInPlace_L90`, `ALS_TurnInPlace_R90`, `ALS_StopPlant`, `ALS_JumpStart`, `ALS_FallLoop`, `ALS_Land` `Movement`), visually inspect 2 EEVEE contact sheets (`preview_b4_als_locomotion.png`, `preview_b4_als_transitions.png`), and pass `13/13` deterministic FK floor/loop-seam/knee checks.
2. **Open Cloud Batch Upload & Registry (`batch_upload_anims.py`, `manifest_animations.json`, `WeaponAnimations.luau`)**:
   - Upload 13 `.rbxmx` tracks via Open Cloud Assets v1 and generate `WeaponAnimations.GetAlsClip(key)` (`83` unique clips / `122` Open Cloud tracks).
3. **Authoritative Server 3-Gait & Sprint Stamina Drain (`SurvivalTypes.luau`, `DuelConfig.luau`, `RagdollConfig.luau`, `DuelCombatService.luau`, `NpcWanderService.luau`)**:
   - Handle `"SprintState"` & `"WalkToggle"` on `DuelAction` with `11.0/s` server Stamina drain (`22.0` stud/s Sprint, `16.0` Jog, `8.5` Walk, clean auto-stop at `2.0` floor without self-ShieldBreak) and migrate `NpcWanderService` off legacy stock walk tracks onto ALS.
4. **ALS v4 Hybrid Graph, Treatment A Full Override & Healthy Terrain Foot Locking IK (`ProceduralFootIK.luau`, `ActiveRagdollController.luau`)**:
   - Suppress stock `Character.Animate` permanently (Treatment A), drive 4-Way ALS Blendspace + Hip Orientation Warping (`+-36 deg`), Dual-Mode `Velocity-Direction` / `Looking-Direction` root yaw controller, Idle Aim-Offset (`<= 68 deg`) -> `TurnInPlace_L90/R90`, Acceleration/Velocity Leaning + `ALS_StopPlant`, Airborne `JumpStart -> FallLoop -> Land`, and `StepHealthyTerrainIK` (`< 55`-stud LOD slope pelvis drop + stance-foot XZ world plant lock).
5. **PC Smart-Shift & Mobile PUBG Drag-Up Thumbstick Sprint (`QuickDodgeClient.luau`, `MobileControlsClient.luau`, `SurvivalClientBootstrap.luau`, `PistolClient.luau`, `init.client.luau`, `ASSET_PRODUCTION_LIST.md`, `docs/HANDOFF.md`)**:
   - PC Smart `LeftShift` (`< 0.18s` Tap = Quick Dodge, `>= 0.18s` Hold = Sprint) + `[Z]` Walk toggle; Mobile PUBG 3-zone Left-Thumbstick Drag-Up Sprint (`^ SPRINT` SHD tether + comfort hysteresis) + universal Unarmed/Armed `DODGE` button; smooth ALS root yaw handover with `PistolClient`.
6. **Live Studio MCP Telemetry & Parallel 2-Axis `code-review` (`Standards` + `Spec`)**.

### Files to Touch
- `assets/blender/R15CombatRig/build_r15_batch4_als.py` (new)
- `assets/blender/R15CombatRig/verify_batch4_als_clips.py` (new)
- `assets/blender/R15CombatRig/manifest_animations.json`
- `tools/roblox-asset-uploader/batch_upload_anims.py`
- `src/shared/WeaponAnimations.luau`
- `src/shared/survival/SurvivalTypes.luau`
- `src/shared/survival/DuelConfig.luau`
- `src/shared/RagdollConfig.luau`
- `src/server/survival/DuelCombatService.luau`
- `src/server/NpcWanderService.luau`
- `src/shared/ProceduralFootIK.luau`
- `src/shared/ActiveRagdollController.luau`
- `src/client/survival/QuickDodgeClient.luau`
- `src/client/survival/MobileControlsClient.luau`
- `src/client/survival/SurvivalClientBootstrap.luau`
- `src/client/survival/DuelClient.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`
- `src/client/PistolClient.luau`
- `src/client/init.client.luau`
- `ASSET_PRODUCTION_LIST.md`
- `docs/HANDOFF.md`

## [gemini] 2026-12-07 - Fix Watertight Thin-Shell Voxel Steep Cliffs (`0` Honeycomb Cliff Holes on Volcano Caldera & Ciliwung Canyon) [DONE]
### Goal
Fix the honeycomb/waffle holes ("bolong bolong") on near-vertical volcano caldera and gorge cliffs caused by fixed 4-voxel (`topVy - 3`) thin-shell columns leaving vertical `Air` gaps whenever 8-connected neighbor `topVy` drops by more than 3 voxels (`> 12` studs per 4-stud column):
1. **130-Row Halo Band Packing & Watertight Verification (`tools/terrain-pipeline/pack_voxel_chunks.py`)**:
   - Pack each of the 16 bands with 1 North halo row (`max(z0 - 1, 0)`) + 128 active rows (`z0 .. z1 - 1`) + 1 South halo row (`min(z1, 2047)`) (`130 x 2048` uint16 = `532,480` bytes/band) so band boundaries have exact 8-connected neighbor heights.
   - Assert mathematically across all `2048 x 2048` columns that `vertical_cliff_air_gaps == 0` for every 8-connected neighbor pair.
2. **Adaptive `3x3` Watertight Cliff Skirt in Voxel Writer (`tools/terrain-pipeline/studio_write_voxels.luau`)**:
   - Decode the `130 x 2048` band buffer, precompute `topVy` across all `130 x 2048` columns, and compute `bottomVy = min9NeighborTopVy - 3` in both the `64x64` sub-chunk `minVy` bounds pass and the `occ = 1.0` fill loop so flat terrain stays 4 voxels thin while steep/vertical cliffs fill continuously down below their lowest neighbor with `0` sub-chunk or band seam truncation.
3. **Re-Bake All 16 Watertight Voxel Bands in Studio `Edit` Mode, Live Playtest Close-Up Screenshot on the Inner Caldera Cliff & `save_place`**.

### Files to Touch
- `tools/terrain-pipeline/pack_voxel_chunks.py`
- `tools/terrain-pipeline/studio_write_voxels.luau`
- `docs/HANDOFF.md`

## [gemini] 2026-12-07 - Purge Remaining Heavy Hit SFX on `BlockSMG` & `BlockPistol` Across All Targets [DONE]
### Goal
Eliminate all 4 remaining heavy hit SFX pathways firing during `BlockSMG` and `BlockPistol` combat while keeping `BlockShotgun` explosive and `MeleeBlade` visceral:
1. **Single-Transient Light Tactical Bullet Impact Assets (`SoundAssets.luau`)**: Registered 9 verified short (`0.30-0.86s`), single-transient tactical cloth/jacket/surface bullet impacts (`BulletClothTapA = 9113534712`, `BulletClothTapB = 9113534372`, `BulletClothTapC = 9113534325`, `BulletVestCoat = 9119313397`, `BulletDirtCrispA = 74179101862675`, `BulletDirtCrispB = 72423161893546`, `BulletWoodSnap = 9120962232`, `BulletMetalPingA = 7842407284`, `BulletMetalPingB = 7842407959`), removing all 4 multi-hit `1.75-10s` `Assembly Zero` burst sheets (`BulletHitFabricDry`, `BulletHitRockSharp`, `BulletHitWoodSharp`, `BulletHitMetalSharp`, `126/126` preloaded `IsLoaded = true`).
2. **Exact-Duration `sound:Stop()` & Pure Light Dry SMG/Pistol Impacts (`SwordAudioClient.luau`)**:
   - Added deterministic `task.delay(lifetime, sound:Stop)` in `playOneShotOnBus` when `maxDurationSec ~= nil` so `Debris:AddItem` GC lag never overruns short transients (`activeAt220ms = 0`).
   - Removed all heavy wet blood/gore slams (`BulletHitFleshA/B/C`) and boxing glove punches (`HitTorsoRibcage`, `HitTorsoGutA`) from `BlockSMG` and `BlockPistol` (`Torso`, `Limb`, `Head`, and `PlayLocalVictimHit`), replacing them with crisp `25-50ms` light dry cloth/kevlar punctures (`weightedLoud = 26..75` vs `Shotgun = 582`); reserved heavy flesh/concussion layers strictly for `BlockShotgun`.
   - Replaced heavy `"CU Deep Thunking"` rock & wood-break surface impacts on `BlockSMG`/`BlockPistol` with crisp single-shot `BulletDirtCrispA/B`, `BulletWoodSnap`, and `BulletMetalPingA/B`, and made `PlayMonsterBodyHit` / `PlayMonsterDeflect` weapon-aware (`weightedLoud = 32..55` vs `Shotgun = 464`).
3. **Suppress `PlayLimbFracture` Bone-Crunch Explosions on Light Firearm Hits (`SurvivalAudioWatcherClient.luau`)**: Tracked `BulletHit` timestamps per character for `BlockSMG`/`BlockPistol` and deferred `LimbStateSync` fracture check by `0.035s` (`smgOnlyFractureCount = 0` vs `shotgunFractureDetected = true`).
4. **Monster Ballistic `weaponId` Forwarding (`PistolService.luau`, `MonsterComponentService.luau`, `MonsterFocusClient.luau`, `SFX_PRODUCTION_LIST.md`)**: Forwarded optional `weaponId` through `MonsterComponentService.ApplyHit` -> `"HitFeedback"` -> `MonsterFocusClient`.

### Files to Touch
- `src/shared/SoundAssets.luau`
- `src/client/survival/SwordAudioClient.luau`
- `src/client/survival/SurvivalAudioWatcherClient.luau`
- `src/server/PistolService.luau`
- `src/server/survival/MonsterComponentService.luau`
- `src/client/survival/MonsterFocusClient.luau`
- `SFX_PRODUCTION_LIST.md`

## [gemini] 2026-12-07 - Procedural Weapon Locomotion Bobbing, Tactical Jog + Auto-Snap Aim & Melee Weight Sway (`Firearms + Melee`) [DONE]
### Goal
Implement the approved `implementation_plan.md` specification for phase-locked procedural weapon locomotion bobbing across all Firearms (`BlockPistol`, `BlockSMG`, `BlockShotgun`) and Melee (`CleaverMesh`), preserving `0.000`-stud Dual-Arm 6-DOF IK grips, clean 3rd-person camera/reticle accuracy, and strict AJU guardrails:
1. **Per-Weapon Class Weight & Locomotion Bob Profiles (`RagdollConfig.luau`)**:
   - Add `WeaponClassBobProfile` and `WeaponLocomotionBobConfig` (`Pistol` light/agile `~0.06s` snap, `SMG` compact tactical `~0.08s` snap, `Shotgun` heavy/deliberate `~0.11s` snap, `Melee` momentum lag + `DuelFootworkScale = 0.35`).
2. **Real R15 Hip-Coupled Stride Phase, Tactical Low-Ready Jog & 6-DOF Dual-Arm IK Figure-8 Bob (`ActiveRagdollController.luau`)**:
   - Extract live leg-swing phase (`rightHipPitch - leftHipPitch`) from R15 `RunAnim` `Transform` (with smooth planar-speed quadrature fallback) + rotational turn/pitch inertia filter.
   - Modulate `Firearm IdleAim` track weight during non-ADS running (`1.0 -> ~0.15`) so `LowerTorso` (`Root`) regains native R15 running pelvis bounce & hip twist.
   - Blend `desiredHandleInTorso` + `Waist` into a 2-handed Tactical Low-Ready Jog with Figure-8 Stride Bob, forward acceleration lean, and turn banking when running outside RMB ADS / LMB trigger linger (`0.65s`), snapping back to crosshair aim on LMB/RMB (`0.000`-stud Dual-Arm IK preserved).
   - Add Melee Layer-1 stance locomotion overlay (`100%` Free-Flow / `35%` Duel Lock-On footwork micro-bob + blade turn inertia) inside `_stepWeaponAim(dt)` whenever no Layer-2/3 combat clip is active (keeping `_stepActiveWalkMotion` early-return 100% compliant with `AGENTS.md`).
3. **Client ADS, Trigger & Multiplayer Remote Shot Signals (`PistolClient.luau`, `init.client.luau`)**:
   - Wire `OnAdsChanged`, `OnTriggerChanged`, and `OnRemoteWeaponFired` cleanly without altering camera smoothing or reticle bullet raycasts.
4. **Live Studio MCP Telemetry & Parallel 2-Axis `code-review`**.

### Files to Touch
- `src/shared/RagdollConfig.luau`
- `src/shared/ActiveRagdollController.luau`
- `src/client/PistolClient.luau`
- `src/client/init.client.luau`

## [gemini] 2026-12-07 - Overhaul Geologi Terrain `2.3 km`: Deep Ciliwung River Gorge (`0%` Water Blob) & Towering `Ring 3` Breached Stratovolcano (`+285..+330` Studs) [DONE]
### Goal
Execute the approved `implementation_plan.md` geological terrain overhaul fixing the raised water-blob bug (`86,387` riverbank pixels previously below `WaterLevel`) and flat `Ring 3` volcano (`~2.1 deg` eroded bump):
1. **Natural Volcanic River Diversion & `-80 .. +380` Stud Stratovolcano Pre-Gaea Sculpt (`tools/terrain-pipeline/fetch_jakarta_dem_osm.py`)**:
   - Expand `HEIGHT_MAX_STUDS` from `180.0` to `380.0` (`HEIGHT_SPAN_STUDS = 460.0`, fitting natively inside 11-bit `q_h` `0..2047` @ `0.25` stud).
   - Geologically divert OpenStreetMap Sungai Ciliwung polylines smoothly around the **Eastern Foothill Gorge** (`r >= 1,460` studs East of Volcano Center `(-220, -2620)`), keeping the volcanic cone & inner magma caldera `100%` dry while preserving continuous South-to-North river flow.
   - Pre-sculpt the towering Breached Stratovolcano (`+315` stud jagged rim, deep `-16` stud caldera, South Breach pass) and deep Ciliwung gorge for Gaea Build Swarm `2.3.1.0` (`Erosion2` + `Slope`) hydraulic gully carving.
2. **Post-Gaea Stratovolcano Peak Restoration, Deep Gorge Incision & Hydrostatic Zero-Blob Guarantee (`tools/terrain-pipeline/build_gaea_terrain.py`, `JakartaTerrainData.luau`)**:
   - Clear stale `gaea_out` cache and re-run `Gaea.Swarm.exe` headlessly on the new volcano + diverted gorge DEM.
   - Fuse Gaea's high-frequency eroded radial volcanic gullies & wear ridges onto the full-height **Breached Stratovolcano** (`summit +295..+328` studs, inner `CrackedLava` caldera floor `-16` studs, drivable `< 16 deg` South Breach ridge trail to `Ring3CraterRim` overlook `(-220, +144, -1920)`).
   - Enforce strict mainland freeboard (`land_y >= +8.0` studs everywhere outside the river gorge & inner caldera), incise the **Deep Ciliwung Gorge** downward to `-42.0..-38.0` studs with `WATER_Y = -24.0` studs (`32 - 85` studs recessed below surrounding banks, `SmugglerCamp` terrace safely at `Y = -14.0` studs), and assert **`water_edge_blob_violations == 0`** across all `2048 x 2048` pixels!
3. **Voxel Packing (`WATER_VY = -7`), `2,560`-Stud Streaming Target & `8,192`-Stud Zone/Raycast Ceiling (`pack_voxel_chunks.py`, `studio_write_voxels.luau`, `ZoneConfig.luau`, `SandboxWorldBuilder.luau`, `MonsterAiService.luau`, `NpcDuelistService.luau`)**:
   - Update `studio_write_voxels.luau` water ceiling to `WATER_VY = -7` (`Y = -24.0` studs) and `StreamingTargetRadius = 2560` (`StreamingMinRadius = 384`) so the distant volcano cone never collapses into blocky LOD triangles.
   - Expand `Ring3Size.Y = 680` (`Ring3Center.Y = 140`) and vertical ground raycasts (`+420` down `-560` studs), and align `Ring3CraterRim` Convoy stop & `CraterBasaltSpire` landmarks onto the breached caldera rim & magma floor.
4. **Studio `Edit` Voxel Re-Bake, Live Playtest Multi-Spot Teleport Proof & Parallel 2-Axis `code-review`**.

### Files to Touch
- `tools/terrain-pipeline/fetch_jakarta_dem_osm.py`
- `tools/terrain-pipeline/build_gaea_terrain.py`
- `tools/terrain-pipeline/pack_voxel_chunks.py`
- `tools/terrain-pipeline/studio_write_voxels.luau`
- `src/shared/survival/JakartaTerrainData.luau`
- `src/shared/survival/ZoneConfig.luau`
- `src/server/survival/SandboxWorldBuilder.luau`
- `src/server/survival/MonsterAiService.luau`
- `src/server/survival/NpcDuelistService.luau`
- `docs/HANDOFF.md`

## [gemini] 2026-12-07 - `[M]` 3D Agent Stage Natural Character Lighting, Cylindrical Orbit Transition, True Centering & WASD Input Lock [DONE]
### Goal
Address all 4 user playtest refinements on the `[M]` 3D Agent Stage:
1. **Zero Spawned Stage Lights (`ShdStageAtmosphere.luau`)**: Remove all spawned `PointLight` and `SpotLight` instances (`StageKeyLight`, `StageFillLight`, `StageOrangeRimLight`, `StageOverheadPoolLight`) so the player character keeps 100% natural world lighting without artificial over-brightening.
2. **Smooth Two-Way Cylindrical Camera Orbit & Synchronized Backdrop Fade (`SmoothCameraController.luau`, `ShdStageAtmosphere.luau`, `LimbHUD.luau`)**:
   - Replace straight-line `CFrame:Lerp` (which cut through the character's head when moving from behind to front) and instant `FieldOfView` reset on close with a smooth two-way cylindrical orbit blend (`0 -> 1` on open, `1 -> 0` on close) around the character's vertical axis (`shortestAngleLerp` yaw, outward arc radius clearance, height, look target, and `FOV` easing smoothly back to gameplay camera before handing off to `CameraType.Custom` / `ShoulderCam`).
   - Synchronize `ShdStageAtmosphere` backdrop & `DepthOfFieldEffect` fade-in/fade-out with camera orbit progress (`SetBlend(alpha)`) so opening and closing `[M]` never hard-cuts, and stage the 3D hologram planes smoothly as the camera arrives in front.
3. **True Horizontal & Vertical Character Centering (`SmoothCameraController.luau`, `LimbHUD.luau`)**:
   - Remove the lateral `lookTarget` offset that pushed the character left of center, measure actual live R15 head-to-sole vertical bounds (`groundY` to `Head` top) so full head, boots, and floor ring sit dead-center (`50%` screen X, `50%` screen Y) at `9.2` studs, and balance `LeftPlane` / `MidPatchPlane` / `RightPlane` lateral margins symmetrically around the centered character.
4. **Disable WASD / Movement Input While `[M]` Is Open (`LimbHUD.luau`, `init.client.luau`)**:
   - Disable `PlayerModule:GetControls()` + zero `Humanoid:Move(Vector3.zero, false)` on `[M]` open (without anchoring `HumanoidRootPart`), re-enable controls reliably on close/destroy/death, and block `QuickDodge` double-tap `WASD` & debug mode hotkeys while `[M]` is open.

### Files to Touch
- `src/client/ui/ShdStageAtmosphere.luau`
- `src/client/SmoothCameraController.luau`
- `src/client/LimbHUD.luau`
- `src/client/init.client.luau`

## [gemini] 2026-12-07 - `[M]` 3D Agent Stage Background-Only Z-Buffered Darkening & Luminous 3D Hologram UI Polish [DONE]
### Goal
Fix the `[M]` 3D Agent Stage post-processing issue where global `ColorCorrectionEffect` darkened the 3D character and 3D `SurfaceGui` UI planes along with the world:
1. **Background-Only 3D Z-Buffered Cyclorama (`ShdStageAtmosphere.luau`)**: Remove negative `Brightness`, `Saturation` drain, and gray `TintColor` from `Lighting` so the 3D character and 3D `SurfaceGui` UI keep 100% full luminance; darken ONLY the background behind/around the character using a hardware depth-tested L-shaped 3D obsidian stage cyclorama (`StageRearBackdropGui` behind the character/holo-echo + `StageGroundMaskGui` with a lit circular floor spotlight under the character's boots), paired with crisp front key/fill + orange rim lighting on the character.
2. **Luminous 3D Hologram UI & Crisp Contrast (`ShdHoloPlane3D.luau`, `ShdUiTheme.luau`, `LimbHUD.luau`)**: Boost 3D `SurfaceGui.Brightness` (`1.45` front / `1.55` back), lighten `StyleHoloText` dark stroke (`0.36 -> 0.78`) so thin colored/white glyphs never turn muddy, brighten frosted slate glass cards and Division Warm Amber tiles, and ensure bright pure white + vivid `#FF6A00` contrast across all 3 tabs.
3. **Clean Stage Footer (`DuelGuardWidgetClient.luau`)**: Hide the `[Tab / LeftAlt / MMB] DUEL LOCK-ON` hint bar and duel callouts while `ShdTerminalOpen == true`.

### Files to Touch
- `src/client/ui/ShdStageAtmosphere.luau`
- `src/client/ui/ShdHoloPlane3D.luau`
- `src/client/ui/ShdUiTheme.luau`
- `src/client/LimbHUD.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`

## [gemini] 2026-12-07 - Full-Project `1024x1024` 4-Map PBR Overhaul (All 21 3D Models, Anti-`SmoothPlastic` Audit & IBL Lighting) [DONE]
### Goal
Execute the approved `implementation_plan.md` Full-Project PBR Overhaul (`1024x1024` High-Detail Micro-Grain + **Gritty Post-Apocalyptic Contrast** material response) prior to Milestone 2, with strict zero-conflict file claim isolation alongside active UI V2 claims:
1. **7-Family `1024x1024` 4-Map PBR Baker, UV Parity Verifier & GGX Showcase (`tools/pbr-pipeline/build_all_pbr_1k.py`)**:
   - Generate 28 `1024x1024` 24-bit RGB PNG maps (`_Albedo.png`, `_Normal.png` OpenGL `+Y`, `_Metalness.png` `R=G=B`, `_Roughness.png` `R=G=B`) across all 7 texture families (`ScrapCleaverBlade`, `Firearms`, `MutantBeast`, `MonsterCarveDrops`, `MedicalGear`, `FrontierFort`, `JakartaRock`) with exact bottom-up (`OpenGL` / Blender `bpy.data.images`) UV sub-tile parity against all 21 uploaded `.glb` meshes.
   - Craft gritty high-contrast micro-relief: dead-matte cloth/gauze/burlap/wood/concrete (`Roughness 0.84-0.96, Metalness 0.0`), brushed steel & edge-worn rusted iron (`Metalness 0.55-0.96, Roughness 0.20-0.76`), and wet organic mutant muscle/acid/tendon sheen (`Roughness 0.14-0.32`).
   - Run automated UV sub-tile parity assertions and render a before/after (`SmoothPlastic` vs `1K 4-Map PBR`) shaded sphere & micro-normal contact sheet (`preview_pbr_1k_showcase.png`).
2. **Resumable Open Cloud Batch Uploader & Registry (`tools/pbr-pipeline/upload_pbr_maps.py`, `src/shared/WeaponAssets.luau`)**:
   - Upload all 28 `1024x1024` PBR maps as Open Cloud `Decal` assets (`manifest_pbr_1k.json`) and expose `WeaponAssets.PbrFamilies` + updated `*_AlbedoDecal`, `*_NormalDecal`, `*_MetalnessDecal`, and `*_RoughnessDecal` IDs.
3. **Rojo-Synced `PbrSurfaceAppearances.model.json` Runtime Loader, Anti-`SmoothPlastic` Sweep & PBR IBL Lighting (`PbrSurfaceAppearances.model.json`, `CloudModelLoader.luau`, `MeleeService.luau`, `PistolService.luau`, `MonsterRigBuilder.luau`, `MonsterComponentService.luau`, `MedicalService.luau`, `NpcDuelistService.luau`, `SandboxWorldBuilder.luau`, `LimbHealthService.luau`, `IsacShoulderBeaconClient.luau`)**:
   - Store all 7 pre-authored 4-map `SurfaceAppearance` templates (`ColorMap`, `NormalMap`, `MetalnessMap`, `RoughnessMap`) in `ReplicatedStorage.Shared.PbrSurfaceAppearances` via Rojo and clone them onto every `MeshPart` with cold-cache `TextureID` Albedo fallback, `Reflectance = 0`, and non-plastic physical `Enum.Material` (`Metal`, `Slate`, `Fabric`, `WoodPlanks`, `Concrete`, `Rock`, `Basalt`).
   - Sweep remaining procedural non-mesh `BasePart`s (`SmoothPlastic` -> authentic `Metal`/`Fabric`/`Concrete`/`Wood`) and configure `SandboxWorldBuilder.ConfigurePbrLighting()` (`EnvironmentDiffuseScale = 1.0`, `EnvironmentSpecularScale = 1.0`, `GlobalShadows = true`, balanced outdoor PBR contrast).
4. **Verification & Parallel 2-Axis `code-review`**: Run `rojo sourcemap`, `rojo build`, static guardrails, parallel `Standards` + `Spec` `code-review`, and live Studio MCP verification + `rbx-scene-analysis` if Studio is connected.

### Files to Touch
- `tools/pbr-pipeline/build_all_pbr_1k.py` (new)
- `tools/pbr-pipeline/upload_pbr_maps.py` (new)
- `src/shared/PbrSurfaceAppearances.model.json` (new)
- `src/shared/WeaponAssets.luau`
- `src/server/survival/CloudModelLoader.luau`
- `src/server/survival/MeleeService.luau`
- `src/server/PistolService.luau`
- `src/server/survival/MonsterRigBuilder.luau`
- `src/server/survival/MonsterComponentService.luau`
- `src/server/survival/MedicalService.luau`
- `src/server/survival/NpcDuelistService.luau`
- `src/server/survival/SandboxWorldBuilder.luau`
- `src/server/LimbHealthService.luau`
- `src/client/ui/IsacShoulderBeaconClient.luau`
- `ASSET_PRODUCTION_LIST.md`
- `docs/HANDOFF.md`

## [gemini] 2026-12-07 - True 3D *The Division* `SurfaceGui` Planes x Ref-2 Tactical FUI + 3D World AR Overhaul (V2 `Opsi B`) [DONE]
### Goal
Execute the approved V2 `implementation_plan.md` overhaul (`Opsi B`: True 3D *Tom Clancy's The Division* Perspective `SurfaceGui` Holograms x Reference-2 High-Density Tactical FUI + Full 3D World AR Overhaul, combining `design-taste-frontend`, `frontend-design`, `emil-design-eng`, and `high-end-visual-design`) with zero-conflict multi-agent claim isolation:
1. **True 3D Dual-Layer `SurfaceGui` Hologram Engine & `Opsi B` Combat Waist Hologram (`ShdHoloPlane3D.luau`, `ShdUiTheme.luau`, `ShdWaistHudClient.luau`, `ShdWeaponStripClient.luau`)**:
   - Build dual-plane (`FrontPart` + `BackPart` offset `0.10` studs for genuine 3D holographic parallax) `SurfaceGui` holograms parented in `PlayerGui` (`Adornee` in `Workspace.ShdClientHoloStage`) with native 3D mouse/touch clicks, critically damped inertial camera tilt, and world-space 3D `Beam` tethers.
   - Replace the flat 2D black-box Waist HUD with an angled 3D `Opsi B` hologram (`+ PROTOCOL_VITALS // SAT.3`, stacked huge `028 / RES 112` ammo, 5-segment glowing `#FF6A00` Health bar, diagonal `////` hazard Stamina/Guard strip, live 6-Region Micro Limb Integrity Matrix `HD/TR/LA/RA/LL/RL`, and frosted `[H/G/J]` triage squares), plus warm Division Amber-Orange weapon selector tiles.
2. **`[M]` True 3D *The Division* Atmospheric Bokeh Stage & Tilted Agent Holograms (`ShdStageAtmosphere.luau`, `LimbHUD.luau`, `SmoothCameraController.luau`)**:
   - Dim and blur background scenery via smooth `ShdStageColorCorrection` + `ShdStageDepthOfField`, project a 3D concentric SHD Floor Ring beneath the character's boots, spawn floating holographic dust motes, and project a 3D Orange Hologram Echo silhouette on the right stage.
   - Float tilted 3D `SurfaceGui` Left Menu (`+16 deg`, separated smoke bars with warm Amber-Orange active bar, `[Q]/[E]` square pips, SHD Watch chest patch) & Right Callouts (`-16 deg`, `PROTOCOL_DIAGNOSIS // BIO.15` 15-limb triage with 6 3D `Beam` limb tethers, Ref-1 Warm Amber weapon tiles, and SHD Mastery/Perk modules).
3. **Full 3D World AR Overhaul (`MonsterTelegraphClient.luau`, `PistolClient.luau`, `MonsterFocusClient.luau`, `ShdWorldArClient.luau`, `SurvivalClientBootstrap.luau`)**:
   - Replace thick bright-yellow dashed monster telegraph floor circles with razor-thin SHD AR vector ground projections & sharp convergence markers.
   - Replace the `4x4px` pistol dot with a dynamic 4-tick SHD Over-the-Shoulder Reticle + RMB Aim vertical Ammo/Reload telemetry bar.
   - Upgrade `Focus Scan [C]` to a 3D SHD Pulse expanding orange radar wave + 3D AR target brackets, and add diegetic 3D SHD POI Waypoint Beacons (`ShdWorldArClient.luau`).
4. **Frameless Smoke + Ref-2 FUI Alignment (`MonsterHudClient.luau`, `DownedActionWheelClient.luau`, `LimbReattachClient.luau`)**:
   - Eliminate heavy opaque black boxes on Regular monster spatial cards, Mini-Boss headers, Downed callouts, and LimbReattach pins in favor of translucent smoke hologram backing, `◆` threat chevrons, and `////` FUI hazard strips.
5. **Verification & Parallel 2-Axis `code-review`**: Run `rojo sourcemap`, `rojo build`, static guardrails, parallel `Standards` + `Spec` `code-review`, and live Studio MCP visual screenshots.

### Files to Touch
- `src/client/ui/ShdHoloPlane3D.luau` (new)
- `src/client/ui/ShdStageAtmosphere.luau` (new)
- `src/client/ui/ShdWorldArClient.luau` (new)
- `src/client/ui/ShdUiTheme.luau`
- `src/client/ui/ShdWeaponStripClient.luau`
- `src/client/ui/ShdWaistHudClient.luau`
- `src/client/ui/ShdWeaponStripClient.luau`
- `src/client/SmoothCameraController.luau`
- `src/client/LimbHUD.luau`
- `src/client/PistolClient.luau`
- `src/client/survival/SurvivalClientBootstrap.luau`
- `src/client/survival/DuelClient.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`
- `src/client/survival/MonsterTelegraphClient.luau`
- `src/client/survival/MonsterFocusClient.luau`
- `src/client/survival/MonsterHudClient.luau`
- `src/client/survival/DownedActionWheelClient.luau`
- `src/client/survival/LimbReattachClient.luau`

## [gemini] 2026-12-07 - SHD Spatial 3D & FUI Telemetry UI/UX Overhaul (Opsi A Locked `/grill-me` Spec) [DONE]
### Goal
Execute the approved `implementation_plan.md` UI/UX Overhaul (`Opsi A: Pure SHD Spatial 3D + FUI Telemetry`, combining `frontend-design`, `emil-design-eng`, and `universal-ui-rules`) with strict zero-conflict file claim isolation alongside parallel active tasks:
1. **SHD FUI Primitives, 2.5D Spring Projector, 3D ISAC Beacon & Contextual Weapon Strip (`ShdUiTheme.luau`, `SpatialProjector.luau`, `IsacShoulderBeaconClient.luau`, `ShdWeaponStripClient.luau`)**:
   - Build Obsidian + Signal Orange (`#FF6A00`) sharp FUI design tokens, right-aligned `RobotoMono` telemetry helpers, and hazard stripe builders.
   - Build critically damped 2.5D `WorldToViewportPoint` spring tethering with upright ragdoll/roll lock, Mobile thumb-zone clearance, and pooled 2-segment leader lines.
   - Attach a zero-mass cosmetic 3D ISAC Shoulder Ring reactive to Zone/Bleeding/Wanted/Scan state, disable `CoreGui` (`Backpack`, `Health`, `PlayerList`), and add a `2.2s` auto-fade `[1-4]` SHD Weapon Strip (+ Mobile tap pill).
2. **`[M]` 3D Spatial Character Terminal & `[F8]` Dev Sandbox (`SmoothCameraController.luau`, `LimbHUD.luau`)**:
   - Remove the permanent `396x616px` top-right `LimbHUD` box from combat; soft-orbit camera to frame the live 3D character on `[M]` with `[Q]/[E]` tabs (`15-Limb Body Triage`, `Arsenal & Loadout`, `Mastery & Perks`), live 3D leader lines to body parts/weapons, auto-close on Dodge/Hit/Ragdoll, and `[F8]` Dev Sandbox toggle (`Click limb -25 HP`, `Reset All HP`, `Recover`, `Switch Target`).
3. **Regular vs Mini/Big Boss Monster HUD, 2.5D Downed/Reattach Callouts, Duel & Mobile Harmonization (`MonsterHudClient.luau`, `MonsterFocusClient.luau`, `DownedActionWheelClient.luau`, `LimbReattachClient.luau`, `DuelGuardWidgetClient.luau`, `MobileControlsClient.luau`, `FreeFlowTargetClient.luau`)**:
   - Render `StalkerHound` (`Regular`) with a 2.5D body-attached FUI HUD on hit/aggro/Focus Scan `[C]`, while `ArmoredBehemoth` (`MiniBoss`) triggers the sharp top-center FUI Boss Header.
   - Overhaul `DownedActionWheel` (`[Y/E/F/T]`) & `LimbReattach` into 2.5D Spatial Leader-Line Callout Clusters, harmonize `DuelGuardWidget` 3-arc enemy `BillboardGui` (merging local bottom-center Stamina into the Waist HUD), and harmonize `MobileControlsClient` & `FreeFlowTargetClient`.
4. **Spring-Tethered 2.5D Spatial Waist Combat HUD & Auto-Fade Top-Left Telemetry (`ShdWaistHudClient.luau`, `SurvivalClientBootstrap.luau`, `init.client.luau`)**:
   - Wire segmented HP, merged Stamina/Posture, active Weapon/Ammo, `[H/G/J]` medical slots, `[B] Drop Carry`, injured-limb fracture chip, and `3.0s` auto-fade Zone/Gold/Toast telemetry while preserving 100% compatibility with active parallel claims on `SurvivalHudClient.luau` and `MonsterConfig.luau`.
5. **Verification & Parallel 2-Axis `code-review`**: Run `rojo sourcemap`, `rojo build`, static guardrails, live Studio MCP QA + screenshots, and parallel `Standards` + `Spec` `code-review`.

### Files to Touch
- `src/client/ui/ShdUiTheme.luau` (new)
- `src/client/ui/SpatialProjector.luau` (new)
- `src/client/ui/IsacShoulderBeaconClient.luau` (new)
- `src/client/ui/ShdWeaponStripClient.luau` (new)
- `src/client/ui/ShdWaistHudClient.luau` (new)
- `src/client/SmoothCameraController.luau`
- `src/client/LimbHUD.luau`
- `src/client/init.client.luau`
- `src/client/survival/SurvivalClientBootstrap.luau`
- `src/client/survival/DuelClient.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`
- `src/client/survival/MonsterHudClient.luau`
- `src/client/survival/MonsterFocusClient.luau`
- `src/client/survival/DownedActionWheelClient.luau`
- `src/client/survival/LimbReattachClient.luau`
- `src/client/survival/MobileControlsClient.luau`
- `src/client/survival/FreeFlowTargetClient.luau`

## [gemini] 2026-12-07 - Milestone 1 (`Paket 1A + 1B`): South Jakarta & Ciliwung `2.3 km` 1:1 Voxel Terrain (DEM/OSM + Gaea 2.3) + SafeShelter Compound, Stations, Dummy & Convoy Board [DONE]
### Goal
Execute Milestone 1 (`Paket 1A + 1B`) of the approved `implementation_plan.md` (`1:1` real-world scale `2,293.76 m x 2,293.76 m` = `8,192 x 8,192` studs = `2048 x 2048` voxels @ `1 px = 1 voxel = 4 studs`, centered on **TB Simatupang - Jembatan Ciliwung Tanjung Barat - Lekukan Condet** `Lat -6.3084..-6.2876, Lng 106.8391..106.8599`):
1. **Satellite DEM + OpenStreetMap 2K Extraction (`tools/terrain-pipeline/fetch_jakarta_dem_osm.py`)**:
   - Pull real-world elevation tiles (AWS Terrarium DEM) and OpenStreetMap Overpass vectors (`highway=*`, `waterway=*` Sungai Ciliwung) for South Jakarta & Ciliwung Valley, generating `2048 x 2048` 16-bit base DEM, road corridors (`< 18 deg` Tactical Truck grade), river channel mask, and flattened POI pads (`SafeShelter`, `Ring1`, `Ring2`, `SmugglerCamp`, `Ring3GroundZero` Crater).
2. **Local Headless Gaea Build Swarm `2.3.1.0` Processing (`tools/terrain-pipeline/build_gaea_terrain.py`, `jakarta_ciliwung.terrain`)**:
   - Author & execute a native Gaea 2.3 `.terrain` graph via `Gaea.Swarm.exe --resolution 2048 --silent` to erode the Hybrid Cataclysm South Jakarta heightmap + flow/wear/deposit masks, and fuse the graded OSM highway/kampung road network, Ciliwung river gorge, Ring 3 Crater, and flattened compound pads into final 2K height & biome grids + `JakartaTerrainData.luau`.
3. **Blender 5.2 3D Assets + Open Cloud Upload (`assets/blender/JakartaWorld/build_jakarta_m1_assets.py`, `WeaponAssets.luau`)**:
   - Generate, render EEVEE contact sheets, inspect, and upload 8 Milestone 1 `.glb` models + standalone Albedo decals (`CiliwungCliffWall`, `TropicalRockOutcrop`, `CraterBasaltSpire`, `IronWall_Segment`, `IronWall_CornerBastion`, `ShelterMedicalStation`, `PerkBench`, `ConvoyDropOffBoard`, plus R15 `DuelTestDummy` wooden/burlap/scrap armor kit).
4. **Thin-Shell Roblox Voxel Terrain & `8,192`-Stud Gameplay Integration (`pack_voxel_chunks.py`, `ZoneConfig.luau`, `ZoneService.luau`, `SandboxWorldBuilder.luau`, `MedicalService.luau`, `MonsterConfig.luau`, `MonsterAiService.luau`, `NpcDuelistService.luau`, `SurvivalHudClient.luau`)**:
   - Stream `2048 x 2048` 4-voxel-thick surface crust + Ciliwung water channel into `Workspace.Terrain` (`StreamingEnabled = true`), upgrade `ZoneService` for `> 2,048`-stud zones via `ZoneBoundsSize`, separate `SurvivalZones` from `FrontierWorld`, expand vertical ground raycast range, attach `DuelTestDummy` 15-limb AJU armor (`0 Motor6D`), and wire `ShelterMedicalStation` restock, `PerkBench` Mastery modal, and `ConvoyDropOffBoard` POI fast-deploy UI.
5. **Live Studio MCP Playtest, `rbx-scene-analysis` & Parallel 2-Axis `code-review` (`Standards` + `Spec`)**.

### Files to Touch
- `tools/terrain-pipeline/fetch_jakarta_dem_osm.py` (new)
- `tools/terrain-pipeline/build_gaea_terrain.py` (new)
- `tools/terrain-pipeline/pack_voxel_chunks.py` (new)
- `assets/blender/JakartaWorld/build_jakarta_m1_assets.py` (new)
- `src/shared/WeaponAssets.luau`
- `src/shared/survival/JakartaTerrainData.luau` (new)
- `src/shared/survival/ZoneConfig.luau`
- `src/server/survival/ZoneService.luau`
- `src/server/survival/SandboxWorldBuilder.luau`
- `src/server/survival/MedicalService.luau`
- `src/shared/survival/MonsterConfig.luau`
- `src/server/survival/MonsterAiService.luau`
- `src/server/survival/NpcDuelistService.luau`
- `src/client/survival/SurvivalHudClient.luau`
- `ASSET_PRODUCTION_LIST.md`
- `docs/HANDOFF.md`

## [gemini] 2026-12-07 - Ballistic & Melee Hit Impact Overhaul + Realistic Dry SMG/Pistol & Downed EKG Flatline [DONE]
### Goal
Implement the approved `implementation_plan.md` specification + user playtest refinement for realistic tactical shooter ballistic impacts, explosive shotgun buckshot, body-zone hit variety, and Downed EKG flatline audio:
1. **19 Studio-Verified Tactical Impact & EKG Assets (`SoundAssets.luau`)**: Register 19 Studio-verified (`IsLoaded == true`, `TimeLength > 0`) realistic ballistic, buckshot concussion, surface variety, and medical EKG flatline assets (`BulletHitFleshC`, `BulletHitFabricDry`, `DownedEkgFlatline`, `HitTorsoRibcage`, `HitTorsoGutA/B`, `HitTorsoForceful`, `HitLimbNarrowA/B`, `HitLimbMetalFlesh`, `ShotgunConcussSubA/B`, `ShotgunGoreBurst`, `ShotgunDebrisBlast`, `BulletHitPlaster`, `BulletHitRockSharp`, `BulletHitMetalSharp`, `BulletHitMetalScatter`, `BulletHitWoodSharp`), removing exaggerated boxing/zing keys (`121` total unique IDs).
2. **Realistic Dry SMG/Pistol, Explosive Shotgun Buckshot, 1st-Person Victim Audio & Downed EKG (`SwordAudioClient.luau`)**:
   - Preserve iconic `Head` headshot impact (`BulletHitFleshA/B` + `SquishyBoneA` + `BulletHitHeadshotLatch`), enhanced with concussive blast + gore burst on `BlockShotgun`.
   - Use 1 short, dry fabric/flesh transient (`0.13-0.24s`) at restrained volume for `BlockSMG` (*Tarkov / Ready or Not* style, zero boxing punch or ricochet zing), a slightly fuller dry `.45` hit + subtle muted vest thud (`0.22`) for `BlockPistol`, and full `computeShotgunPower(pelletHitCount, shotDistance)` explosive concussion + staggered `0ms / +18ms / +36ms` buckshot tear across `BlockShotgun` zones and surfaces.
   - Replace `BodyThudHeavy` + `FoleyGearBuckles` + `BreathGasp` in `PlayDownedCollapse` with a clean `1.50s` medical `DownedEkgFlatline` (`rbxassetid://172905796`, `0.85s` steady hold + `0.65s` smooth fadeout, auto-stopped on revive/death), and mute all `BreathExhale` / `BreathGasp` / `HeartbeatLoop` audio while `isDowned == true`.
   - Add restrained 2D `PlayLocalVictimHit` (`SG_Vitals`) and `Head` / `Torso` / `Limb` resonance layers in `PlayFleshHit`.
3. **Authoritative Multi-Pellet & Downed Wiring (`PistolService.luau`, `PistolClient.luau`, `VictimFeedbackClient.luau`, `SurvivalAudioWatcherClient.luau`, `MeleeService.luau`, `MeleeClient.luau`, `DuelCombatService.luau`, `DuelClient.luau`, `init.server.luau`, `DownedInteractionService.luau`, `SFX_PRODUCTION_LIST.md`)**: Pre-aggregate pellet counts per hit character (`bestCharIdx[hitChar]`, `Head > Torso > Limb`) while suppressing stray wall impacts on target hits, wire 1st-person victim hit & `isDowned` state, skip human `PlayFleshHit` on `"Monster"`, and update `SFX_PRODUCTION_LIST.md`.
4. **Verification & Parallel 2-Axis `code-review`**: Passed `rojo sourcemap`, `rojo build`, static guardrails, parallel `Standards` + `Spec` `code-review` (fixing `sgPellets` multi-return unpacking and 6 edge cases), and live Studio `Client` telemetry (`121/121` preloaded, `uniqueFail = 0`, `SMG = 108`, `Pistol = 132`, `Shotgun 6-pellet = 588`, `ekgFoundPlaying = true`, `unwantedDownedSounds = 0`, `breathOrHeartbeatDuringDowned = 0`).

### Files to Touch
- `src/shared/SoundAssets.luau`
- `src/client/survival/SwordAudioClient.luau`
- `src/server/PistolService.luau`
- `src/client/PistolClient.luau`
- `src/client/survival/VictimFeedbackClient.luau`
- `src/client/survival/SurvivalAudioWatcherClient.luau`
- `src/server/survival/MeleeService.luau`
- `src/client/survival/MeleeClient.luau`
- `src/server/survival/DuelCombatService.luau`
- `src/client/survival/DuelClient.luau`
- `src/server/init.server.luau`
- `src/server/survival/DownedInteractionService.luau`
- `SFX_PRODUCTION_LIST.md`

## [gemini] 2026-12-07 - Animation Batch 3B Optional (`P2 Polish`: 8 Clips / 12 Open Cloud Tracks) [DONE]
### Goal
Implement the approved `/grill-me` + `implementation_plan.md` specification for Animation Batch 3B Optional (`8` unique R15 60fps clips / `12` Open Cloud tracks, bringing total unique clips to `70` / `109` tracks) with strict multi-agent claim isolation alongside active Audio Batch 2:
1. **Blender 5.2 Real-R15 Generator & Deterministic FK Verifier (`build_r15_batch3b_p2_polish.py`, `verify_batch3b_p2_clips.py`)**:
   - Author 8 unique 60fps R15 clips (`12` `.rbxmx` tracks) on the verified Real-R15 `RigAttachment` chain (`emil-design-eng` snappy `ease-out` entry & clean settle):
     - `Downed_RobSearch` (`1.50s`, `Looped = true`, `Action2`, `N`, full-body grounded tactical crouch + alternating pat-down & vigilant head lookout)
     - `Carry_PickUp` (`0.70s`, `Looped = false`, `Action2`, `R+L`, full-body grounded drop-crouch collar grab transitioning into Drag-by-Collar stance)
     - `Carry_WalkLoop` (`1.10s`, `Looped = true`, `Action2`, `R+L`, full-body heavy forward-leaning haul stride with `-48 deg` backward collar-drag arm target)
     - `Limb_ReattachSelf` (`1.65s`, `Looped = false`, `Action2`, `R+L`, upper-body + pelvis braced self-seat & 2-pull stitch, safe for 1-leg limp & Crawl guard)
     - `Limb_ReattachAlly` (`1.35s`, `Looped = false`, `Action2`, `N`, full-body grounded field-surgery crouch & rapid 2-pull stitch)
     - `Melee_HandSwap_RtoL` & `Melee_HandSwap_LtoR` (`0.42s`, `Looped = false`, `Action2`, `N`, upper-body cross-chest blade handoff converging at `0.18s` weld transfer, legs untouched)
     - `Duel_ShieldBreakStumble` (`2.02s`, `Looped = false`, `Action3`, `R+L`, upper-body + pelvis guard shatter, heavy double-breath exhausted slump, and guard recovery over Euphoria `Stumble` legs)
   - Visually inspect 2 lightweight EEVEE contact sheets (`preview_b3b_p2_world.png`, `preview_b3b_p2_combat.png`) and run deterministic FK/seam/floor/handoff checks (`12/12 PASS`).
2. **Open Cloud Batch Upload & Registry (`batch_upload_anims.py`, `manifest_animations.json`, `WeaponAnimations.luau`)**:
   - Upload all 12 `.rbxmx` tracks via Open Cloud Assets v1 and generate `GetDownedLoopClip("Rob")`, `GetCarryClip`, `GetLimbReattachClip`, `GetMeleeHandSwapClip`, and `GetDuelReactionClip("ShieldBreakStumble")` (`70` unique clips / `109` tracks).
3. **Hybrid AJU Gameplay Blending & Backward-Compatible Audio Batch 2 Sync**:
   - Stamp `"SurvivalReattachIsSelf"` alongside `"Reattach"` in `LimbReattachService.luau` (keeping `DownedActorAction == "Reattach"` intact for Audio Batch 2's watcher).
   - Wire Drag-by-Collar `Carry_PickUp` -> speed-scaled `Carry_WalkLoop` (keeping `DragCarryTuner` soft-physics on the dragging arm), `Downed_RobSearch`, `Limb_ReattachSelf/Ally` (+ Crawl guard), `Melee_HandSwap_RtoL/LtoR`, and `Duel_ShieldBreakStumble` (`2.02s` reaction clamp + `_stepStumbleMotion` upper-body yield) across `DuelConfig.luau`, `DuelClient.luau`, and `ActiveRagdollController.luau` (plus optional pre-hold/HoldCancel hooks if Audio Batch 2 releases its claims first).
4. **Verification & 2-Axis `code-review`**:
   - Verify via `rojo sourcemap`, `rojo build`, static guardrails, live Roblox Studio MCP playtest, and parallel 2-axis `code-review` (`Standards` + `Spec`).

### Files to Touch
- `assets/blender/R15CombatRig/build_r15_batch3b_p2_polish.py` (new)
- `assets/blender/R15CombatRig/verify_batch3b_p2_clips.py` (new)
- `assets/blender/R15CombatRig/manifest_animations.json`
- `tools/roblox-asset-uploader/batch_upload_anims.py`
- `src/shared/WeaponAnimations.luau`
- `src/shared/survival/DuelConfig.luau`
- `src/server/survival/LimbReattachService.luau`
- `src/shared/ActiveRagdollController.luau`
- `src/client/survival/DuelClient.luau`
- `ASSET_PRODUCTION_LIST.md`
- `docs/HANDOFF.md`

## [gemini] 2026-12-07 - Audio Batch 2 (`P1` Survival, Medical, Downed, 15-Limb Trauma & World SFX) [DONE]
### Goal
Implement the approved `implementation_plan.md` specification for Audio Batch 2 (`17` P1 slots, Gritty Tactical Field-Triage tone, 3D spatial multiplayer replication, and instant Frame-0 Dodge/Ragdoll cancellation):
1. **Studio-Verified Batch 2 Registry (`SoundAssets.luau`, `SurvivalTypes.luau`)**: Register 22 Studio-verified (`IsLoaded == true`, `TimeLength > 0`) ProSoundEffects & Creator Store foley assets (`MedGauzeTearA/B`, `MedClothCinch`, `MedVelcroStrapA/B`, `MedSplintWood`, `MedCaseLatch`, `MedZipperFast`, `MedAutoinjectStim`, `MedAirBurstShort`, `MedSurgicalStapler`, `MedPneumaticSnap`, `TraumaBoneFracture`, `TraumaCartilageRip`, `FoleySatchelRummageA/B`, `FoleyCoinsPouch`, `FoleyChainRattle`, `FoleyGearBuckles`, `LootScrapDropA/B`, `LootScrapGrab`), plus `RollOff.TacticalFoley` (`8..44`) and `RollOff.LootDrop` (`10..68`), and `"DropPicked"` in `MonsterEventKind`.
2. **Cancellable Character Audio Sequencer & Batch 2 Cue Functions (`SwordAudioClient.luau`)**: Add per-character token/sound cancellation (`StopCharacterActionAudio`, `StartCharacterMedicalAudio`, `StartCharacterLoopAudio`) synced to the exact Batch 3B keyframe markers (`Bandage` `1.60s`, `Splint` `2.00s`, `FieldMedkit` `2.40s`, `Downed_ReviveKneel` `1.80s` loop, `Hunt_CarveMonster` `1.80s` 2-cut loop, `Rob` rummage loop, `Reattach` stapler loop) plus one-shots (`PlayMedicalComplete`, `PlayFinisherHealBurst`, `PlayLimbFracture`, `PlayLiveDismemberRip`, `PlayDownedCollapse`, `PlayReviveSuccessGasp`, `PlayRobCompleteSnatch`, `PlaySeveredLimbPickup`, `PlayLimbReattachSnap`, `PlayMonsterDropPickUp`, `PlayMonsterArmorDropLand`, and visor tap in `PlayMonsterFocusScan`).
3. **Multiplayer 3D Spatial Replication & World Watcher (`SurvivalAudioWatcherClient.luau`, `MonsterComponentService.luau`, `MonsterFocusClient.luau`, `DownedInteractionService.luau`, `DownedActionWheelClient.luau`, `LimbReattachClient.luau`, `SurvivalClientBootstrap.luau`)**: Watch replicated character/limb/drop states across all players & NPCs, separate `"DropPicked"` from `"Carved"`, emit `"Revived"` & `"Robbed"` events, wire `"FinisherHeal"` & `"Reattached"`, cut audio at `0ms` on Dodge/Ragdoll, and update `SFX_PRODUCTION_LIST.md`.
4. **Verification & Parallel 2-Axis `code-review`**: Run Rojo build, static guardrails, live Studio MCP `PlaybackLoudness` + Frame-0 cancel telemetry, and parallel `Standards` + `Spec` `code-review`.

### Files to Touch
- `src/shared/SoundAssets.luau`
- `src/shared/survival/SurvivalTypes.luau`
- `src/client/survival/SwordAudioClient.luau`
- `src/client/survival/SurvivalAudioWatcherClient.luau` (new)
- `src/server/survival/MonsterComponentService.luau`
- `src/client/survival/MonsterFocusClient.luau`
- `src/server/survival/DownedInteractionService.luau`
- `src/client/survival/DownedActionWheelClient.luau`
- `src/client/survival/LimbReattachClient.luau`
- `src/client/survival/SurvivalClientBootstrap.luau`
- `src/client/survival/DuelClient.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`
- `SFX_PRODUCTION_LIST.md`

## [gemini] 2026-12-07 - Audio Batch 1 Live Waveform Envelope, Preload Bank & Loudness Calibration [DONE]
### Goal
Fix the 7 live Studio `PlaybackLoudness` & FMOD decode latency bugs uncovered during the re-check of Audio Batch 1:
1. **Persistent `CombatAudioPreloadBank` + Zero-Stall Clone (`SwordAudioClient.luau`)**: Retain preloaded `Sound` templates (`Volume = 0`) instead of destroying them immediately after `PreloadAsync`, and clone from the preloaded bank in `playOneShotOnBus` so every one-shot starts with `IsLoaded == true` at `0ms` instead of stalling `80-400ms`.
2. **Waveform `TimePosition` Seeks & Cutoff Repairs (`SoundAssets.luau`, `SwordAudioClient.luau`)**:
   - `PlayPerfectDodge`: seek `MonsterWeaponArmClunk` (`9116545827`) to `timePosition = 2.16` (`maxDurationSec = 0.55`) where the `104`-loudness lock clunk occurs, paired with crisp `Swish` + `MonsterFocusScan` instead of near-silent `9119433138` (`maxLoud = 16`).
   - `PlayMonsterDodgeFlash`: seek `MonsterDodgeFlash` (`9119436411`) to `timePosition = 0.96` (`maxDurationSec = 0.55`) so the `88`-loudness sonar burst fires at `0ms` inside the `0.25s` reaction window.
   - `PlayTacticalTopUp`: seek `GunTacticalTopUp` (`9117396464`) to `timePosition = 0.52` (`maxDurationSec = 0.45`) + `GunMagSlap` (`119741603094824`) so Perfect Dodge `+40%` mag top-up clicks instantaneously.
   - `SMGFireA/B` & `ShotgunFireHeavyA/B`: pair `SMGFireA` (`9114692006`) with `SMGFireB` (`9114694481`) with gain-matched volumes (`0.58` vs `0.86`) for rock-steady `0.085s` full-auto fire, and pair `ShotgunFireHeavyA` (`9112912106`) + `ShotgunFireHeavyB` (`9118174539`) for 12-gauge blasts.
   - Replace near-silent `MonsterAcidDetonate` (`9113040495`, `maxLoud = 16`) & `HoundTelegraphSpit` (`9120792469`, `maxLoud = 10`) with audible corrosive splash/burst layers, and trim pre-roll dead air on `GunMagOut`, `BulletHitMetal`, `MonsterWeakpointCrit`, `MonsterAcidSpit`, `MonsterAcidSplash`, `BehemothTelegraphMelee`, `HoundTelegraphMelee`, `HoundAggro`, `HoundDeath`, and `BehemothBellow`.
3. **Sync `SFX_PRODUCTION_LIST.md`**: Update changed asset IDs and align Batch 2 (`P1`) entries with Animation Batch 3B (`Med_ApplyBandage`, `Med_ApplySplint`, `Med_UseMedkit`, `Downed_ReviveKneel`, `Hunt_PickUpDrop`, `Hunt_CarveMonster`).

### Files to Touch
- `src/shared/SoundAssets.luau`
- `src/client/survival/SwordAudioClient.luau`
- `SFX_PRODUCTION_LIST.md`

## [gemini] 2026-12-07 - Animation Batch 3B: 7 Core P1 Survival, Medical, Downed & Monster Hunting R15 Clips [DONE]
### Goal
Implement the approved `/grill-me` + `implementation_plan.md` specification for Animation Batch 3B (`7` Core P1 R15 60fps clips, bringing total unique clips to `62` / `97` tracks):
1. **Blender 5.2 Real-R15 Generator & Deterministic FK Verifier (`build_r15_batch3b_survival.py`, `verify_batch3b_clips.py`)**:
   - Author 7 60fps R15 clips on the verified Real-R15 `RigAttachment` chain (`emil-design-eng` snappy `ease-out` entry & clean settle):
     - `Hunt_FocusScanPulse` (`0.55s`, `Looped = false`, `Action2`, left-arm + `Head` visor tap; `RightArm` & `Legs` omitted so equipped sword/gun & locomotion stay untouched)
     - `Hunt_PickUpDrop` (`0.35s`, `Looped = false`, `Action2`, quick athletic waist reach + left-arm loot scoop; `RightArm` & `Legs` omitted)
     - `Hunt_CarveMonster` (`1.80s`, `Looped = true`, `Action2`, full-body grounded crouch + 2-cut carcass carve with `ScrapCleaverBlade` in `RightHand` & `LeftHand` bracing)
     - `Med_ApplyBandage` (`1.60s`, `Looped = false`, `Action2`, upper-body + pelvis slow-walk; `Bandage` in `RightHand` wrapping raised `LeftLowerArm`)
     - `Med_ApplySplint` (`2.00s`, `Looped = false`, `Action2`, full-body grounded tactical knee-crouch strapping `Splint` onto leg)
     - `Med_UseMedkit` (`2.40s`, `Looped = false`, `Action2`, upper-body + pelvis slow-walk; `FieldMedkit` held open in `LeftHand` while `RightHand` extracts & applies injector/dressing)
     - `Downed_ReviveKneel` (`1.80s`, `Looped = true`, `Action2`, full-body deep triage kneel stitching/stabilizing downed ally)
   - Visually inspect 2 lightweight EEVEE contact sheets (`preview_b3b_hunt.png`, `preview_b3b_med_revive.png`) and run deterministic FK/seam/floor/weight checks (`7/7 PASS`).
2. **Open Cloud Batch Upload & Registry (`batch_upload_anims.py`, `manifest_animations.json`, `WeaponAnimations.luau`)**:
   - Upload all 7 `.rbxmx` clips via Open Cloud Assets v1 and generate `GetMedicalClip`, `GetSurvivalWorldClip`, and `GetDownedLoopClip` (`62` total unique clips).
3. **Hybrid Tactical Gameplay, Contextual Weapon/Prop Handling & Instant Dodge Interrupt**:
   - Stamp `MedicalActionItem` + `MedicalActionEndsAt` in `MedicalService.luau`, weld `ActiveMedicalProp` to the exact animated hand (`LeftHand` for `FieldMedkit`, `RightHand` for `Bandage`/`Splint`, with intact-arm fallback), lock weapon attacks during active medical use, apply `0.58x` / `0.22x` `WalkSpeed`, hide equipped `Tool` parts contextually (`LocalTransparencyModifier`), display temporary `ScrapCleaverBlade` prop during `MonsterCarvePrompt` `[Hold E]`, yield `LeftArm` IK in `_stepWeaponAim` during `FocusScan`/`PickUpDrop`, and cancel immediately on Frame 0 when Quick Dodge triggers.
4. **Verification & 2-Axis `code-review`**:
   - Verify via `rojo sourcemap`, `rojo build`, static guardrails, live Roblox Studio MCP playtest + close-up `screen_capture`s, and parallel 2-axis `code-review` (`Standards` + `Spec`).

### Files to Touch
- `assets/blender/R15CombatRig/build_r15_batch3b_survival.py` (new)
- `assets/blender/R15CombatRig/verify_batch3b_clips.py` (new)
- `tools/roblox-asset-uploader/batch_upload_anims.py`
- `assets/blender/R15CombatRig/manifest_animations.json`
- `src/shared/WeaponAnimations.luau`
- `src/shared/survival/SurvivalTypes.luau`
- `src/shared/survival/MedicalConfig.luau`
- `src/server/survival/MedicalService.luau`
- `src/server/PistolService.luau`
- `src/server/survival/MeleeService.luau`
- `src/server/survival/DuelCombatService.luau`
- `src/server/survival/MonsterComponentService.luau`
- `src/shared/ActiveRagdollController.luau`
- `src/client/survival/DuelClient.luau`
- `src/client/survival/MonsterFocusClient.luau`
- `src/client/survival/QuickDodgeClient.luau`
- `src/client/survival/SurvivalClientBootstrap.luau`
- `src/client/survival/DuelClient.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`
- `src/client/PistolClient.luau`
- `src/client/init.client.luau`
- `ASSET_PRODUCTION_LIST.md`
- `docs/HANDOFF.md`

## [gemini] 2026-12-07 - Audio Batch 1 (`P0` Combat: Modular `SoundAssets.luau` + `SoundGroups` + Firearms, Ballistic Impacts & Bio-Scrap Monster HZD SFX) [DONE]
### Goal
Implement the approved `/grill-me` Audio Batch 1 specification:
1. Build centralized `src/shared/SoundAssets.luau` registry + 6 `SoundService` `SoundGroup` buses (`SG_Weapons`, `SG_MeleeDuel`, `SG_Monsters`, `SG_Vitals`, `SG_UI`, `SG_Ambience`) using 100% Studio-verified (`IsLoaded == true`, `TimeLength > 0`) official ProSoundEffects & Creator Store audio IDs.
2. Wire Gritty Survival (`240`-stud rolloff) multi-layer gunshots (`BlockPistol`, `BlockShotgun`, `BlockSMG`, `Finisher_GunExec`), single `DryFire` click -> `0.12s` auto-reload, 8 mechanical handling/reload/pump cues, Perfect Dodge `TacticalTopUp`, multiplayer shot deduplication, and material-aware `BulletHit` (`Flesh`, `Headshot`, `MetalRicochet`, `DirtStone`, `Wood`).
3. Wire Bio-Scrap Mutant species audio (`StalkerHound` Wolf/Claw/Bite vs `ArmoredBehemoth` Grizzly/Bull/GroundSlam/HornImpact/SiegeClank), corrosive `AcidSac`/`AcidSpit`/`AcidSplash`, `PartTear`, `WeakpointCrit`, `LegCripple`, `Carve`, and tactical sonar `FocusScan`/`DodgeFlash`/`PerfectDodge`.

### Files to Touch
- `src/shared/SoundAssets.luau` (new)
- `src/client/survival/SwordAudioClient.luau`
- `src/server/PistolService.luau`
- `src/client/PistolClient.luau`
- `src/server/survival/MonsterAiService.luau`
- `src/client/survival/MonsterFocusClient.luau`
- `src/client/survival/MonsterAnimClient.luau`
- `src/client/survival/DownedActionWheelClient.luau`
- `SFX_PRODUCTION_LIST.md`

## [gemini] 2026-12-06 - Empty Non-Sword SFX Slots & Create Master `SFX_PRODUCTION_LIST.md` [DONE]
### Goal
Keep only Sword / Core Duel / Dodge Whoosh / Duel Stamina Heartbeat & Breath / Unarmed Finisher SFX active in `SwordAudioClient.luau`, replace all kitbashed Firearm & Monster SFX (including `MonsterAnimClient` footsteps, `MonsterFocusClient` body/spit hits, and `DownedActionWheelClient` `GunExec`) with dedicated empty `""` `SoundIds` slots that safely no-op until real assets are assigned, and publish the updated `SFX_PRODUCTION_LIST.md` reflecting `[ ] Kosong` status across all non-sword categories.

### Files to Touch
- `src/client/survival/SwordAudioClient.luau`
- `src/client/survival/MonsterAnimClient.luau`
- `src/client/survival/MonsterFocusClient.luau`
- `src/client/survival/DownedActionWheelClient.luau`
- `SFX_PRODUCTION_LIST.md`

## [gemini] 2026-12-06 - Diagnose `rbxassetid://203785492` Studio Warning & Remove Obsolete Server Property-Scan Loop [DONE]
### Goal
Pinpoint the true source of `ContentId: rbxassetid://203785492 failed due to: Asset type does not match requested type - Studio` (confirmed inside the Rojo Studio plugin's `Rojo.Plugin.Assets` `Sounds.Notification = "rbxassetid://203785492"` passed as a raw string to `ContentProvider:PreloadAsync` in `Rojo.Plugin.preloadAssets`, compounded by two installed Rojo plugins: Marketplace `13916111004` + `RojoManagedPlugin.rbxm`) and remove the obsolete `sanitizeBrokenAssetInTree` `pcall` scan loop from `src/server/init.server.luau`.

### Files to Touch
- `src/server/init.server.luau`

## [gemini] 2026-12-06 - Fix R15 Dual-Arm 6-DOF Firearm IK (`0.000` Stud Error) & Re-Bake 10 Blender Firearm Clips with Real R15 RigAttachments [DONE]
### Goal
Fix the live Roblox Studio firearm hand-placement offset diagnosed via MCP telemetry (`leftHandInHandle = (-0.091, -1.290, -0.633)`):
1. **Root Causes Found Live in Studio**:
   - `RightGripAttachment.CFrame` & `LeftGripAttachment.CFrame` already carry `rot = (-90, 0, 0)`, so multiplying `gripAttCF * CFrame.Angles(-math.pi * 0.5, 0, 0)` double-rotated `handleInTorso` by `-180 deg` (sending forward `-Z` offsets straight down `-Y`).
   - `UpperArm` `elA0.Position - shA1.Position` on real R15 rigs is `(+-0.454, -0.964, 0)` (`25.2 deg` lateral offset from `(0, -1, 0)`), which `ProceduralArmIK` previously ignored.
   - `BlockShotgun` and `BlockSMG` stocks floated too far forward (`Z = -1.70`) instead of tucking into the right shoulder pocket (`Z = -0.82`).
2. **Exact Dual-Arm 6-DOF Analytical IK (`ProceduralArmIK.luau`, `ActiveRagdollController.luau`)**:
   - Account for exact `v1 = shA1:PointToObjectSpace(elA0.Position)` and `v2 = elA1:PointToObjectSpace(wrA0.Position)` via orthonormal basis alignment `shCF = mTgt * mArm:Inverse()` in `ProceduralArmIK` (`SolveGripInTorso`, `SolveWorldReach`, `SolveReach`) for `0.00000` stud & `0.000` degree error on any avatar package/scale.
   - Drive both `RightArm` (buttstock tucked into shoulder pocket + 360-deg crosshair convergence) and `LeftArm` (`LeftGripAttachment` locked to exact foregrip / walnut pump forend / pistol under-grip + 2-beat shotgun pump stroke) via `SolveGripInTorso`.
3. **Real R15 `RigAttachment` Blender Re-Bake & Re-Upload (`build_r15_batch3a_firearms.py`, `verify_firearm_clips.py`, `manifest_animations.json`, `WeaponAnimations.luau`)**:
   - Bake all 10 Firearm `.rbxmx` clips using the exact Roblox R15 `RigAttachment` offsets (`shA0 = (+-0.834, 0.728, 0)`, `shA1 = (-+0.454, 0.522, 0)`, `elA0 = (0, -0.442, 0)`, `elA1 = (0, 0.342, 0)`, `wrA0 = (0, -0.663, 0)`, `wrA1 = (0, 0.146, 0)`, `gripAtt = (0, -0.175, 0) * Rx(-90)`), re-upload via `--force-keys all`, and verify live in Studio across `BlockPistol`, `BlockSMG`, and `BlockShotgun`.

### Files to Touch
- `src/shared/ProceduralArmIK.luau`
- `src/shared/ActiveRagdollController.luau`
- `src/server/PistolService.luau`
- `src/client/PistolClient.luau`
- `assets/blender/R15CombatRig/build_r15_batch3a_firearms.py`
- `assets/blender/R15CombatRig/verify_firearm_clips.py`
- `assets/blender/R15CombatRig/manifest_animations.json`
- `src/shared/WeaponAnimations.luau`
- `ASSET_PRODUCTION_LIST.md`
- `docs/HANDOFF.md`

## [gemini] 2026-12-06 - Monster Quadruped Locomotion & Patrol Overhaul (Hyena/Wolf Stalk vs Rhino/Grizzly Lumber + World-Space Foot Pinning 2-Bone IK + 3-Gear Gait + Footfall FX) [DONE]
### Goal
Overhaul `StalkerHound` and `ArmoredBehemoth` walk/trot/gallop locomotion, patrol AI rhythm, and footfall sensory feedback per `/grill-me` and approved `implementation_plan.md`:
1. **Distinct Animal Archetypes, 3-Gear Gait & 2-Bone Leg IK (`ProceduralMonsterAnim.luau`, `SurvivalTypes.luau`)**:
   - Calibrate exact anatomical stride lengths (`3.05 / 5.40 / 9.80` studs for `StalkerHound`, `4.85 / 8.10 / 13.20` studs for `ArmoredBehemoth`) and build separate 3-gear gait curves (`Stalk/Amble Walk` -> `Diagonal Trot / Heavy Canter` -> `Rotary / Bull Gallop`).
   - Author `StalkerHound` Hyena/Wolf Stalk (low predatory head + delayed head-bob, `0.62` duty factor, sinuous S-curve spine, scapula roll) and `ArmoredBehemoth` Rhino/Grizzly Heavy Lumber (`0.70` duty factor, asymmetric impact weight drop, wide grizzly shoulder swagger, heavy pendulum horn head & club tail).
   - Add natural aerial paw droop (`-38..-44 deg` wrist relax on lift-off -> claw spread before impact), dynamic `YawRate` turn spine-bend, alert idle patrol habits (`Sniff` / `HeavyScan`), and analytical 2-bone sagittal leg IK (`SolveLegWorldIK`) respecting bind-pose elbow/stifle geometry.
2. **Client World-Space Foot Pinning, Ground Raycast & Species Footfall FX (`MonsterAnimClient.luau`, `SurvivalClientBootstrap.luau`)**:
   - Pin planted paws in world XZ + ground-raycast Y during stance (`< 0.15 studs/s` slip straight or turning, `>= 0.00` floor clearance, bypassed cleanly on crippled severed-tendon legs) and drive smooth aerial swing arcs to predicted footholds.
   - Fire synchronized 3D footfall audio (reusing `SwordAudioClient.SoundIds` without modifying `SwordAudioClient.luau`), pooled micro dust puffs, and `< 28 studs` `ArmoredBehemoth` subtle camera micro-tremor.
3. **Long Perimeter Patrol Arcs, Smooth Accel/Decel & Joint Clearance (`MonsterConfig.luau`, `MonsterAiService.luau`, `MonsterRigBuilder.luau`)**:
   - Expand `PatrolRadius` (`28 / 32` studs), enforce long `22-42` stud patrol segments (`4-6s` continuous walk), start `1.5-2.5s` `PatrolWaitUntil` + `MonsterPatrolHabit` upon arrival, add smooth acceleration/deceleration, and widen `KneeSocket`/`AnkleSocket` twist clearance (`68 / 56 deg`).

### Files to Touch
- `src/shared/survival/SurvivalTypes.luau`
- `src/shared/survival/MonsterConfig.luau`
- `src/shared/survival/ProceduralMonsterAnim.luau`
- `src/client/survival/MonsterAnimClient.luau`
- `src/client/survival/SurvivalClientBootstrap.luau`
- `src/client/survival/DuelClient.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`
- `src/server/survival/MonsterRigBuilder.luau`
- `src/server/survival/MonsterAiService.luau`

## [gemini] 2026-12-06 - Animation Batch 3A: Firearms R15 (10 Clips + Open Cloud + Hybrid Aim/Reload/Pump IK + Phase SFX & Mag-Drop) [DONE]
### Goal
Produce and wire all 10 Firearm R15 animations end-to-end using the Hybrid Layered Blending + Tactical Polish architecture approved in `/grill-me`:
1. **Blender 5.2 Firearm Suite (`build_r15_batch3a_firearms.py` & `verify_firearm_clips.py`)**:
   - Mount the real `BlockPistol.glb`, `BlockShotgun.glb`, and `BlockSMG.glb` onto the R15 rig at exact `RightGripAttachment * CFrame.Angles(-pi/2, 0, 0) * Tool.Grip:Inverse()` orientation and author 10 non-mirrored 60fps upper-body+pelvis clips (`rbxmx/` + `fbx/` + `batch3a_specs.json`):
     - `Pistol_IdleAim`, `Shotgun_IdleAim`, `SMG_IdleAim` (`1.60s`, `Looped = true`, `Action`)
     - `Pistol_FireRecoil` (`0.22s`), `Shotgun_FirePump` (`0.85s`), `SMG_FireRecoil` (`0.18s`) (`Looped = false`, `Action3`, snappy `emil-design-eng` `ease-out` kick)
     - `Pistol_Reload` (`1.55s`), `Shotgun_Reload` (`2.40s`), `SMG_Reload` (`1.95s`) (`Looped = false`, `Action2`, full mag-out/pouch-reach/mag-in/shell-feed/rack choreography)
     - `Gun_EquipDraw` (`0.35s`, `Looped = false`, `Action2`, origin-aware hip/sling draw)
   - Visually inspect lightweight EEVEE contact sheets (`preview_b3a_idle_fire.png`, `preview_b3a_reloads.png`) and run deterministic FK verification (`10/10 PASS`).
2. **Open Cloud Batch Upload & Registry (`batch_upload_anims.py`, `manifest_animations.json`, `WeaponAnimations.luau`)**:
   - Upload all 10 `.rbxmx` clips via Open Cloud Assets v1 (`55` total unique clips / `90` tracks) and add `GetFirearmIdleClip`, `GetFirearmFireClip`, `GetFirearmReloadClip`, and `GetFirearmEquipClip`.
3. **Hybrid Aim/Reload/Pump Blending + Phase-Synced SFX & Mag-Drop (`ActiveRagdollController.luau`, `PistolClient.luau`, `SwordAudioClient.luau`, `init.client.luau`)**:
   - Layer 1 looped `IdleAim` carry (suppressing stiff `ToolNoneAnim` on LocalPlayer and replicating to Remote Players).
   - Layer 2 `Gun_EquipDraw` and full 3D `Reload` (crosshair arm override yields cleanly during healthy-left-arm reload and initial `0.22s` draw, auto-cancelling immediately if `IsReloading` turns `false` early on Perfect Dodge Tactical Top-Up or unequip; 1-handed reload fallback if left arm is wounded/severed).
   - Layer 3 `FireRecoil` / `Shotgun_FirePump` + LocalPlayer 360-deg crosshair barrel convergence + `ease-out` recoil envelope + physical 2-beat `BlockShotgun` left-arm pump IK slide (`0.26s..0.64s`).
   - Token-guarded mechanical reload SFX (`MagOut`, `MagIn`, `ShellInsert x3`, `Slide/Bolt/Pump Rack`, `GunEquip`), physical falling `Debris` magazine prop on `BlockPistol`/`BlockSMG` `MagOut`, and delayed `BlockShotgun` shell ejection synced to `PumpBack` (`0.36s`).
4. **Verification & Docs (`ASSET_PRODUCTION_LIST.md`, `docs/HANDOFF.md`)**:
   - Run `rojo sourcemap`, `rojo build`, static guardrails, live Roblox Studio check, and 2-axis `code-review` (`Standards` + `Spec`).

### Files to Touch
- `assets/blender/R15CombatRig/build_r15_batch3a_firearms.py` (new)
- `assets/blender/R15CombatRig/verify_firearm_clips.py` (new)
- `tools/roblox-asset-uploader/batch_upload_anims.py`
- `assets/blender/R15CombatRig/manifest_animations.json`
- `src/shared/WeaponAnimations.luau`
- `src/client/survival/SwordAudioClient.luau`
- `src/client/PistolClient.luau`
- `src/server/PistolService.luau`
- `src/client/init.client.luau`
- `src/shared/ActiveRagdollController.luau`
- `ASSET_PRODUCTION_LIST.md`
- `docs/HANDOFF.md`

## [gemini] 2026-12-06 - Update `docs/HANDOFF.md` & Prepare Clean LAN Return Sync Bundle to Laptop [DONE]
### Goal
Update `docs/HANDOFF.md` concisely with the latest PC progress (P0/P1 3D Weapons, Medical Items, Frontier Landmarks, Mutated Gore-Beast + Scrap Armor 17-Part `Humanoid` AJU Monsters, and True Quadruped Walk/Gallop Cycles), verify zero active file claims in `log.md`, package a clean `Test-map-update.zip`, and serve via one-shot PIN-protected LAN HTTP server.

### Files to Touch
- `docs/HANDOFF.md`

## [gemini] 2026-12-06 - Implement True Quadruped Walk & Sprint/Gallop Cycles (Bear/Bison Heavy Gallop + Hound Rotary Gallop + 4-Beat Walk) & Fix RigidityEnabled Speed=0 Bug [DONE]
### Goal
Fix the missing walk/sprint cycles across all monsters and implement authentic quadruped Walk & Gallop cycles matching the 3 reference sheets (`Bear` 12-frame heavy bound, `Hound` 8-frame rotary gallop, `Bison` 14-frame heavy canter/charge):
1. **Fix `RigidityEnabled` Client `Speed = 0` Bug (`MonsterAiService.luau`, `MonsterAnimClient.luau`, `SurvivalTypes.luau`)**:
   - With `AlignPosition.RigidityEnabled = true`, Roblox replicates `AssemblyLinearVelocity = (0, 0, 0)` on Clients, which trapped `MonsterAnimClient` in the `Idle` branch (`moveAmp <= 0.05`) even during `Patrol`, `Chase`, and `34` studs/s `Charging`.
   - Replicate authoritative ground speed (`MonsterMoveSpeed` attribute on monster `Model`) from `MonsterAiService.luau` and combine with multi-frame world displacement on `MonsterAnimClient.luau` so `Walk` (`Patrol`) and `Sprint/Gallop` (`Chase` / `Return` / `Lunging` / `Charging`) always drive at 100% accuracy.
2. **True Keyframed Quadruped Walk & Gallop Cycles (`ProceduralMonsterAnim.luau`, `MonsterRigBuilder.luau`)**:
   - **4-Beat Lateral Walk Cycle (`Patrol`)**: `RL(0.00) -> FL(0.25) -> RR(0.50) -> FR(0.75)` with linear non-slip ground stance, carpal/wrist paw fold during aerial swing, and forward reach plant.
   - **`StalkerHound` 8-Keyframe Rotary Gallop (`Chase` / `Lunging`)**: Modeled directly on the Hound reference sheet (`C-curve` gathered spine + crossed paws under belly -> hind launch -> full airborne Superman extension `+50` deg front / `-48` deg rear -> front strike pull-through) including `RootAnim.Transform` vertical flight arc & body pitch.
   - **`ArmoredBehemoth` 12-Keyframe Heavy Bear/Bison Gallop (`Chase` / `Charging`)**: Modeled directly on the Bear & Bison reference sheets (heavy shoulder hump pitch & vertical bound, front wrist `-58` deg tight tuck under chest during swing, full `-44` deg rear kick-out extension, and low forward-horned head posture).
   - Verify silhouettes directly on `StalkerHound.glb` & `ArmoredBehemoth.glb` vertices via 2D side-profile contact sheet + live Roblox Studio MCP playtest.

### Files to Touch
- `src/shared/survival/SurvivalTypes.luau`
- `src/shared/survival/ProceduralMonsterAnim.luau`
- `src/client/survival/MonsterAnimClient.luau`
- `src/server/survival/MonsterRigBuilder.luau`
- `src/server/survival/MonsterAiService.luau`

## [gemini] 2026-12-06 - Overhaul ArmoredBehemoth Heavy Colossus Animation & Fix Humanoid FallingDown / 180-Deg LookVector Bugs [DONE]
### Goal
Fix the 5 live bugs making `ArmoredBehemoth` animation look unnatural/broken (verified via live Studio MCP telemetry):
1. **Disable `Humanoid` `FallingDown` State Torque (`MonsterRigBuilder.luau`)**:
   - Live Studio telemetry showed `humState = FallingDown, platStand = false`, causing Roblox's C++ `Humanoid` to inject violent trip torques (`hrpLook.Y = +0.963`, pitching the Behemoth `75` deg nose-up into the air!). Disable `FallingDown`/`Ragdoll`/`GettingUp` states and keep `PlatformStand = true` so `AlignPosition`/`AlignOrientation` hold steady horizontal posture in `ActiveWalk` while allowing physical `Stumble` & `FullRagdoll`.
2. **Fix `180`-Deg Reversed `LowerTorso.LookVector` Pitch Feedback (`MonsterAnimClient.luau`)**:
   - `MonsterAnimClient` previously picked `LowerTorso` (which carries `rotFix = CFrame.Angles(0, math.pi, 0)`) instead of `HumanoidRootPart`, inverting `bodyPitch` and folding `Waist` + `Neck` `-66.3` deg downward (`Head` buried at `Y = -3.56` under the floor). Always read orientation & velocity from `HumanoidRootPart` first.
3. **Heavy Colossus Biomechanics & Smooth Pose Blending (`ProceduralMonsterAnim.luau`, `MonsterAnimClient.luau`)**:
   - Give `ArmoredBehemoth` dedicated heavy colossus gait parameters: grounded diagonal march (`+-21` deg hip, `-26` deg knee lift so massive feet track cleanly above floor without kicking `-5.1` studs underground or flailing `+-53` deg), heavy shoulder/pelvis weight roll, composed `Neck` angles (`-14` deg horizontal horn-aim on `Charge` so the `6.8`-stud horned `Comp_HeadPlate` aims straight forward at chest level instead of stabbing into the ground), slower deliberate bull-scrape pawing (`6.2 rad/s` instead of frantic `13.5 rad/s`), and smooth `Lerp` blending across all telegraph <-> locomotion transitions (`0` pose snapping).

### Files to Touch
- `src/shared/survival/ProceduralMonsterAnim.luau`
- `src/client/survival/MonsterAnimClient.luau`
- `src/server/survival/MonsterRigBuilder.luau`
- `src/server/survival/MonsterAiService.luau`

## [gemini] 2026-12-06 - Fix Luau Local `CFrame` Shadowing Typo in `ProceduralMonsterAnim.luau` [DONE]
### Goal
Fix `attempt to index nil with 'Angles'` on `ProceduralMonsterAnim.luau:202` caused by `local flH, flK, flA: CFrame, CFrame, CFrame` declaring local variables named `CFrame = nil` that shadowed the Roblox global `CFrame`.

### Files to Touch
- `src/shared/survival/ProceduralMonsterAnim.luau`

## [gemini] 2026-12-06 - Fix Missing Monster Animation on Client (Shared ProceduralMonsterAnim + Client PreSimulation MonsterAnimClient + Animator Registration & Idle/Walk/Gallop/Telegraph Poses) [DONE]
### Goal
Fix the issue where `StalkerHound` and `ArmoredBehemoth` show no joint animation in Roblox Studio playtests:
1. **Root Cause**: In Roblox Engine, `AnimationConstraint.Transform` is `NotReplicated`. When `IsKinematic = true`, child parts in a server-owned rigid assembly render on each Client using the Client's local `AnimationConstraint.Transform` (which remained `CFrame.identity` without a Client `PreSimulation` stepper and `Humanoid.Animator`), and idle/patrol-wait (`speed == 0`) had near-zero joint motion.
2. **Shared Biomechanical Solver (`src/shared/survival/ProceduralMonsterAnim.luau`)**:
   - Build a unified quadruped `AnimationConstraint.Transform` solver shared by both Server (hitbox sync) and Client (60-240Hz visual animation):
     - **Idle**: Heavy ribcage breathing (`Waist`), predatory left-right head scan & snarl bob (`Neck`), sinuous `Tail` whip-sway, and subtle front-claw weight shift.
     - **Walk / Trot**: Distance-locked 3-segment digitigrade diagonal trot (`FL+RR` / `FR+RL`, `Hip` + `Knee` + `Ankle` swing/lift/pushoff + spine S-bend + head bob + tail counterbalance).
     - **Chase / Gallop / Charge**: Smooth blend into rotary predator gallop with deep spine coil-and-extend and wide stride reach.
     - **Attack Telegraphs (`Melee` / `Charge` / `Spit` / `Lunging` / `Charging`)**: Behemoth front-leg rear-up slam, Hound low pounce coil, Behemoth horn-down front-claw ground pawing, and dorsal acid-spit arch convulsion.
     - **Severed Tendon Drag**: Limp backward hang on `RL` / `RR` when `Comp_LeftLegTendon` / `Comp_RightLegTendon` is broken.
3. **Client `RunService.PreSimulation` Driver (`MonsterAnimClient.luau`, `SurvivalClientBootstrap.luau`) & Server `Animator` Sync (`MonsterRigBuilder.luau`, `MonsterAiService.luau`)**:
   - Add `Animator` inside monster `Humanoid` and match native `*RigAttachment` naming in `MonsterRigBuilder.luau`.
   - Track all `Workspace.SurvivalMonsters` models on the Client in `MonsterAnimClient.luau` and drive `AnimationConstraint.Transform` every `RunService.PreSimulation` frame.
   - Stamp `"Lunging"` / `"Charging"` telegraph states in `MonsterAiService.luau` so pounce and charge animations read clearly.

### Files to Touch
- `src/shared/survival/ProceduralMonsterAnim.luau` (new)
- `src/client/survival/MonsterAnimClient.luau` (new)
- `src/client/survival/SurvivalClientBootstrap.luau`
- `src/client/survival/DuelClient.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`
- `src/server/survival/MonsterRigBuilder.luau`
- `src/server/survival/MonsterAiService.luau`

## [gemini] 2026-12-06 - Fix Monster Scattered/Exploding Parts on Spawn (AJU Attachment ObjectSpace, Self-Calibrating Cloud .glb Alignment, BallSocket Axis Limits, Uniform ActiveWalk Kinematic & Server Network Ownership) [DONE]
### Goal
Fix the live Roblox Studio bug where `StalkerHound` and `ArmoredBehemoth` body parts violently scatter/fly apart upon spawn:
1. **Fix Unparented `Attachment.WorldCFrame` Catapult Bug (`MonsterRigBuilder.luau`)**:
   - Replace `att.WorldCFrame = jointWorldCF` on unparented attachments (`att.Parent == nil`, which assigned world coordinates `(28, 3.5, -88)` / `(0, 5.2, -176)` into local `Attachment.CFrame` and launched parts 176-352 studs apart on Frame 1) with exact algebraic object-space transforms `att0.CFrame = part0.CFrame:ToObjectSpace(jointWorldCF)` and `att1.CFrame = part1.CFrame:ToObjectSpace(jointWorldCF)`.
   - Parent `GoalAttachment` to `Workspace.Terrain` before setting `WorldCFrame`.
2. **Self-Calibrating Multi-Part `.glb` Orientation & Pivot Alignment (`MonsterRigBuilder.luau`)**:
   - Auto-detect whether Open Cloud's glTF importer rotated the multi-part `.glb` `180` deg around `+Y` (`rawForward.Z > 0`) or kept `-Z` forward (`rawForward.Z <= 0`) directly from `rawUT` vs `rawLT`, and transform every part via `spawnCF * rotFix * rawOriginCF:ToObjectSpace(part.CFrame)` for `0.000`-stud bind-pose accuracy.
3. **Correct `BallSocketConstraint` Pitch/Cone Limits, Pairwise No-Collision & Uniform `ActiveWalk` `IsKinematic = true` (`MonsterRigBuilder.luau`, `MonsterAiService.luau`)**:
   - Align `BallSocketConstraint` `TwistLowerAngle..TwistUpperAngle` (`+X` sagittal pitch axis) with leg/spine stride pitch and keep tight lateral `UpperAngle` cones so constraints never fight `PreSimulation` `Transform`.
   - Keep intact joints `IsKinematic = true` in healthy `ActiveWalk` (switching `IsKinematic = false` on severed-tendon crippled legs, all non-Root joints in `Stumble`, and `Enabled = false` in `FullRagdoll`), add full pairwise `NoCollisionConstraint`s across all monster body parts, zero initial velocities, and pin server physics ownership (`SetNetworkOwner(nil)`) after parenting to `Workspace`.

### Files to Touch
- `src/server/survival/MonsterRigBuilder.luau`
- `src/server/survival/MonsterAiService.luau`

## [gemini] 2026-12-06 - Overhaul Monsters: Mutated Gore-Beast + Scrap Armor + Humanoid 17-Part AJU Active Ragdoll & Stumble [DONE]
### Goal
Overhaul `StalkerHound` and `ArmoredBehemoth` per approved `implementation_plan.md` into terrifying organic Mutated Gore-Beasts armored in bolted rusted scrap metal, powered by a real `Humanoid` + 17-part articulated AJU physics rig (`0 Motor6D`, `0 .C0/.C1`, `0 HumanoidRootPart.Anchored = true`) capable of physical Stumble, limp severed-tendon leg dragging, and FullRagdoll collapse/corpse physics:
1. **Blender 5.0 Mutated Gore-Beast + Scrap Armor Generator (`assets/blender/Monsters/build_monsters_hzd.py`)**:
   - Build `MutantBeast_Albedo.png` (`512x512` RGB: scarred dark crimson-charcoal muscle hide, blood-stained pale bone/ribs/fangs, rusted scrap iron, leather/chain bindings, pulsing crimson bio-core, veined toxic-green acid sacs, glowing cyan mutated sinew).
   - Sculpt 17 anatomical body meshes per beast (`UpperTorso`, `LowerTorso`, `Head` with gaping fanged maw & tusks, `OpticVisor` multi-eye predator glare, `Tail` spiked whip/mace, and 4 quadruped digitigrade clawed legs @ 3 segments each: `FL/FR/RL/RR` `UpperLeg`, `LowerLeg`, `Foot`) + all 6 `StalkerHound` `Comp_*` & 8 `ArmoredBehemoth` `Comp_*` scrap-armor/organ meshes + exact joint pivot manifest `monsters_metrics.json`.
   - Render & inspect EEVEE visual QA previews, upload `MutantBeast_Albedo.png`, `StalkerHound.glb`, and `ArmoredBehemoth.glb` to Roblox Open Cloud, and update `src/shared/WeaponAssets.luau`.
2. **Humanoid + 17-Part AJU Active Ragdoll & Stumble Rig (`MonsterRigBuilder.luau`, `MonsterComponentService.luau`, `MonsterAiService.luau`)**:
   - Add real `Humanoid` (`BreakJointsOnDeath = false`, `RequiresNeck = false`, `EvaluateStateMachine = false`, synced HP) + unanchored `HumanoidRootPart` driven by `AlignPosition` + `AlignOrientation` against a `Workspace.Terrain` goal attachment.
   - Connect all 16 anatomical joints (`Root`, `Waist`, `Neck`, `TailJoint`, and 12 `Hip/Knee/Ankle` leg joints) with `AnimationConstraint` + `BallSocketConstraint` + `NoCollisionConstraint` (`0 Motor6D`), driving 3-segment quadruped gait in `RunService.PreSimulation`, softening individual rear leg joints when `LegTendon` snaps so crippled legs physically drag, entering physical `Stumble` + `part.Mass` impulse on Core Crit / Armor Tear / Acid Detonation / Heavy Hit, and entering pure `FullRagdoll` on Tendon Collapse (with recovery) and Death (ragdoll corpse for Hold-E Carve).
3. **Cross-System Humanoid Guards (`init.client.luau`, `MeleeService.luau`, `DuelClient.luau`, `DuelCombatService.luau`)**:
   - Guard human R15 `Humanoid` observers, melee human limb targeting, and 3-direction sword Duel Lock-On with `IsMonster ~= true` so quadruped monsters keep HZD component combat & Hunt HUD intact.

### Files to Touch
- `assets/blender/Monsters/build_monsters_hzd.py`
- `src/shared/WeaponAssets.luau`
- `src/server/survival/MonsterRigBuilder.luau`
- `src/server/survival/MonsterComponentService.luau`
- `src/server/survival/MonsterAiService.luau`
- `src/client/init.client.luau`
- `src/server/survival/MeleeService.luau`
- `src/client/survival/DuelClient.luau`
- `src/server/survival/DuelCombatService.luau`
- `ASSET_PRODUCTION_LIST.md`

## [gemini] 2026-12-06 - Fix Finisher Ragdoll, Server Destroy Nil-Clear & Tactical 2-Handed Shooting Stance + Animation Batch 2 (4 Dodge Rolls + 7 Finishers = 16 Tracks) [DONE]
### Goal
Fix the 3 live playtest bugs first, then execute full end-to-end production of Animation Batch 2 (4 Stage 2 Evasive Rolls + 7 Remaining Finishers):
1. **Fix Post-Finisher Self-Ragdoll (`ActiveRagdollController.luau`)**:
   - Exempt `self.FinisherActive` inside `_evaluateOverLean` (resetting `OverLeanElapsed` & `SupportFailureElapsed`), and grant `PostRecoveryGraceTimer` (`0.65s`) on both finisher start and finisher completion so deep finisher crouch/lean fade-out never triggers `FullRagdoll`.
   - Also exempt `DodgeRoll_*` active dive-roll tracks inside `_evaluateOverLean` so full-body somersault rolls never trip balance collapse!
2. **Fix Server `table.clear` Nil Crash (`ActiveRagdollController.luau`)**:
   - Guard every `table.clear(...)` and table iteration inside `Destroy()`, `_stopBlenderStanceLayer()`, and `_restoreRelaxedBallSockets()` against `nil` so server NPC cleanup / double-destroy is 100% crash-proof.
3. **Fix Firearm Shooting Pose, Inverted Elbow Recoil, 2-Handed Foregrip Support & ADS Framing (`ActiveRagdollController.luau`, `SmoothCameraController.luau`, `PistolClient.luau`)**:
   - Fix inverted elbow hyperextension (`-0.22 * recoilEnv` -> positive anatomical flexion `+elbowFlex + 0.30 * recoilEnv`), tuck the shooting arm into a natural bent-elbow shoulder-pocket / Weaver stance (`T_wr = (T_sh * T_el):Inverse() * R_aim` preserving 100% crosshair barrel convergence while dropping the bulky right elbow below the sightline), add bladed `Waist` combat turn + analytical 2-bone `ProceduralArmIK` Left-Arm support grip onto Shotgun pump / SMG foregrip / Pistol under-grip (automatically falling back to 1-handed when left arm is wounded/severed, plus reload motion on `IsReloading`), release firearm `BulletTouchedJoints` cleanly on unequip, tune ADS shoulder camera framing to clear bulky R15 armor, and eject brass/shotgun shells from the receiver port instead of inside the fist.
4. **Animation Batch 2 Production (`build_r15_batch2_finishers_rolls.py`, `verify_blade_arcs.py`, `batch_upload_anims.py`, `manifest_animations.json`, `WeaponAnimations.luau`, `ActiveRagdollController.luau`)**:
   - Author 11 new R15 clips (`16` `.rbxmx` tracks at 60fps): 4 Stage 2 Long Evasive Rolls (`DodgeRoll_Left/Right/Forward/Back`, `0.44s`, `Action2`) + 7 Remaining Finishers (`Finisher_BladeImpale` R+L, `Finisher_BladeTripleSlash` R+L, `Finisher_BladeGuillotine` R+L, `Finisher_BladePommelCleave` R+L, `Finisher_UnarmedDoubleStomp`, `Finisher_UnarmedPuntKick`, `Finisher_GunExec` R+L, `Action4` synced 1:1 with `MedicalConfig.FinisherSpecs`).
   - Verify blade finisher arcs via `verify_blade_arcs.py`, render & visually inspect EEVEE contact sheets, batch-upload all 16 tracks via Open Cloud, add `GetDodgeRollClip` to `batch_upload_anims.py` / `WeaponAnimations.luau`, wire Stage 2 `DodgeRoll_*` & all 8 `Finisher_*` clips in `ActiveRagdollController.luau`, update `ASSET_PRODUCTION_LIST.md` & `docs/HANDOFF.md`, and run Rojo + guardrail checks.

### Files to Touch
- `src/shared/ActiveRagdollController.luau`
- `src/client/SmoothCameraController.luau`
- `src/client/PistolClient.luau`
- `tools/roblox-asset-uploader/batch_upload_anims.py`
- `assets/blender/R15CombatRig/build_r15_batch2_finishers_rolls.py` (new)
- `assets/blender/R15CombatRig/verify_blade_arcs.py`
- `assets/blender/R15CombatRig/manifest_animations.json`
- `src/shared/WeaponAnimations.luau`
- `ASSET_PRODUCTION_LIST.md`
- `docs/HANDOFF.md`

## [gemini] 2026-12-06 - Complete Whip-Snap & Pronation Overhaul (Remaining 18 Melee/Duel/Finisher Clips = 36 Tracks) + [DEBUG-ANIM] Cleanup [DONE]
### Goal
Roll out the verified radioulnar pronation/supination (`RWristYaw`) + ulnar whip-snap (`RWristPitch`) + 60fps kinetic-chain formula across all 18 remaining blade attack/finisher clips (`36` Open Cloud R/L tracks) and remove temporary `[DEBUG-ANIM]` instrumentation:
1. Extend `assets/blender/R15CombatRig/verify_blade_arcs.py` to cover all **22 blade attack/finisher clips (`44` R/L `.rbxmx` files)** including 360-degree flat-plane `FreeFlow_HeavyWhirlwind`, rising/falling forehands & backhands, deep `-36..-62` deg overhead slams (`FreeFlow_HeavySlam`, `JumpPlunge`, `DuelAttack_Top_1/2/3/Heavy`), `DuelRiposte_Light/Heavy`, and crouched neck-plane `Finisher_BladeDecap`.
2. Build `assets/blender/R15CombatRig/build_r15_whip_all_remaining.py` authoring all 18 clips (`36` `.rbxmx` + `.fbx` + `batch1_whip_remaining_specs.json`) and rendering 3 third-person Studio-angle EEVEE contact sheets (`preview_whip_freeflow_specials_tps.png`, `preview_whip_duel_light_tps.png`, `preview_whip_duel_heavy_riposte_tps.png`) for visual inspection.
3. Upload all 36 refreshed `.rbxmx` tracks to Roblox Open Cloud via `batch_upload_anims.py --force-keys all`, updating `manifest_animations.json` and regenerating `src/shared/WeaponAnimations.luau`.
4. Clean up temporary `[DEBUG-ANIM]` instrumentation (`_logBlenderAnimDiag` & `BlenderDiagLogged`) in `src/shared/ActiveRagdollController.luau`, then run Rojo sourcemap/build and full guardrail checks.

### Files to Touch
- `assets/blender/R15CombatRig/verify_blade_arcs.py`
- `assets/blender/R15CombatRig/build_r15_whip_all_remaining.py` (new)
- `assets/blender/R15CombatRig/manifest_animations.json`
- `src/shared/WeaponAnimations.luau`
- `src/shared/ActiveRagdollController.luau`

## [gemini] 2026-12-06 - P0 & P1 3D Model Production Suite (Batch 1 Firearms, Batch 2 HZD Monsters + 16 Parts, Batch 3 Medical & Frontier Landmarks) [DONE]
### Goal
Execute full end-to-end 3D model production for all P0 & P1 3D assets in `ASSET_PRODUCTION_LIST.md` per `/grill-me` alignment (`blender-pro-studio` Blender 5.0 Headless + `512x512` RGB Albedo Atlas + EEVEE visual QA + Open Cloud upload + strict AJU Luau wiring):
1. **Shared Loader & Asset Registry (`WeaponAssets.luau`, `CloudModelLoader.luau`)**:
   - Centralize deduplicated `InsertService:LoadAsset` + standalone Albedo `Decal` (`decal.Texture` -> `MeshPart.TextureID`, zero `SurfaceAppearance.ColorMap` read) so weapons, monsters, drops, medical props, and world landmarks share one battle-tested loader.
2. **Batch 1 - 3 P0 Firearms (`BlockPistol`, `BlockShotgun`, `BlockSMG`)**:
   - Build Scrap-Tactical Hybrid semi-auto sidearm (`BlockPistol`), full-stock breacher pump shotgun with side shells (`BlockShotgun`), and box-receiver curved-mag SMG with foregrip & folding wire stock (`BlockSMG`) + `Firearms_Albedo.png` (`512x512` RGB), verify EEVEE contact sheet, upload to Open Cloud, and wire into `PistolService.luau` preserving exact `Handle` + `MuzzlePoint` `Attachment`.
3. **Batch 2 - 2 P0 HZD Pure-Machine Monsters + 14 Destructible Components + 2 P1 Carve Props**:
   - Build multi-object articulated `StalkerHound` (Base Rig + 6 `Comp_*` meshes) and `ArmoredBehemoth` (Base Rig + 8 `Comp_*` meshes including horned `Comp_HeadPlate`) with Tactical Subtle Glow weakpoints, plus `StalkerSinew_T1` & `BehemothCoreShard_T2` carve props + `Monsters_Albedo.png`, verify EEVEE renders, upload to Open Cloud, and wire into `MonsterRigBuilder.luau` & `MonsterComponentService.luau` preserving full procedural `ApplyPose` articulation, Focus Scan `[C]`, and physical armor tear-off (`0 Motor6D`).
4. **Batch 3 - 3 P1 Medical Items & 2 P1 Frontier Landmarks**:
   - Build `Bandage`, `Splint`, `FieldMedkit` (`MedicalGear_Albedo.png`) + `IronWallGate` (open blast-doors + guard barricades) & `WatchtowerPost_Gate` (`FrontierFort_Albedo.png`), verify EEVEE renders, upload to Open Cloud, wire hand-held heal props + Safe Shelter medical table display into `MedicalService.luau` & `SandboxWorldBuilder.luau`, update `ASSET_PRODUCTION_LIST.md`, and run Rojo + guardrail verification.

### Files to Touch
- `src/shared/WeaponAssets.luau`
- `src/server/survival/CloudModelLoader.luau` (new)
- `assets/blender/Firearms/build_firearms_p0.py` (new)
- `src/server/PistolService.luau`
- `assets/blender/Monsters/build_monsters_hzd.py` (new)
- `src/server/survival/MonsterRigBuilder.luau`
- `src/server/survival/MonsterComponentService.luau`
- `assets/blender/PropsAndWorld/build_medical_and_world_p1.py` (new)
- `src/server/survival/MedicalService.luau`
- `src/server/survival/SandboxWorldBuilder.luau`
- `ASSET_PRODUCTION_LIST.md`

## [gemini] 2026-12-06 - Whip-Snap & Forearm Pronation Overhaul (4 Pilot Clips: FreeFlow Slash 1-3 & Duel Right 1) [DONE]
### Goal
Fix the vertical-candle blade posture and weak swing momentum visible in live Studio playtesting across 4 sample melee clips first (`FreeFlow_Slash_1`, `FreeFlow_Slash_2`, `FreeFlow_Slash_3`, `DuelAttack_Right_1`, R + L = 8 Open Cloud tracks) per `/grill-me` alignment:
1. Build deterministic 3D `.rbxmx` blade-kinematics test harness (`assets/blender/R15CombatRig/verify_blade_arcs.py`) verifying forward tip reach, 25-35 deg diagonal side-slash planes, -40..-55 deg below-waist overhead chop depth (floor-safe), edge-to-velocity alignment (`dot >= 0.65`), and whip speed (`>= 26` studs/s).
2. Upgrade R15 pose solver & curve builder (`build_r15_pilot_anims.py` + `build_r15_pilot4_whip.py`) with true forearm pronation/supination (`RWristYaw`), wrist radial-cock -> ulnar-whip snap (`RWristPitch`), hip-leads-shoulder-leads-wrist kinetic chain lag, and explosive whip F-Curve sampling so momentum drives right through impact without premature Bezier braking.
3. Render 3rd-person Studio-camera EEVEE contact sheets (`preview_whip_pilot4_tps.png` + `preview_whip_pilot4_front.png`) matching the exact in-game camera angle for visual verification before upload.
4. Add `--force-keys` support to `tools/roblox-asset-uploader/batch_upload_anims.py`, upload the 8 refreshed `.rbxmx` tracks to Roblox Open Cloud, regenerate `src/shared/WeaponAnimations.luau`, and rebuild Rojo (`Test-map.rbxl`).

### Files to Touch
- `assets/blender/R15CombatRig/verify_blade_arcs.py` (new)
- `assets/blender/R15CombatRig/build_r15_pilot4_whip.py` (new)
- `tools/roblox-asset-uploader/batch_upload_anims.py`
- `assets/blender/R15CombatRig/manifest_animations.json`
- `src/shared/WeaponAnimations.luau`

## [gemini] 2026-12-06 - PC Migration Project Brain (AGENTS.md & docs/HANDOFF.md) + LAN Transfer Bundle [DONE]
### Goal
Prepare the repository for seamless transfer to the user's new PC Antigravity environment over local WiFi LAN:
1. Create project-level `AGENTS.md` (auto-loaded by Antigravity on every chat) encoding architecture, AJU `AnimationConstraint` rules, guardrails, Blender 5.2 + Open Cloud + Rojo pipeline, and multi-agent protocol.
2. Create `docs/HANDOFF.md` capturing exact progress, live Master Plan Batch 1-3, Open Cloud asset registry, reference to `ASSET_PRODUCTION_LIST.md`, pending `[DEBUG-ANIM]` cleanup, and new-PC tool/env setup checklist.
3. Package two credential-free transfer zips (`antigravity-brain.zip` + `Test-map-project.zip`) with SHA-256 verification and serve via one-shot PIN-protected LAN HTTP server.

### Files to Touch
- `AGENTS.md` (new)
- `docs/HANDOFF.md` (new)

## [gemini] 2026-12-06 - Fix Root/Mixed-Kinematic Lockup, Improved AnimationConstraint Beta Over-Damping & NPC Double-Animator Conflict [DONE]
### Goal
Fix the 5 verified root causes holding back Blender R15 combat animations in Roblox Studio (confirmed via live `[DEBUG-ANIM]` `betaDamp=true` output + official Roblox Improved `AnimationConstraint` specification):
1. **Disable Mixed-Kinematic CombatActivePhysics & Recalibrate Beta Soft-Constraint Units (`RagdollConfig.luau`, `ActiveRagdollController.luau`)**:
   - In Roblox's Improved `AnimationConstraint` Beta (`betaDamp=true`), `AngularStrength`/`LinearStrength` are normalized natural frequencies (`f/60`, default `1.0`) and `AngularDamping`/`LinearDamping` are dimensionless damping ratios (`1.0` = critical damping, `>1.0` = overdamped). Previous values (`4800`/`85` and `100000`/`450`) made joints 55x-85x overdamped like concrete, and mixing `Root.IsKinematic=true` with `Core/UpperLimbs.IsKinematic=false` triggers AJU's mixed-chain interpolation lockup.
   - Set `CombatActivePhysics.Enabled = false` so healthy `ActiveWalk` combat keeps uniform `IsKinematic = true` across `Root -> Core -> UpperLimbs -> LowerLimbs` (1:1 crisp Blender fidelity, while `Stumble`/`FullRagdoll`/wounded arms keep full active ragdoll physics), recalibrate `CombatActivePhysics` to true normalized Beta units (`1.25/0.95`, `1.15/0.88`, `1.0/1.0`), and stop `_writeConstraintTuning` from clamping `LinearDamping` up to `10.0` when `BetaSupport` is true.
2. **Stop `_stepActiveWalkMotion` from Writing `Root`/`Waist`/`Neck` `Transform` Over Blender (`ActiveRagdollController.luau`)**:
   - Return early and clear stale `LastWrittenTransform`/`LastAppliedOffset` on `Root`/`Waist`/`Neck` whenever Blender tracks drive the rig.
3. **Fix NPC Client Observer Double-Animator & `Core=1000` Priority + `SetDuelState(false)` Guard (`ActiveRagdollController.luau`)**:
   - Guard `_stepBlenderMeleeStanceLayer` on `not self.IsLocalOwner` so Client Observers of `ServerNPC`s never kill Server-replicated stance tracks or double-play local duplicates; exclude `Enum.AnimationPriority.Core` (`1000`) in `_hasAnyBlenderCombatTrackPlaying`; and guard `SetDuelState(false)` with `wasDuelLocked` so Free-Flow swings / Quick Dodges are never cancelled.
4. **Upgrade Temporary `[DEBUG-ANIM]` Telemetry (`ActiveRagdollController.luau`)**:
   - Log live `rootKin`/`waistKin`/`rShKin`, `rootT`/`rShT` (`Transform` angles) vs `rShW` (actual world attachment angle), and `tPos` to mathematically verify 1:1 tracking in Studio before cleanup.

### Files to Touch
- `src/shared/RagdollConfig.luau`
- `src/shared/ActiveRagdollController.luau`

## [gemini] 2026-12-06 - Phase 2C: Frame-0 Telegraph Aim Lock, PC Multi-Input Dodge & 2-Stage Evasive Roll Combo [DONE]
### Goal
Address playtest feedback on monster aim fairness and richer PC dodge controls:
1. **Strict Frame-0 Telegraph Aim Lock (`MonsterAiService.luau`, `MonsterTelegraphClient.luau`)**:
   - Lock monster `Yaw`, `LungeDir`, and `LockedSpitPos` immediately at `t = 0` upon entering `TelegraphMelee`, `TelegraphCharge`, or `TelegraphSpit` (`Locked = true` from frame 0) so monsters never rotate or drag ground outlines mid-windup.
2. **2-Stage Dodge Combo & Perfect Dodge Counter Bonus (`DuelConfig.luau`, `DuelCombatService.luau`, `PistolService.luau`, `MeleeService.luau`, `ActiveRagdollController.luau`, `ProceduralMeleeAnim.luau`)**:
   - Stage 1 = Quick Sidestep (`0.34s`, `24` studs/s, `14` stamina); pressing Dodge again inside `0.22s..0.78s` chains into Stage 2 = **Long Evasive Roll/Dive** (`0.44s`, `36` studs/s, `22` stamina, `0.38s` i-frames, deeper tuck-and-roll animation).
   - Perfect Dodge vs Monster grants tactical instant gun magazine top-up (`+40%` mag, cancels reload via `PistolService.TacticalTopUpMagazine`) and `25%` faster melee counter swing cooldown during `PerfectDodgeUntil`.
3. **PC Multi-Input Dodge, Roll Audio/VFX & HUD (`QuickDodgeClient.luau`, `DuelClient.luau`, `init.client.luau`, `SwordAudioClient.luau`, `MonsterHudClient.luau`, `SurvivalClientBootstrap.luau`)**:
   - Enable `LeftShift` + `LeftControl` + `Double-Tap W/A/S/D` (`<= 0.24s`) on PC (plus Mobile `DODGE` tap-chain), distinct Stage 2 roll whoosh + double dust burst, and updated `EVADED | +25% DMG & FAST COUNTER` HUD badge.

### Files to Touch
- `src/shared/survival/DuelConfig.luau`
- `src/server/survival/MonsterAiService.luau`
- `src/server/survival/DuelCombatService.luau`
- `src/server/PistolService.luau`
- `src/server/survival/MeleeService.luau`
- `src/shared/ActiveRagdollController.luau`
- `src/shared/survival/ProceduralMeleeAnim.luau`
- `src/client/survival/MonsterTelegraphClient.luau`
- `src/client/survival/QuickDodgeClient.luau`
- `src/client/survival/DuelClient.luau`
- `src/client/init.client.luau`
- `src/client/survival/SwordAudioClient.luau`
- `src/client/survival/MonsterHudClient.luau`
- `src/client/survival/SurvivalClientBootstrap.luau`
- `src/client/survival/DuelClient.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`

## [gemini] 2026-12-06 - Fix Stuck/Held-Back Blender Combat Animations (Critical Damping, AJU BallSocket Limits, ToolNone Conflict, Preload & Length Guard) [DONE]
### Goal
Fix the 4 root causes making Blender combat animations feel held back or fail to play cleanly in Studio:
1. Recalibrate `RagdollConfig.CombatActivePhysics` damping from molasses-overdamped (`260/360`, `LinearDamping=2000`) to realistic R15 critical damping (`Core: 85`, `UpperLimbs: 55`, `LinearDamping: 450/400`) with firm torque (`14000`/`11000`).
2. Temporarily relax `LimitsEnabled` on `Core`/`UpperLimbs` AJU `BallSocketConstraint`s only during active `CombatActivePhysics` (restoring exact original `LimitsEnabled` on exit / `Stumble` / `FullRagdoll`) so ragdoll angle clamps never block wide sword windups.
3. Keep `Animation` instances alive in `AJU_BlenderAnims` folder under `Animator` (stop destroying mid-load), preload via `ContentProvider:PreloadAsync`, require `track.Length > 0.01` before suppressing procedural fallback, and stop competing default `ToolNoneAnim` (`Action`) tracks while holding the blade.
4. Add lightweight once-per-clip `[DEBUG-ANIM]` diagnostic print to confirm `Length`, `WeightCurrent`, and competing tracks live in Studio Output.

### Files to Touch
- `src/shared/RagdollConfig.luau`
- `src/shared/ActiveRagdollController.luau`

## [gemini] 2026-12-06 - Batch 1: Full Blender 5.2 Core Duel + Free-Flow Melee Animations (31 Unique / 58 Uploads) + Layered Animator Motion Blending [DONE]
### Goal
Execute Batch 1 of approved `implementation_plan.md` (Core Duel + Free-Flow Melee Combat):
1. Build modular headless Blender 5.2 generator (`assets/blender/R15CombatRig/build_r15_batch1_melee.py`) reusing exact 1:1 R15 axis-identity + `ScrapCleaverBlade.glb` rig to author 31 new unique Scrap-Brawler 1-Hand animations (58 `.rbxmx` clips with R/L auto-mirror for armed clips, 1 version for 4-dir dodges, plus `.fbx` backups, `R15Batch1Melee.blend`, and 3 EEVEE contact sheets for visual QA):
   - Duel Guards (Looped, 3 x 2 = 6): `DuelGuard_Top`, `DuelGuard_Left`, `DuelGuard_Right`
   - Duel Light/Chain Attacks (8 x 2 = 16, complementing pilot `DuelAttack_Right_1`): `DuelAttack_Right_2/3`, `DuelAttack_Left_1/2/3`, `DuelAttack_Top_1/2/3`
   - Duel Heavy Dedicated (3 x 2 = 6): `DuelAttack_Top_Heavy`, `DuelAttack_Left_Heavy`, `DuelAttack_Right_Heavy`
   - Duel Ripostes (2 x 2 = 4): `DuelRiposte_Light`, `DuelRiposte_Heavy`
   - Duel Reactions (3 x 2 = 6): `DuelReact_BlockRecoil`, `DuelReact_ParryDeflect`, `DuelReact_ParriedStagger`
   - Universal 4-Dir Dodges (4 x 1 = 4): `DuelDodge_Left`, `DuelDodge_Right`, `DuelDodge_Back`, `DuelDodge_Forward`
   - Free-Flow Locomotion (Looped, 2 x 2 = 4): `Melee_IdleGuard`, `Melee_RunSprint`
   - Free-Flow Attacks (7 x 2 = 14): `FreeFlow_Slash_1/2/3`, `FreeFlow_RunningSlash`, `FreeFlow_JumpPlunge`, `FreeFlow_HeavySlam`, `FreeFlow_HeavyWhirlwind`
2. Build resumable Open Cloud batch uploader (`tools/roblox-asset-uploader/batch_upload_anims.py`) with persistent `manifest_animations.json`, upload all 58 `.rbxmx` clips (`Approved`/`Active`), and generate full `src/shared/WeaponAnimations.luau`.
3. Upgrade `src/shared/ActiveRagdollController.luau` with Layered Roblox `Animator` Motion Blending:
   - Layer 1 (`Action`, Looped): real-time `AdjustWeight` 3-way `DuelGuard_Top/Left/Right` blend + `Melee_IdleGuard`/`Melee_RunSprint` speed blend + automatic R/L `MeleeHand` crossfade.
   - Layer 2 (`Action2`): `DuelReact_*` & 4-dir `DuelDodge_*` (also accepting `"Forward"` for Monster Quick Dodge).
   - Layer 3 (`Action3`): All Duel Light/Heavy/Riposte & all 7 Free-Flow attacks with `AdjustSpeed` auto-sync, freeze-frame Hit-Stop (`AdjustSpeed(0)`), and AJU Overdamped Heavy Realism (`CombatActivePhysics`).

### Files to Touch
- `assets/blender/R15CombatRig/build_r15_batch1_melee.py` (new)
- `tools/roblox-asset-uploader/batch_upload_anims.py` (new)
- `src/shared/WeaponAnimations.luau`
- `src/shared/ActiveRagdollController.luau`

## [gemini] 2026-12-06 - Phase 1 Pilot: Blender 5.2 R15 Animation + AJU Overdamped Active-Physics & Native Motion Blending [DONE]
### Goal
Execute approved `implementation_plan.md` (Pilot End-to-End: Scrap-Brawler 1-Hand `Finisher_BladeDecap` & `DuelAttack_Right_1` with Auto-Mirror R/L = 4 clips):
1. Build headless Blender 5.2 R15 Combat Rig & animator (`assets/blender/R15CombatRig/build_r15_pilot_anims.py`) mounting `ScrapCleaverBlade.glb` at exact Roblox `RightGripAttachment * Tool.Grip:Inverse()`, authoring 60fps Bezier clips (`Finisher_BladeDecap_R/L` @ `1.24s`, `DuelAttack_Right_1_R/L` @ `0.90s`), exporting `.rbxmx` (`KeyframeSequence` + `KeyframeMarker`), `.fbx` backup, `R15CombatRig.blend`, and EEVEE contact sheets (`preview_decap_strip.png`, `preview_duel_right_strip.png`).
2. Extend `tools/roblox-asset-uploader/upload_asset.py` for `.rbxmx` (`assetType = "Animation"`, `model/x-rbxm`) and upload all 4 pilot clips to Roblox Open Cloud (`Approved`).
3. Create `src/shared/WeaponAnimations.luau`, add `CombatActivePhysics` (Overdamped Heavy Realism upper-body AJU preset) to `src/shared/RagdollConfig.luau`, and integrate native `Animator` Motion Blending + `track:AdjustSpeed` sync + hit-stop freeze + R/L `MeleeHand` mirror selection + procedural fallback into `src/shared/ActiveRagdollController.luau`.

### Files to Touch
- `assets/blender/R15CombatRig/build_r15_pilot_anims.py` (new)
- `tools/roblox-asset-uploader/upload_asset.py`
- `src/shared/WeaponAnimations.luau` (new)
- `src/shared/RagdollConfig.luau`
- `src/shared/ActiveRagdollController.luau`

## [gemini] 2026-12-06 - Fix Gray ScrapCleaverBlade Mesh by Wiring Approved Standalone Open Cloud Albedo Decal to MeshPart.TextureID [DONE]
### Goal
Fix the gray appearance of `ScrapCleaverBlade` (`96378223391388`) caused by Roblox Open Cloud `.glb` `SurfaceAppearance` `TexturePack` failures overriding `MeshPart.TextureID`:
1. Register standalone Open Cloud `Approved` Albedo Decal `ScrapCleaverBlade_AlbedoDecal = 108430737952415` (`ScrapCleaverBlade_Albedo.png`) in `src/shared/WeaponAssets.luau`.
2. In `src/server/survival/MeleeService.luau`, resolve `decal.Texture` (`rbxassetid://<ImageId>`, normal script-readable, zero Plugin capability required) via cached `InsertService:LoadAsset` (+ `AssetService:LoadAssetAsync` fallback), strip the flaky Open Cloud `SurfaceAppearance` child when the Albedo image resolves, and apply `part.TextureID` + `Color3.fromRGB(255, 255, 255)` + `Enum.Material.SmoothPlastic` (`Reflectance = 0.06`) so every atlas color (razor steel edge, dark gunmetal body, rust spine, woven brown leather grip, brass bolts) renders cleanly.

### Files to Touch
- `src/shared/WeaponAssets.luau`
- `src/server/survival/MeleeService.luau`

## [gemini] 2026-12-06 - Phase 2B: Monster Telegraph Cues (Opsi C Full Hybrid) & Universal Quick Dodge [DONE]
### Goal
Implement approved `implementation_plan.md` (applying `emil-design-eng` + `ui-ux-craft`), plus fix positional `MonsterEvent` & `MonsterStaggeredUntil` epoch sync discovered during pre-edit inspection:
1. **Shared Contracts & Timing (`MonsterConfig.luau`, `SurvivalTypes.luau`, `DuelConfig.luau`)**:
   - Tactical readable windups (`StalkerHound`: Melee `0.72s`, Spit `0.88s`; `ArmoredBehemoth`: Melee `0.95s`, Charge `1.15s`, Spit `0.92s`), `DodgeFlashWindowSec = 0.25s`, `QuickDodgeIFrameSec = 0.34s`, `PerfectDodgeBuffDurationSec = 2.5s`, `PerfectDodgeBonusMult = 1.25x`, `"TelegraphCancel"` & `"PerfectDodge"` event kinds, `PerfectDodgeUntil` attribute, and `"Forward"` in `DuelDodgeDir`.
2. **Server Authority (`DuelCombatService.luau`, `MonsterComponentService.luau`, `MonsterAiService.luau`)**:
   - Unified `QuickDodge` on `DuelAction` sharing `DuelStamina`, `IsDodgeIFrameActive(char, extraGraceSec?)`, `+25%` Damage & Tear buff during `PerfectDodgeUntil`, fix `MonsterStaggeredUntil` `GetServerTimeNow()` sync, mid-windup aim lock on Charge (`55%`) & Acid Spit (`45%`), rich `"Telegraph"` + `"TelegraphCancel"` broadcasts, physical coil-back/pawing/lunge rig poses, and server-authoritative Perfect Dodge detection on Melee/Lunge/Slam/Charge/Spit impacts.
3. **Physics & Client Cues (`ActiveRagdollController.luau`, `SwordAudioClient.luau`, `MonsterFocusClient.luau`, `MonsterTelegraphClient.luau`, `MonsterHudClient.luau`, `QuickDodgeClient.luau`, `MobileControlsClient.luau`, `SurvivalClientBootstrap.luau`)**:
   - Add `"Forward"` dodge dash vector in `ActiveRagdollController`, `PlayMonsterDodgeFlash` & `PlayPerfectDodge` SFX, align `MonsterFocusClient` to positional `MonsterEvent` wire format, build `MonsterTelegraphClient` Full Hybrid 3D world-space cues (slim Melee lunge lane / Behemoth Ground Slam ring, Charge corridor rails + sweeping chevron, Acid landing ring + sweep, Head Closing Timing Ring + 4-point Star Glint, targeted player screen-edge pulse), `EVADED | +25% TEAR & DMG` HUD strip, `LeftShift` Quick Dodge (`QuickDodgeClient`), and `52px` Mobile `DODGE` touch button in Gun & Free-Flow clusters.

### Files to Touch
- `src/shared/survival/MonsterConfig.luau`
- `src/shared/survival/SurvivalTypes.luau`
- `src/shared/survival/DuelConfig.luau`
- `src/server/survival/DuelCombatService.luau`
- `src/server/survival/MonsterComponentService.luau`
- `src/server/survival/MonsterAiService.luau`
- `src/shared/ActiveRagdollController.luau`
- `src/client/survival/SwordAudioClient.luau`
- `src/client/survival/MonsterFocusClient.luau`
- `src/client/survival/MonsterTelegraphClient.luau` (new)
- `src/client/survival/MonsterHudClient.luau`
- `src/client/survival/QuickDodgeClient.luau` (new)
- `src/client/survival/MobileControlsClient.luau`
- `src/client/survival/SurvivalClientBootstrap.luau`
- `src/client/survival/DuelClient.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`

## [gemini] 2026-12-06 - Fix ScrapCleaverBlade SurfaceAppearance HTTP 502 / TexturePack Generation & Clean CleaverMesh Naming [DONE]
### Goal
Fix the Studio `SurfaceAppearance` `HTTP 502` / `Asset content representation is being generated` error and `Handle.001` naming on the Open Cloud uploaded `ScrapCleaverBlade`:
1. Update `assets/blender/ScrapCleaverBlade/build_scrap_cleaver.py` to name the unified mesh cleanly `CleaverMesh` (never `Handle.001`) and export lightweight crisp `512x512` RGB PBR maps (`~300 KB` `.glb` instead of `2.18 MB` RGBA) so Roblox CDN compiles `TexturePack` rapidly, then upload fresh clean `AssetId` to bypass Studio's cached 502 on `79345646318767`.
2. Update `src/shared/WeaponAssets.luau` with the fresh `Approved` `ScrapCleaverBlade` Asset ID.
3. Harden `src/server/survival/MeleeService.luau` (always rename single imported mesh to `CleaverMesh`, mirror `SurfaceAppearance.ColorMap` into `MeshPart.TextureID` + metallic fallback color so the blade never turns blank grey while CDN compiles `TexturePack`).
4. Add lightweight `ContentProvider:PreloadAsync` URI preloading for `SurfaceAppearance` textures in `src/client/survival/MeleeClient.luau`.

### Files to Touch
- `assets/blender/ScrapCleaverBlade/build_scrap_cleaver.py`
- `src/shared/WeaponAssets.luau`
- `src/server/survival/MeleeService.luau`
- `src/client/survival/MeleeClient.luau`

## [gemini] 2026-12-06 - Wire Open Cloud Uploaded ScrapCleaverBlade (rbxassetid://112379130786494) into WeaponAssets & MeleeService [DONE]
### Goal
Connect the Open Cloud uploaded Blender 5.2 `ScrapCleaverBlade` (`assetId = 112379130786494`, `moderationState = Approved`) so the game loads the custom 3D mesh automatically without manual dragging:
1. Create `src/shared/WeaponAssets.luau` as the central registry of Open Cloud uploaded weapon Model Asset IDs (`ScrapCleaverBlade = 112379130786494`).
2. Update `src/server/survival/MeleeService.luau` to check `Shared.WeaponModels` (Rojo `.rbxm` path), `ReplicatedStorage`/`ServerStorage` `WeaponModels`, and then auto-fetch & cache from Roblox Cloud via `InsertService:LoadAsset(assetId)` (with `AssetService:LoadAssetAsync` fallback + deduplicated preload in `MeleeService.Start()`).
3. Keep `tools/roblox-asset-uploader/upload_asset.py` as a reusable zero-dependency Open Cloud uploader for all upcoming Blender weapon assets (`BlockPistol`, `BlockShotgun`, `BlockSMG`, etc.).

### Files to Touch
- `src/shared/WeaponAssets.luau`
- `src/server/survival/MeleeService.luau`

## [gemini] 2026-12-06 - Auto-Loader for Imported Blender ScrapCleaverBlade Mesh in MeleeService [DONE]
### Goal
Add a zero-config custom mesh auto-loader in `MeleeService.luau` so dropping the Blender-exported `ScrapCleaverBlade` (`MeshPart` or `Model`) into `ReplicatedStorage.WeaponModels` (or `ReplicatedStorage` / `ServerStorage.WeaponModels`) automatically replaces the primitive block cleaver for both players and Bandit Duelists:
- Auto-normalizes scale to `4.60` studs total height (`BladeLengthStuds = 3.0`) regardless of Studio 3D Importer unit setting (Studs vs Meters).
- Mounts imported mesh(es) onto an invisible physics-safe `Handle` at `(0, 0, 0)` with exact leather-grip pivot alignment (`20.42%` up from mesh bottom for unified `.glb`, or exact imported `Handle` part origin for multi-part `.glb`/`.fbx`) using `WeldConstraint` (0 `Motor6D`), keeping `Tool.Grip`, off-hand `LeftHand` swap, and `BladeImpale` Reverse-Grip 100% intact.
- Preserves clean fallback to the primitive block cleaver whenever no custom mesh template is present yet.

### Files to Touch
- `src/server/survival/MeleeService.luau`

## [gemini] 2026-12-06 - Phase 2: Monster HZD (StalkerHound & ArmoredBehemoth, Armor-Tear, Weakpoint, Acid Sac, Leg Tendon & Focus Scan) [DONE]
### Goal
Implement the approved Phase 2 `implementation_plan.md` (with Opsi B: Tactical Hunt Header HUD):
1. **Milestone 1 (`MonsterConfig.luau`, `SurvivalTypes.luau`, `SurvivalRemotes.luau`, `RigUtils.luau`)**:
   - Define `StalkerHound` (Ring 1, `220 HP`, 2 Armor Plates, 1 Acid Sac, 2 Leg Tendons, Spine Core, `12s` respawn) and `ArmoredBehemoth` (Ring 2, `580 HP`, 4 Armor Plates guarding Reactor Core, 1 Acid Sac, 2 Leg Tendons, `25s` respawn).
   - Add `MonsterScan` & `MonsterEvent` remotes, `Monster*` attributes, and unified `RigUtils.RaycastCombatTarget`.
2. **Milestone 2 (`MonsterRigBuilder.luau`)**:
   - Build articulated multi-part procedural quadruped rigs (`BasePart` + `WeldConstraint`, 0 `Motor6D`, 0 `.C0`/`.C1`) with `ReplicatedStorage.MonsterTemplates` swap hook.
3. **Milestone 3 (`MonsterComponentService.luau`, `MonsterAiService.luau`, `PistolService.luau`, `MeleeService.luau`, `SurvivalBootstrap.luau`)**:
   - Implement server-authoritative `80%` Armor Deflect vs `TearPower` physical plate pop-off (pickup for Gold + Breaker/Artisan XP, Phase 3 `MaterialId` metadata ready), `2.8x` Core Crit + stagger, Acid Sac detonation/clean-tear, Leg Tendon Cripple (`2.4s` collapse + `-45%` speed), Monster AI (respecting `SafeShelter`, telegraphed attacks dealing 15-limb trauma, Hold-E Carve), and Gun + Free-Flow Melee integration.
4. **Milestone 4 & 5 (`MonsterFocusClient.luau`, `MonsterHudClient.luau`, `SwordAudioClient.luau`, `FreeFlowTargetClient.luau`, `DuelClient.luau`, `MobileControlsClient.luau`, `SurvivalClientBootstrap.luau`)**:
   - Implement `[C]` 7s Pulse Focus Scan (PC) & Mobile `SCAN` button, Opsi B Tactical Hunt Header HUD, Highlight cap-safe Workspace component overlays, Deflect/Tear/Crit/Detonate/Cripple hitmarkers & VFX/SFX, and Monster Free-Flow targeting.

### Files Touched
- `src/shared/survival/MonsterConfig.luau` (new)
- `src/shared/survival/SurvivalTypes.luau`
- `src/shared/survival/SurvivalRemotes.luau`
- `src/shared/RigUtils.luau`
- `src/server/survival/MonsterRigBuilder.luau` (new)
- `src/server/survival/MonsterComponentService.luau` (new)
- `src/server/survival/MonsterAiService.luau` (new)
- `src/server/PistolService.luau`
- `src/server/survival/MeleeService.luau`
- `src/server/survival/SurvivalBootstrap.luau`
- `src/client/survival/MonsterFocusClient.luau` (new)
- `src/client/survival/MonsterHudClient.luau` (new)
- `src/client/survival/SwordAudioClient.luau`
- `src/client/survival/FreeFlowTargetClient.luau`
- `src/client/survival/DuelClient.luau`
- `src/client/survival/MobileControlsClient.luau`
- `src/client/survival/SurvivalClientBootstrap.luau`
- `src/client/survival/DuelClient.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`

## [gemini] 2026-12-06 - Overhaul Blade Finisher Swings (3-Point Ground-Cutting Arcs, Fixed Wrist/Approach Continuity, IK Tuning & Oriented Slash Sweep VFX) [DONE]
### Goal
Fix all 5 root causes making Blade Finisher sword swings look stiff/unnatural compared to Free-Flow and upgraded Duel:
1. **3-Point Ground-Cutting Choreography & Zero-Snap Approach Transition (`ProceduralActionAnim.luau`)**:
   - Introduce shared `BLADE_APPROACH_READY` pose used by both `EvaluateFinisherApproach` and `t = 0` of all 5 blade finishers (`BladeDecap`, `BladeImpale`, `BladeTripleSlash`, `BladeGuillotine`, `BladePommelCleave`) to eliminate the 1-frame `112° -> 14°` arm drop on arrival.
   - Fix inverted `RWristPitch` on `DECAP_COIL`, `TRIPLE_COIL_1`, `GUILLOTINE_RAISE` (`+24°..+42°` cocked back) and `GUILLOTINE_SLAM` (`-48°` chopping down into neck instead of `+44°` upward), replace fake 2-handed floating left arm on one-handed slashes with athletic counterbalance, center `BLADE_FIN_PLUNGE` (`RShYaw +8°`), and keep `TRIPLE_2_COIL` clip-free (`RShYaw +46°`).
   - Add dedicated `MidApex` & `PeakLoad`/`Settle` poses plus deep floor-level crouch (`RootY -0.58..-0.82`) across all slashing finishers (`BladeDecap`, `BladeTripleSlash` Hits 1-3, `BladeGuillotine` Slam & Side Rip, `BladePommelCleave` Hit 2, `BladeImpale` Plunge) timed precisely onto `MedicalConfig.FinisherSpecs` hit delays.
2. **Restrict `AJU_FinisherHandIK` to Point-Impacts Only (`ActiveRagdollController.luau`)**:
   - Stop pinning `RightHand` to a static world point during sweeping sword slashes (`Decap`, `SeverArm`, `FleshLight`, `FleshRip`), keeping `AJU_FinisherHandIK` strictly for straight point-strikes (`FleshStab`, `PommelBash`), while preserving `AJU_HeadLookIK` and `AJU_FinisherFootIK`.
3. **Actor-Oriented Sweeping Blade Slash VFX (`DownedActionWheelClient.luau`)**:
   - Replace the random-yaw static finisher slash part with `spawnFinisherBladeSweep` oriented along the actor's facing & exact cut plane (Diagonal Right->Left, Backhand Left->Right, Steep Vertical Guillotine, Wide Side Rip) fired cleanly at `SwingLeadSec` right as the blade whips.

### Files to Touch
- `src/shared/survival/ProceduralActionAnim.luau`
- `src/shared/ActiveRagdollController.luau`
- `src/client/survival/DownedActionWheelClient.luau`

## [gemini] 2026-12-06 - Overhaul Duel Attack Animations to Free-Flow Grade (3-Point Arcs, Explosive Whip, Impact Hold & Synced Whoosh/Slash VFX) [DONE]
### Goal
Fix all 6 root causes making Duel Mode attack animations look stiff/broken compared to Free-Flow while keeping Paket B's readable telegraph & Parry timing (`0.64s` Light / `0.94s` Heavy, `ImpactRatio 0.90/0.92`) 100% intact:
1. **3-Point Anatomical Arcs + 4-Phase Free-Flow Whip Curve (`ProceduralMeleeAnim.luau`)**:
   - Replace 2-keyframe linear Euler sweeps (which caused `RShYaw +82°` chest-clipping on `Left` and sideways wrist flips) with 4-keyframe directional specs (`Coil -> PeakLoad -> MidApex -> FollowThrough -> Settle`) for all 9 directional combo variants (`Right` 1/2/3, `Left` 1/2/3, `Top` 1/2/3) plus `Riposte` Light & Heavy.
   - Hold a taut coiled telegraph (`0.00 -> 0.58` Light / `0.00 -> 0.62` Heavy), fire an explosive Free-Flow-speed whip through `MidApex` (`~125ms` Light / `~165ms` Heavy) peaking at `VisualImpactRatio` (`0.78 / 0.80`), hold full follow-through cleanly across server `ImpactRatio` (`0.90 / 0.92`) so `OnHitStop` freezes the strike apex instead of pullback, and glide calmly back to Guard across an extended recovery tail (`0.96 -> 1.0 + tailRatio`).
   - Replace the hard 1-frame step function in `duelComboBrace` (`0.22`/`0.82`) with smooth `quintic` fade-in/out so strafing legs and pelvis Y never pop mid-swing.
   - Sync `EvaluateDuelMomentumSpeed` to the actual whip window (`0.54 -> 0.84`, with subtle back-plant anticipation on Heavy/Hit 3).
2. **Extended Recovery Tail & Seamless Combo Chaining (`ActiveRagdollController.luau`)**:
   - Add `DuelAttackRecoveryTail` (`0.26s` Light / `0.32s` Heavy) so post-impact recovery never snaps back faster than the slash while remaining instantly preemptable by Hit 2/3, Dodge, Parry, or BlockRecoil.
   - Capture follow-through chain continuity (`DuelChainFromDir`/`Heavy`/`Step`/`Weight`) when chaining directly from one Duel attack into the next, and clear `DuelAttackActive` on `BlockRecoil`/`ParryRiposte`/`ParriedStagger`.
3. **Whip-Synced Audio Whoosh & Directional Blade Slash Arc VFX (`DuelClient.luau`)**:
   - Schedule `SwordAudioClient.PlaySwing` and new directional `spawnDuelSlashArc` VFX (and Riposte flash) right when the explosive whip launches (`~0.56` Light / `~0.60` Heavy), automatically cancelled via per-attacker sequence token if Parried/interrupted early.

### Files to Touch
- `src/shared/survival/ProceduralMeleeAnim.luau`
- `src/shared/ActiveRagdollController.luau`
- `src/client/survival/DuelClient.luau`

## [gemini] 2026-12-06 - Readable Duel Attack Telegraphs, True Finisher Neck Approach & AJU Native IKControl [DONE]
### Goal
Implement Paket B across Duel telegraph timing, Finisher positioning, and Roblox Avatar Joint Upgrade (AJU) native `IKControl`:
1. **Readable Duel Telegraph Timing (`DuelConfig.luau`, `NpcDuelistService.luau`, `DuelGuardWidgetClient.luau`)**:
   - Raise `LightDurationSec` (`0.46 -> 0.64s`, ~`576ms` impact), `HeavyDurationSec` (`0.70 -> 0.94s`, ~`865ms` impact), `ComboChainSpeedMult` (`0.88 -> 0.92`), `ParryCounterSpeedMult` (`0.85 -> 0.88`), and `ParryBufferLeadSec` (`0.24 -> 0.28s`), adjusting `LightParryStartRatio` (`0.28 -> 0.34`) & `HeavyParryStartRatio` (`0.34 -> 0.38`) so players have clear time to read Left/Top/Right telegraphs under Roblox multiplayer ping.
   - Enforce a `0.45s` minimum stance-telegraph hold in `NpcDuelistService` whenever a Bandit Duelist switches guard direction so NPCs never guard-flip and attack on the exact same tick.
   - Add crisp initial `0..160ms` threat onset highlight pulse on `ThreatArrow` & outer arc in `DuelGuardWidgetClient` so incoming direction registers immediately.
2. **True Neck-Side Approach Before Decapitation / Finisher (`MedicalConfig.luau`, `DownedInteractionService.luau`, `ActiveRagdollController.luau`)**:
   - Add shared `MedicalConfig.ComputeFinisherStandGoal(actorPos, victim, targetPartName, stopDist, isGun)` targeting the exact side-of-neck stand point (`Head:Lerp(UpperTorso, 0.32)` + perpendicular side offset `stopDist`) so decapitation/head finishers walk all the way beside the victim's neck instead of swinging from the waist/feet.
   - Increase `MaxApproachSec` (`0.50 -> 1.45s`), tune `ApproachSpeed = 16.5`, and attach temporary `NoCollisionConstraint` between actor and victim parts during finisher approach (guaranteed cleaned up in `finishExecutionSession`) so the actor never snags on the downed ragdoll body.
3. **Avatar Joint Upgrade Native `IKControl` (`ActiveRagdollController.luau`, `init.client.luau`)**:
   - Add clean lifecycle `IKControl` instances under `Humanoid` backed by terrain `Attachment` targets (destroyed cleanly on `Destroy()` / `FullRagdoll`):
     - `AJU_HeadLookIK` (`LookAt` `UpperTorso -> Head`): tracks victim's neck/chest throughout Finisher approach & strike, and tracks locked Duel opponent's face/chest during Lock-On.
     - `AJU_FinisherHandIK` (`Position` dominant `UpperArm -> Hand`): smoothly blends in near blade/pommel impact windows while yielding `PreSimulation` arm overlay weight (`1 - ikWeight`) so strikes physically land right on the victim's neck/chest/arm regardless of floor slope or ragdoll pose.
     - `AJU_FinisherFootIK` (`Position` `RightUpperLeg -> RightFoot`): smoothly guides `UnarmedDoubleStomp`, `BladeImpale` boot-plant, and `UnarmedPuntKick` onto the victim's head/torso while respecting AJU `BallSocketConstraint` anatomical limits.

### Files to Touch
- `src/shared/survival/DuelConfig.luau`
- `src/server/survival/NpcDuelistService.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`
- `src/shared/survival/MedicalConfig.luau`
- `src/server/survival/DownedInteractionService.luau`
- `src/shared/ActiveRagdollController.luau`
- `src/client/init.client.luau`

## [gemini] 2026-12-06 - Fix Springy Walk-to-Stop Whiplash Bounce in ActiveWalk [DONE]
### Goal
Eliminate the spring-like backward-then-forward overshoot when stopping from a walk/run in healthy `ActiveWalk` without affecting `Stumble`, `Limp`, `Crawl`, `FullRagdoll`, or combat animations:
1. **Remove Braking Pitch Whiplash (`RagdollConfig.luau`, `ActiveRagdollController.luau`)**:
   - Set `WalkMotion.AccelPitchGain = 0.0` (removing the inverted `-forwardAccel` spike that flung the torso to `+10.3 deg` backward on sudden stops) and refine `ForwardLeanRad = 0.075`, `TurnBankRad = 0.10` while keeping `SmoothingRate = 9.0` intact for `Stumble`/`Limp` telemetry.
   - In `_stepActiveWalkMotion`, apply clean monotonic critically-damped settling to neutral (`stopRate = 12.0` when slowing down), clamp backward lean only to true reverse walking, and softly scale down `_stepActiveWalkMotion` root/waist lean while `ProceduralMeleeAnim` is already driving melee stance so the two never double-stack.
2. **Smooth Melee Locomotion Blend on Stop (`ActiveRagdollController.luau`)**:
   - Feed `self.SmoothedLocalVel` instead of raw instantaneous `AssemblyLinearVelocity` into `ProceduralMeleeAnim.EvaluatePose` (`PlanarSpeed`, `ForwardSpeed`, `RightSpeed`) so stopping while holding `ScrapCleaverBlade` glides naturally into `STAND_GUARD` instead of snapping down into a crouch like a spring.

### Files to Touch
- `src/shared/RagdollConfig.luau`
- `src/shared/ActiveRagdollController.luau`

## [gemini] 2026-12-06 - For Honor-Inspired Multi-Hit Finisher Pack & Upgraded ProSoundEffects Flesh-Slash/Gore Audio [DONE]
### Goal
Implement the approved `implementation_plan.md` (8 total finisher styles across 5 Blade, 2 Unarmed, 1 Firearm) plus upgraded official `ProSoundEffects` flesh-slash, flesh-stab, squishy bone-crack, and leather-boot kick SFX:
1. **Data-Driven Multi-Hit Finisher Specs (`MedicalConfig.luau`)**:
   - Define `FinisherStyle`, `FinisherHitEffect`, `FinisherHitMilestone`, `FinisherSpec`, `MedicalConfig.FinisherSpecs`, and `MedicalConfig.GetFinisherSpec(style)` as the single source of truth for `BladeImpale` (Centurion Chest-Pin & Boot Pullout), `BladeTripleSlash` (Orochi/Kensei 3-Hit Cross-Slash + Arm Sever + Decap), `BladeGuillotine` (Highlander/Hitokiri Heavy Guillotine + Side Rip), `BladePommelCleave` (Warden/Black Prior Pommel Bash + Cross Cleave), `BladeDecap`, `UnarmedDoubleStomp`, `UnarmedPuntKick`, and `GunExec`.
2. **Upgraded Official `ProSoundEffects` Flesh-Cut & Finisher SFX (`SwordAudioClient.luau`)**:
   - Upgrade `PlayFleshHit` to rotate verified `ProSoundEffects` *Flesh Slash 1/2/3/5* (`9114485305`, `9114485293`, `9114484779`, `9114484999`) + *Flesh Stab 1/8* (`9114486900`, `9114487171`) + *Squishy Bone Cracks 5/10* (`9119559518`, `9119560180`) + *Body Impact 3* (`9113524242`).
   - Add dedicated finisher audio layers: `PlayFleshStab`, `PlayBootPullout`, `PlayDecapSever`, `PlayArmSever`, `PlayPommelBash`, `PlayStompImpact`, and `PlayPuntKick` using verified *Body Kick With Leather Boots 6/8* (`9113531280`, `9113531458`) and *Bone Cracks 10* (`9113542363`).
3. **Pure Procedural R15 Choreography (`ProceduralActionAnim.luau`)**:
   - Author full 32-DOF procedural keyframes (0 `Motor6D`, 0 `.C0/.C1`, full `mirrorLeft` support) for all 7 melee/unarmed finishers and `GunExec`.
4. **Server-Authoritative Multi-Hit Gore, Contextual+Random Pool & PvP Interrupt (`DownedInteractionService.luau`)**:
   - Add contextual Head-vs-Chest weighting + per-actor anti-repeat selection (`pickFinisherStyle`), schedule ordered hit milestones with PvP abort checks (`FullRagdoll`/death before Lethal Hit cancels kill & heal), sever intact arm on `BladeTripleSlash` Hit 2, decap on lethal blade cuts, apply massive launch impulse on `UnarmedPuntKick` and kick-off on `BladeImpale`, and award uniform `+35 HP` + Bleed Cure + `+20` worst limb heal at the Lethal Hit.
5. **Client Multi-Hit Hit-Stop, VFX, SFX & Free-Camera FOV Punch (`ActiveRagdollController.luau`, `DownedActionWheelClient.luau`, `SurvivalClientBootstrap.luau`, `init.client.luau`)**:
   - Track ordered `FinisherNextHitIdx` hit-stops per milestone in `ActiveRagdollController`.
   - Schedule per-hit swing anticipation, hit-specific SFX/VFX, and free-camera directional flinch + `AddRecoilKick` FOV punch without locking player camera control.

### Files to Touch
- `src/shared/survival/MedicalConfig.luau`
- `src/client/survival/SwordAudioClient.luau`
- `src/shared/survival/ProceduralActionAnim.luau`
- `src/server/survival/DownedInteractionService.luau`
- `src/shared/ActiveRagdollController.luau`
- `src/client/survival/DownedActionWheelClient.luau`
- `src/client/survival/SurvivalClientBootstrap.luau`
- `src/client/survival/DuelClient.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`
- `src/client/init.client.luau`

## [gemini] 2026-12-06 - Fix 5 Combat Audio & Low-State Visual Gaps (Finisher SFX, Unified Heartbeat, Phase Sync, Flesh VFX & Vignette Separation) [DONE]
### Goal
Fix all 5 audited gaps across sword combat SFX, physiological low-energy/low-HP audio, and screen feedback:
1. **Finisher Impact SFX (`DownedActionWheelClient.luau`, `SwordAudioClient.luau`)**:
   - Trigger `SwordAudioClient.PlayFleshHit` (heavy + finisher) at the exact impact moment of `BladeDecap` and `BladeImpale` finishers (plus heavy `PlaySwing` windup and non-blade `PlayBodyImpact` for `Unarmed` stomp).
2. **Distinct Low Stamina vs Low HP Vignettes (`DuelGuardWidgetClient.luau`)**:
   - Separate `DuelLowEnergyVignette` visually from `VictimFeedbackClient`'s crimson blood vignette by switching Low Stamina (`1%..30%`) to a cold dark slate tunnel (`rgb(14, 18, 26)`) ramping into deep monochrome charcoal (`rgb(8, 10, 14)`) at `0%` Shield Break, and lower `DisplayOrder` from `16` to `3` so HUD text stays crisp and unobstructed.
   - Add subtle 1-shot `PlayLowStaminaWarning` exhale on crossing `<= 30%` stamina (rate-limited) and bump `DuelStaminaCard` readability (`TextSize = 14`).
3. **Unified Low-Stamina + Low-HP Heartbeat Audio (`SwordAudioClient.luau`, `DuelGuardWidgetClient.luau`, `VictimFeedbackClient.luau`)**:
   - Centralize physiological audio in `SwordAudioClient` with independent `SetLowStaminaState` and `SetLowHealthState` channels combined cleanly without overwriting each other, silencing immediately on death/respawn/`Destroy()`.
4. **Visceral Flesh Impact VFX Instead of Steel Sparks (`DuelClient.luau`, `MeleeClient.luau`)**:
   - Replace golden metallic `spawnClashSparks` / `spawnHitSparks` on clean body hits (`AttackHit` in Duel and clean hits in Free-Flow) with crimson slash + dark-red blood droplet impact VFX matching `BloodCubeFx`, keeping golden sparks exclusively for blade-on-blade Block/Parry/Deflect clashes.
5. **Audio-Locked Heartbeat Visual Phase Sync (`SwordAudioClient.luau`, `DuelGuardWidgetClient.luau`, `VictimFeedbackClient.luau`)**:
   - Expose `SwordAudioClient.GetHeartbeatThrob()` driven directly by `HeartbeatLoop.TimePosition` at `96 BPM` (`1.60` beats/s in track time, with smooth phase fallback) so screen vignette *lub-dub* pulses never drift out of phase with the heartbeat audio.

### Files to Touch
- `src/client/survival/SwordAudioClient.luau`
- `src/client/survival/DownedActionWheelClient.luau`
- `src/client/survival/DuelClient.luau`
- `src/client/survival/MeleeClient.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`
- `src/client/survival/VictimFeedbackClient.luau`

## [gemini] 2026-12-06 - Flesh-Cut Sword Hit SFX, Heartbeat/Breathing Low-Energy Audio & Low-Stamina Visuals [DONE]
### Goal
1. **Dedicated Flesh-Cut Body Hit SFX (`SwordAudioClient.luau`)**:
   - Replace metallic fallback in `PlayFleshHit` with verified official Roblox-licensed flesh-slice (`9116197517`, `9116197790`) + beefy body thud/crack (`9117970193`, `9117971499`) layers so clean body hits sound unmistakably meaty/visceral and distinct from metal-on-metal clashes.
2. **Low-Energy Heartbeat & Tired Breathing Audio (`SwordAudioClient.luau`, `DuelGuardWidgetClient.luau`)**:
   - Add persistent local `HeartbeatLoop` (`9043365993`, `Looped = true`) + rate-limited `BreathExhale` (`9113585960`) and exhaustion `BreathGasp` (`9114556203`) driven smoothly by local stamina (`<= 30%` Low Stamina -> `0%` Shield Break) and cleaned up on death/respawn/`Destroy()`.
3. **Low-Energy Screen Visuals (`DuelGuardWidgetClient.luau`)**:
   - Add soft 4-edge gradient tunnel vignette (`DuelLowEnergyVignette`) + progressive desaturation (`0 -> -0.42`) & light haze blur (`0 -> 3.8`) pulsing with the heartbeat when stamina is `1%..30%`, seamlessly ramping into full Black & White (`-0.96`) + heavy blur (`11.5`) at `0%` Shield Break, plus `LOW STAMINA` status styling on the stamina card.

### Files to Touch
- `src/client/survival/SwordAudioClient.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`

## [gemini] 2026-12-06 - Metallic Sword SFX & Fix Intermittent Melee/Duel Zero-Damage Bugs [DONE]
### Goal
1. **Fix 4 Verified Root Causes of Intermittent Zero Damage (`LimbHealthService.luau`, `MeleeService.luau`, `DuelCombatService.luau`, `MeleeClient.luau`, `DuelClient.luau`, `SurvivalClientBootstrap.luau`)**:
   - **Root Cause #1 (Primary)**: `LimbHealthService.ApplyBulletWound` applied bullet `VitalityFloorByRegion` (`LeftArm/RightArm = 65`, `LeftLeg/RightLeg = 45`) to melee & Duel sword hits, freezing opponent HP solid at `65 HP` on Left/Right Duel strikes or Free-Flow arm hits. Add `ignoreRegionFloor: boolean?` and pass `true` from `DuelCombatService` and `MeleeService`.
   - **Root Cause #2**: `MeleeService.collectHits` used a 3D cone dot-product from chest height (`48°`), causing point-blank, stumbling, downed/crawling, and sloped targets to miss completely, plus `1.15x` raycast overshoot. Switch to horizontal XZ cone (`58°` + `3.4`-stud point-blank sweep) and `1.0x` wall-only raycast ignoring other Humanoids.
   - **Root Cause #3**: After `FreeFlowDeflect`, `MeleeService` extended server cooldown by `+0.38s` without informing `MeleeClient`, causing the next client swing animation to be silently dropped by the server. Sync `ApplyDeflectRecoil` from `DuelClient` -> `MeleeClient` via `SurvivalClientBootstrap` and relax `COOLDOWN_TOLERANCE` (`0.82 -> 0.72`).
   - **Root Cause #4**: `DuelCombatService.isBlockedByWall` could falsely reject hits when `SeveredLimbDebris` or another nearby Humanoid stood between duelists. Exclude `SeveredLimbDebris` and ignore Humanoid models as walls.
2. **Add Layered Metallic Sword SFX (`SwordAudioClient.luau`, `DuelClient.luau`, `MeleeClient.luau`)**:
   - Create `src/client/survival/SwordAudioClient.luau` using verified official Roblox-licensed `911974...` / `911972...` / `911973...` Pro Sound Effects with 3D spatial `Attachment` playback on `Workspace.Terrain`, pitch variation, and `ContentProvider:PreloadAsync`.
   - Wire distinct steel-on-steel Block Clash, high-ringing Parry Clang, Free-Flow Deflect clang, Light/Heavy Swing swish, Flesh Hit cut, Shield Break metal shatter, Equip draw, Guard switch flick, and Dodge whoosh across `DuelClient` and `MeleeClient`.

### Files to Touch
- `src/client/survival/SwordAudioClient.luau` (new)
- `src/server/LimbHealthService.luau`
- `src/server/survival/MeleeService.luau`
- `src/server/survival/DuelCombatService.luau`
- `src/client/survival/MeleeClient.luau`
- `src/client/survival/DuelClient.luau`
- `src/client/survival/SurvivalClientBootstrap.luau`
- `src/client/survival/DuelClient.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`

## [gemini] 2026-12-06 - Rebalance Combo/Damage (7-10 Hit Meta), Casual 5-Pillar Duel & B&W Blur Exhaust Screen [DONE]
### Goal
Implement the approved `implementation_plan.md`:
1. **7-10 Hit Damage & Combo Meta (`MeleeConfig.luau`, `DuelConfig.luau`, `DuelCombatService.luau`)**:
   - Lower Duel Light (`8/18/0.6`) & Heavy (`13/28/1.0`) and Free-Flow Quick (`7/15/0.5`) so 1 combo cannot 100-0 a player (~3 combos / 7-10 hits to Down/Kill).
   - Keep 3-hit flowing combo (`1.0x / 1.0x / 1.10x` finisher with clean pushback + combo reset to neutral) and add same-direction spam penalty (`<= 2.4s`: `+35%` stamina cost, `-20%` damage) to reward directional mix-ups.
2. **Casual 5-Pillar Duel (`DuelConfig.luau`, `SurvivalTypes.luau`, `DuelCombatService.luau`, `NpcDuelistService.luau`, `DuelClient.luau`, `ActiveRagdollController.luau`)**:
   - Remove Feint (`E` & Bandit Feint), 2-tier Riposte (`RiposteTier`), and 50-99% Winded phase (slow attacks, guard-switch delay, no-parry lock).
   - Keep 5 clean pillars: 3-way Guard, Attack (`LMB`/`RMB`), 1-tier Parry (`+15%` counter bonus + stagger + stamina swing), Dodge, and 2-state Stamina (`Normal > 0%` vs `Shield Break 0% -> 100%` in ~`2.0s`).
3. **Decluttered HUD, Mobile Controls & B&W Blur Exhaust Screen (`DuelGuardWidgetClient.luau`, `DuelClient.luau`, `MobileControlsClient.luau`, `SurvivalClientBootstrap.luau`)**:
   - Remove `CounterReadyBanner`, `CounterDiamondCue`, riposte Highlights, `WINDED`/`BLOCK ONLY` pills, and Mobile `FEINT` button.
   - Add client-local `ColorCorrectionEffect` (black & white) + `BlurEffect` in `Lighting` during local `Shield Break` (`0% -> 100%`) plus `PulseExhaustScreen()` when forcing Attack/Parry/Dodge while exhausted.

### Files to Touch
- `src/shared/survival/MeleeConfig.luau`
- `src/shared/survival/DuelConfig.luau`
- `src/shared/survival/SurvivalTypes.luau`
- `src/shared/ActiveRagdollController.luau`
- `src/server/survival/DuelCombatService.luau`
- `src/server/survival/NpcDuelistService.luau`
- `src/client/survival/DuelClient.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`
- `src/client/survival/MobileControlsClient.luau`
- `src/client/survival/SurvivalClientBootstrap.luau`
- `src/client/survival/DuelClient.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`

## [gemini] 2026-12-06 - Remove Physical Blade Mass & Scale Melee/Duel Attack Speed by Blade Length [DONE]
### Goal
Per user request, remove physical mass and non-kinematic sword-arm springs from `ScrapCleaverBlade`, and drive melee/duel attack speed directly from blade length (`BladeLengthStuds`):
1. **Remove physical mass & arm spring**:
   - `MeleeConfig.luau`: Remove `MeleeConfig.BladePhysics`.
   - `MeleeService.luau`: Restore `Massless = true` on all `ScrapCleaverBlade` parts (remove `density` / `CustomPhysicalProperties`).
   - `ActiveRagdollController.luau`: Remove `MeleeArmTorqueSide`, `_restoreMeleeArmTorque`, and non-kinematic shoulder overrides in `_stepWeaponAim` (keep Part B's `_stepAutoFallRecovery` Stumble recovery fix intact).
2. **Drive attack speed from blade length (`BladeLengthStuds`)**:
   - `MeleeConfig.luau`: Add `BladeLengthStuds` (`3.0` on `ScrapCleaverBlade`), `LengthSpeedScaling` (`ReferenceLengthStuds = 3.0`, `DurationSlopePerStud = 0.14`, `MinDurationMult = 0.68`, `MaxDurationMult = 1.55`), `MeasureToolBladeLength`, `GetLengthDurationMult`, `GetToolAttackDurationMult`, and `GetEffectiveCooldown`.
   - `MeleeService.luau` & `MeleeClient.luau`: Apply `GetLengthDurationMult` / `GetEffectiveCooldown` to Free-Flow swing durations and cooldowns.
   - `DuelCombatService.luau` & `NpcDuelistService.luau`: Apply `GetToolAttackDurationMult` to Duel Light/Heavy attack durations (automatically syncing client swing animation, Parry window, and Bandit feint timing).

### Files to Touch
- `src/shared/survival/MeleeConfig.luau`
- `src/server/survival/MeleeService.luau`
- `src/client/survival/MeleeClient.luau`
- `src/server/survival/DuelCombatService.luau`
- `src/server/survival/NpcDuelistService.luau`
- `src/shared/ActiveRagdollController.luau`

## [gemini] 2026-12-06 - Fix Springy Sword Arm Bounce (Overdamped Shoulder-Only Physics & Locked Elbow/Wrist) [DONE]
### Goal
Eliminate the springy/bouncy ("kaya per") oscillation when holding `ScrapCleaverBlade` while keeping genuine heavy blade inertia:
1. **`MeleeConfig.luau`**: Re-tune `MeleeConfig.BladePhysics` to critically/overdamped ratios (`IdleAngularStrength = 520`, `IdleAngularDamping = 210`; `SwingAngularStrength = 1050`, `SwingAngularDamping = 360`; `WindedDampingScale = 0.92`) and solver-friendly blade mass (`~0.38` Roblox mass units).
2. **`ActiveRagdollController.luau`**: Keep `Elbow` and `Wrist` rigid (`IsKinematic = true`) so the forearm + grip + cleaver behave as one solid unit, and apply overdamped non-kinematic physics (`IsKinematic = false`, high linear lock `100000/2000`) ONLY to the active `Shoulder` joint.

### Files to Touch
- `src/shared/survival/MeleeConfig.luau`
- `src/shared/ActiveRagdollController.luau`

## [gemini] 2026-12-06 - Physical Melee Weapon Mass (ScrapCleaverBlade + Physical Sword Arm) & Bugfix Exhaust Shield Break / Stumble Recovery [DONE]
### Goal
Implement both Part A and Part B of the approved `implementation_plan.md`:
1. **Part A — Physical Melee Weapon Mass (`MeleeConfig.luau`, `MeleeService.luau`, `ActiveRagdollController.luau`)**:
   - Add `MeleeConfig.BladePhysics` (core steel/wood densities totaling ~`0.75` Roblox mass units + non-kinematic sword-arm spring params for Idle, Swing, and `0.62x` Winded fatigue).
   - Set `Massless = false` with real `CustomPhysicalProperties` on `Handle`, `Pommel`, `Guard`, `Blade`, and `CleaverTip` in `MeleeService.buildCleaverTool()` (keeping `CanCollide/CanQuery/CanTouch = false` and cosmetic trim `Massless = true`).
   - Drive the active sword-holding arm non-kinematically (`IsKinematic = false`) in `ActiveRagdollController:_stepWeaponAim` during healthy `ActiveWalk`, with clean `restoreMeleeArmTorque` restoration on unequip, hand swap, injury, Carry, Finisher, or ragdoll/stumble.
2. **Part B — Bugfix Shield Break & Stumble Not Recovering (`DuelCombatService.luau`, `ActiveRagdollController.luau`, `DuelGuardWidgetClient.luau`)**:
   - Add `ExhaustForcedStumble` flag in `DuelCombatService` so recovery from `Stumble -> ActiveWalk` persists even if the fighter fell briefly into `FullRagdoll` at `50%`, force clean sync at `100%`, and trigger `triggerExhaustStumble` on ALL `0%` stamina drains (BlockClash defender, whiffed attack, Feint, Dodge).
   - In `ActiveRagdollController:_stepAutoFallRecovery`, promote `AutoFallReturnMode = "Stumble"` directly to `"ActiveWalk"` when the character is healthy (`VitalityRatio > 0.32`), not limping, and no longer in `PainStumble` or `DuelExhaustUntil`.
   - In `DuelGuardWidgetClient`, clear `exhaustFallbackUntilServer` whenever `enemyEnergy >= OosRecoveryThreshold` or server `DuelExhaustUntil <= 0`.

### Files to Touch
- `src/shared/survival/MeleeConfig.luau`
- `src/server/survival/MeleeService.luau`
- `src/shared/ActiveRagdollController.luau`
- `src/server/survival/DuelCombatService.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`

## [gemini] 2026-12-06 - Exhaust Shield Break (0-50%) & Winded Heavy Attacks / Delayed Guard Switch (50-99%) [DONE]
### Goal
Refine the two-phase energy exhaustion lifecycle symmetrically for Players (PvP) and Bandit Duelists (PvE):
1. **`0% -> 50%` (`ExhaustOpen` = Shield Break + Stumble)**: Zero defense/attack/dodge, Shield Break visual cue & Unblockable combo opening (~`2.43s`).
2. **`50% -> 99%` (`EnergyRecovering` = Winded / Not Yet 100%)**: Exits Shield Break into `ActiveWalk`; normal directional Block and Attacks are allowed, but Attacks become noticeably heavy/slow (`1.38x -> 1.12x` duration), Guard direction switching incurs sluggish delay (`0.28s -> 0.12s`), Parry remains locked until `100%`, and spending stamina pauses recharge briefly (`0.65s`).
3. **`100%`**: Full normal Duel agility, speed, and Parry restored.

### Files to Touch
- `src/shared/survival/DuelConfig.luau`
- `src/server/survival/DuelCombatService.luau`
- `src/server/survival/NpcDuelistService.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`
- `src/client/survival/DuelClient.luau`

## [gemini] 2026-12-06 - Add Natural 1-Step Forward Approach Before Out-of-Range Duel Attacks [DONE]
### Goal
When the player presses Light (`LMB`) or offensive Heavy (`RMB`/`Q` with no incoming parry threat) while Locked-On beyond comfortable sword reach (`> 6.6` studs), smoothly walk forward 1 natural stride (`hum:Move`, identical to tapping `W` on WASD) for up to `0.26s` (stopping immediately at `<= 5.6` studs or wall ahead) before launching the Duel strike, without ever delaying live Parries or mutating `WalkSpeed`:
1. **`DuelConfig.luau`**: Add `StepInTriggerDistStuds = 6.6`, `StepInStopDistStuds = 5.6`, and `StepInMaxSec = 0.26` under `DuelConfig.LockOn`.
2. **`DuelClient.luau`**: Queue a 1-step `hum:Move(flatDir, false)` stride inside the `Camera + 1` RenderStepped loop when launching an out-of-range Light or non-Parry Heavy, fire `"Attack"` as soon as in range or `0.26s` elapses, and cancel immediately on Unlock, Dodge, Feint, or live Parry.
3. **`ActiveRagdollController.luau`**: Aim regular Duel swing momentum (`EvaluateDuelMomentumSpeed`) toward `self.DuelAttackTarget` and taper cleanly when `dist <= 3.6` studs so swings close the final half-step without clipping through the opponent.

### Files to Touch
- `src/shared/survival/DuelConfig.luau`
- `src/client/survival/DuelClient.luau`
- `src/shared/ActiveRagdollController.luau`

## [gemini] 2026-12-06 - Extend Exhaust Stumble Window (~2.4s to 50%) & Disable Parry During 50%-100% Energy Recovery [DONE]
### Goal
Apply the combined exhaust recovery tuning symmetrically for both Players (PvP) and Bandit Duelists (PvE):
1. **`DuelConfig.luau`**: Set `ExhaustRechargePerSec = 24.0`, `OosRecoveryThreshold = 50.0`, and `ExhaustStumbleSec = 2.43` (`0.35s` breath pause + `2.08s` refill to `50%` -> ~`2.43s` full open Stumble combo window; `50% -> 100%` takes ~`2.08s` Block-Only recharge).
2. **`DuelCombatService.luau`**: Disallow both immediate `AttemptParry` and `BufferedParry` whenever `defender.EnergyRecovering == true` so fighters recovering from `50% -> 100%` can perform normal directional Blocks only (no Parry and no Attacks until `100%`).
3. **`DuelGuardWidgetClient.luau` & `DuelClient.luau`**: Drive threshold strings dynamically from `OosRecoveryThreshold` (`50%`) and show `BLOCK ONLY (NO PARRY)` instead of `PARRY NOW` whenever the local player is in `EnergyRecovering`.

### Files to Touch
- `src/shared/survival/DuelConfig.luau`
- `src/server/survival/DuelCombatService.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`
- `src/client/survival/DuelClient.luau`

## [gemini] 2026-12-06 - Energy-Driven Dynamic Counter Gaps & 0-45-100 Exhaust Recovery (Symmetrical Player & Bandit/PvP) [DONE]
### Goal
Make remaining fighter energy directly govern counter-attack gaps symmetrically across Players (PvP) and Bandit Duelists (PvE):
1. **`DuelConfig.luau`**: Add fatigue-scaled min/max ranges for Parry stagger (`0.36..1.00s` Light, `0.32..0.90s` Heavy), Blocked recoil (`0.28..0.54s` Light, `0.22..0.44s` Heavy), post-attack guard lock (`0.14..0.26s`) & chain delay (`0.07..0.15s`), `ExhaustBreathPauseSec = 0.35`, `ExhaustRechargePerSec = 42.0`, and pure helper `DuelConfig.ScaleByFatigue(minVal, maxVal, stamina)`.
2. **`DuelCombatService.luau`**: Scale Parry stagger, BlockClash recoil, and post-attack follow-through by remaining attacker energy (`ScaleByFatigue`), broadcast exact `parryStagger` (`a7` on `"ParrySuccess"`) & `recoilSec` (`a6` on `"BlockClash"`), and replace fixed `1.0s` `ExhaustStumble` timer with an energy-driven recovery lifecycle: `0% -> 45%` (`OosRecoveryThreshold`) stays in open unblockable `Stumble` (zero defense/attack/dodge), crossing `45%` exits `Stumble` into guard-only `EnergyRecovering` (`45% -> 100%`), and reaching `100%` restores full combat.
3. **`NpcDuelistService.luau`**: Scale Bandit Duelist attack interval smoothly with remaining energy (`0.80..1.15s` fresh -> `1.25..1.70s` low energy).
4. **`DuelGuardWidgetClient.luau` & `DuelClient.luau`**: Sync Opsi C golden Exhausted ring, enemy bottom energy bar (`0 -> 45%` gold open -> `45 -> 100%` cyan-teal recovering), local stamina bar (`STUMBLE %d%% (PULIH KE 45%%)` / `RECOVERING %d%% (BLOCK ONLY)`), dynamic `ParriedStagger` & lock durations, and `PARRY! CELAH %.1fs (+20 STAM)` callout.

### Files to Touch
- `src/shared/survival/DuelConfig.luau`
- `src/server/survival/DuelCombatService.luau`
- `src/server/survival/NpcDuelistService.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`
- `src/client/survival/DuelClient.luau`

## [gemini] 2026-12-06 - Duel Unarmed No-Defense, Directional Attack Polish, 3-Hit Combo Animations & Smooth Guard Transitions [DONE]
### Goal
Implement all 4 approved Duel Mode combat & animation upgrades from `implementation_plan.md`:
1. **Unarmed Target = Zero Defense (`DuelCombatService.luau`, `DuelGuardWidgetClient.luau`)**: Stop publishing a fake `DuelGuard` attribute for unarmed characters (`hasEquippedBlade == false`), hide enemy orange defense arc & bottom energy bar for unarmed targets, and display `FOE: UNARMED` on the HUD status card.
2. **Directional Attack Clarity + 3-Hit Combo Animations (`DuelCombatService.luau`, `ProceduralMeleeAnim.luau`)**: Broadcast `comboStep` (`1`, `2`, `3`) on `"AttackStart"`, replace reused Free-Flow swings with dedicated directional Top (vertical), Right (horizontal right-to-left), and Left (horizontal left-to-right) Duel keyframes, plus distinct Hit 2 rising-diagonal chains and Hit 3 full-torque power lunge finishers per direction.
3. **Smooth 3-Way Stance Transitions & Combo Step-In (`ActiveRagdollController.luau`, `ProceduralMeleeAnim.luau`)**: Smoothly interpolate `Left` / `Top` / `Right` guard poses via 3-way exponential weights (`1 - exp(-15 * dt)`) for both local player and remote observers (Bandits/players), and add crisp forward step-in momentum on Duel Hit 2/3 combo chains.
4. **Client Callback Wiring (`DuelClient.luau`, `SurvivalClientBootstrap.luau`, `init.client.luau`)**: Plumb `comboStep` (`a9`) from `"AttackStart"` to `TriggerDuelAttack`.

### Files to Touch
- `src/server/survival/DuelCombatService.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`
- `src/shared/survival/ProceduralMeleeAnim.luau`
- `src/shared/ActiveRagdollController.luau`
- `src/client/survival/DuelClient.luau`
- `src/client/survival/SurvivalClientBootstrap.luau`
- `src/client/survival/DuelClient.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`
- `src/client/init.client.luau`

## [gemini] 2026-12-06 - Add Stationary Unarmed Duel Test Dummy NPC [DONE]
### Goal
Spawn one stationary, unarmed R15 Active Ragdoll NPC (`Duel Test Dummy`) outside the North Gate to the left (`GateOffset + (-34, 0, -5)`, inside `Ring1Perimeter` combat zone and safely outside Bandit Duelist aggro range) in `NpcDuelistService.luau` so the user can test Duel Lock-On Hit Combos uninterrupted.

### Files to Touch
- `src/server/survival/NpcDuelistService.luau`

## [gemini] 2026-12-06 - Gate Downed Radial Menu by Target Health (< 25% Execute/Rob, < 30% Carry/Revive) [DONE]
### Goal
Prevent Finisher, Steal/Rob, Carry, and Revive menus from appearing on healthy ragdolled/crawling targets by gating every action on target vitality ratio (both client UI and server-authoritative validation):
1. **`MedicalConfig.luau`**: Add `ExecuteMaxHealthRatio = 0.25`, `RobMaxHealthRatio = 0.25`, and `CarryReviveMaxHealthRatio = 0.30` under `MedicalConfig.DownedActions`.
2. **`DownedInteractionService.luau`**: Gate `isVictimEligible` by `< 30%` vitality (`CarryReviveMaxHealthRatio`) and enforce `isActionHealthEligible` (`< 25%` for `Execute` & `Rob`, `< 30%` for `Carry` & `Revive`) on both `HoldStart` and `Confirm`.
3. **`DownedActionWheelClient.luau`**: Gate `isVictimDownedEligible` by `< 30%` vitality (`ActiveVitalityRatio` with Humanoid HP fallback) and gate per-slot visibility & input in `isActionAvailable` (`< 25%` for `Execute` & `Rob`, `< 30%` for `Carry` & `Revive`).

### Files to Touch
- `src/shared/survival/MedicalConfig.luau`
- `src/server/survival/DownedInteractionService.luau`
- `src/client/survival/DownedActionWheelClient.luau`

## [gemini] 2026-12-06 - Lock Final Drag-Carry Arm Sweet Spot (-48 deg / MaxTorque 300 / AngularStrength 780) [DONE]
### Goal
Apply the user's tuned drag-carry arm parameters (`Pitch = -48 deg`, `MaxTorque = 300`, `AngularStrength = 780`, proportional `AngularDamping = 47`) as the permanent defaults in `ProceduralActionAnim.luau`, and disable auto-open on `DragCarryTunerClient.luau` so the screen stays clean during normal carry (still toggleable via `F8` if needed).

### Files to Touch
- `src/shared/survival/ProceduralActionAnim.luau`
- `src/client/survival/DragCarryTunerClient.luau`

## [gemini] 2026-12-06 - Fix Duel Combo Reset Bug, Lock Direction After Attack Confirm & Speed Up Duel Attack Tempo [DONE]
### Goal
Fix three Duel Mode gameplay & feel issues reported during playtest:
1. **Fix Duel Combo Never Incrementing (`DuelCombatService.luau`)**: Remove premature `attacker.ComboCount = 0; attacker.ComboTarget = nil` at the top of `resolveAttackImpact` (lines 780-781) which wiped combo state before the consecutive-hit check at line 914; reset combo only on actual miss/whiff, auto-parry deflect, dodge, block, parry, or exhaust.
2. **Lock Guard Direction Once Attack Is Committed (`DuelCombatService.luau`, `DuelClient.luau`)**: Reject `SetGuard` on server while `state.ActiveAttack` is unresolved, and lock client mouse/touch guard switching during `localAttackLockUntil` (zeroing mouse accumulator while locked, syncing cleanly on `"AttackStart"`, releasing immediately on `"FeintCancel"`, and matching server recovery on `"AttackHit"` / `"BlockClash"` so HUD & server never desync).
3. **Faster, Snappier Duel Attack Tempo (`DuelConfig.luau`, `ProceduralMeleeAnim.luau`)**: Speed up Duel `LightDurationSec` (`0.58 -> 0.46s`), `HeavyDurationSec` (`0.88 -> 0.70s`), `ComboChainSpeedMult` (`0.88 -> 0.85`), widen `ComboWindowSec` (`2.2 -> 2.6s`), shorten post-attack chain delay (`0.14 -> 0.08s`, guard lock `0.20 -> 0.16s`), align `VisualImpactRatio` (`0.78` / `0.80`) & `ImpactRatio` (`0.90` / `0.92`) to preserve live late-parry runway, and sharpen the Duel slash acceleration curve in `ProceduralMeleeAnim`.

### Files to Touch
- `src/shared/survival/DuelConfig.luau`
- `src/server/survival/DuelCombatService.luau`
- `src/shared/survival/ProceduralMeleeAnim.luau`
- `src/client/survival/DuelClient.luau`

## [gemini] 2026-12-06 - Set Drag-Carry MaxTorque Default to 2000 & Add Live Tuner Slider UI [DONE]
### Goal
Lower drag-carry arm `MaxTorque` default to `2000` and provide a live in-game tuning drawer for `Shoulder Pitch`, `MaxTorque`, and `AngularStrength` so the user can dial in the exact feel in real time while dragging a body:
1. **`ProceduralActionAnim.luau`**: Expose live `DragCarryTuning` state (`GetDragCarryTuning`, `SetDragCarryTuning`, `ResetDragCarryTuning`) defaulting to `ShoulderPitchDeg = -20`, `MaxTorque = 2000`, `AngularStrength = 1600`, and read `ShoulderPitchDeg` live inside `EvaluateDragCarry`.
2. **`ActiveRagdollController.luau`**: Read `MaxTorque` and `AngularStrength` live from `ProceduralActionAnim.GetDragCarryTuning()` on every carry frame (with proportional `AngularDamping` scaling).
3. **`DragCarryTunerClient.luau` & `SurvivalClientBootstrap.luau`**: Add a compact mid-left live slider panel (auto-opens while carrying, toggle anytime with `[F8]`) with drag tracks + `-`/`+` buttons for `Shoulder Pitch (-90..30 deg)`, `MaxTorque (50..8000)`, and `AngularStrength (20..4000)`, plus `Reset` and `Log Values` buttons.

### Files to Touch
- `src/shared/survival/ProceduralActionAnim.luau`
- `src/shared/ActiveRagdollController.luau`
- `src/client/survival/DragCarryTunerClient.luau` (new)
- `src/client/survival/SurvivalClientBootstrap.luau`
- `src/client/survival/DuelClient.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`

## [gemini] 2026-12-06 - Fine-Tune Drag-Carry Shoulder Pitch to -20 Degrees [DONE]
### Goal
Lower `DRAG_CARRY_IDLE.RShPitch` in `ProceduralActionAnim.luau` from `-44°` to `-20°` (giving an effective ~`-50°` to `-62°` backward angle combined with torso forward lean) per user fine-tune request.

### Files to Touch
- `src/shared/survival/ProceduralActionAnim.luau`

## [gemini] 2026-12-06 - Duel vs Free-Flow Incentive Balance (Glancing Deflect + Duel Precision Advantage) [DONE]
### Goal
Give players a strong tactical reason to enter Lock-On Duel Mode against blade-armed human opponents (both PvP Players and PvE Bandit Duelists) without hurting Free-Flow for backstabs, gunners, unarmed, monsters, or stumbling/downed targets:
1. **`DuelConfig.luau`**: Raise Duel Mode base damage ~+21..22% above Free-Flow `ScrapCleaverBlade` (`Light: 34/17/2.4`, `Heavy: 54/27/3.8`), add `DuelArmTraumaMult = 1.25`, `FreeFlowDeflectDamageMult = 0.25`, `FreeFlowDeflectFacingDot = 0.15`, `FreeFlowDeflectRecoilMassMult = 8.0`, and `FreeFlowDeflectRecoilCooldownSec = 0.38`.
2. **`MeleeService.luau`**: Detect alert front/side blade-armed human defenders (`isAlertBladeDefender` — holding blade, alive, not FullRagdoll/Stumble/Downed/GuardBroken/PainStumble/ExhaustStumble/Carrying/Finisher/Treated, and `facingDot > 0.15`); deflect Free-Flow swings to `25%` glancing damage with `0` bleed, `+0.38s` swing cooldown recoil (once per swing), Free-Flow combo reset, gentle `UpperTorso.Mass` backward impulse, and broadcast `"FreeFlowDeflect"` on `DuelEvent`. Backstabs (`facingDot <= 0.15`), unarmed/gunners, and incapacitated/stumbling targets stay 100% full damage.
3. **`DuelCombatService.luau`**: Apply `DuelArmTraumaMult = 1.25` to `limbDamage` whenever a directional Duel hit lands on an intact arm limb so Duel Mode reliably breaks sword arms (`OFF-HAND (L)` -> `GUARD BROKEN`).
4. **`DuelClient.luau` & `DuelGuardWidgetClient.luau`**: Handle `"FreeFlowDeflect"` with steel deflect sparks, `BlockRecoil` animation on both defender and attacker, hit-stop & camera punch, optional `durationSec` on `ShowCallout`, crisp hint callout (`TERTANGKIS! LOCK-ON [TAB/ALT] UNTUK TEMBUS GUARD` on Desktop / `TERTANGKIS! TAP LOCK UNTUK DUEL` on Mobile, and `AUTO-TANGKIS (FREE-FLOW)` for PvP defenders), and touchscreen-laptop-safe `hintPill` detection.

### Files to Touch
- `src/shared/survival/DuelConfig.luau`
- `src/server/survival/MeleeService.luau`
- `src/server/survival/DuelCombatService.luau`
- `src/client/survival/DuelClient.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`

## [gemini] 2026-12-06 - Add Duel Mode Hit Combo Counter, Escalating Combo Damage & Faster Chain Tempo [DONE]
### Goal
Track consecutive damaging hits in Duel Mode as real Combos (matching Free-Flow Melee feel):
1. **`DuelConfig.luau`**: Add `ComboWindowSec = 2.2`, `ComboChainSpeedMult = 0.88`, `Combo2BonusMult = 1.15`, and `Combo3PlusBonusMult = 1.30`.
2. **`DuelCombatService.luau`**: Track `ComboCount`, `LastComboHitAt`, and `ComboTarget` on `FighterState`; increment on every clean damaging hit within `2.2s` on the same target, apply `+15%` (Hit 2) / `+30%` (Hit 3+) damage & faster `0.88x` chain speed when continuing an active combo, reset cleanly on `BlockClash` / `ParrySuccess` / `DodgeEvade` / taking damage / `ExhaustStumble`, and broadcast `comboCount` (`a8`) in `"AttackHit"`.
3. **`DuelClient.luau`**: Read `comboCount` on `"AttackHit"` and display escalating callouts (`2 HIT COMBO! (+15% DMG)`, `N HIT COMBO! (+30% DMG)`) with stronger hit-stop, camera punch, and golden impact sparks on 3+ hit combos.

### Files to Touch
- `src/shared/survival/DuelConfig.luau`
- `src/server/survival/DuelCombatService.luau`
- `src/client/survival/DuelClient.luau`

## [gemini] 2026-12-06 - Add Post-Attack & Blocked-Recoil Guard-Lock Recovery Balance Rule [DONE]
### Goal
Balance Duel exchanges so neither Player nor Bandit Duelist can instantaneously snap-flip guard or spam attacks right after finishing an attack or getting blocked:
1. **`DuelConfig.luau`**: Add `PostAttackGuardLockSec = 0.20`, `PostAttackChainDelaySec = 0.14`, `StumbleComboChainDelaySec = 0.08`, `BlockedLightRecoverySec = 0.36`, and `BlockedHeavyRecoverySec = 0.28`.
2. **`DuelCombatService.luau`**: Add `GuardLockedUntil` & `AttackCooldownUntil` on `FighterState`, enforce in `SetGuard` and `StartAttack`, apply recoil lock on `BlockClash` (and brief follow-through lock on normal attack end / Parry recoil), and export `DuelCombatService.IsGuardLocked(char)`.
3. **`NpcDuelistService.luau`**: Respect `DuelCombatService.IsGuardLocked(model)` and hold the Bandit's guard steady for at least `0.65s` after any completed or blocked attack so stance switches never snap suddenly right after an attack.

### Files to Touch
- `src/shared/survival/DuelConfig.luau`
- `src/server/survival/DuelCombatService.luau`
- `src/server/survival/NpcDuelistService.luau`

## [gemini] 2026-12-06 - Block Defense During Stumble & Prevent Bandit Mid-Swing Guard Flip Onto Opposite-Side Attacks [DONE]
### Goal
Fix both Duel defense bugs cleanly:
1. **Zero Defense While Stumbling (`DuelCombatService.luau`, `DuelGuardWidgetClient.luau`)**:
   - Disallow blocking in `resolveAttackImpact` whenever `ActiveRagdollMode == "Stumble"`, `now < defender.ExhaustStumbleUntil`, or `now < PainStumbleUntil`.
   - Mark strikes initiated while the target is in `ExhaustStumble` or `Stumble` as `Unblockable = true` so combo hits started during the `1.0s` stumble window always connect cleanly.
   - Hide the opponent's outer orange guard arc on the widget whenever the opponent is stumbling so open guard state reads clearly.
2. **Prevent RNG Mid-Swing Guard Sniping (`DuelCombatService.luau`, `NpcDuelistService.luau`, `DuelClient.luau`)**:
   - Export `DuelCombatService.HasIncomingAttackAgainst(char)` and prevent `NpcDuelistService` from randomly rotating guard while an incoming strike is already mid-swing (and while stumbling), plus give a readable idle guard cadence (`1.35..2.15s`) so attacking the open/opposite side reliably deals damage.
   - Show the exact guarded direction in the attacker's `BlockClash` callout (`TERTANGKIS (<DIR>)`) for unmistakable feedback.

### Files to Touch
- `src/server/survival/DuelCombatService.luau`
- `src/server/survival/NpcDuelistService.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`
- `src/client/survival/DuelClient.luau`

## [gemini] 2026-12-06 - Keep Dragging Arm Firmly Extended Backward at 80% MaxTorque [DONE]
### Goal
Adjust drag-carry arm physics so the carrier's dragging arm stays cleanly extended backward holding the full-weight victim's collar without drooping sideways:
1. **`ActiveRagdollController.luau`**: Raise dragging arm tuning to `80%` of `ActiveWalk.UpperLimbs.MaxTorque` (`6400`, `IsKinematic = false`, `AngularStrength = 1600`, `AngularDamping = 95`) so it holds the backward reach firmly with subtle physical give.
2. **`ProceduralActionAnim.luau`**: Extend `DRAG_CARRY_IDLE` dragging shoulder cleanly backward (`RShPitch = rad(-44)`, `RElbow = rad(16)`).
3. **`DownedInteractionService.luau`**: Remove the artificial downward `VectorForce` (`-180`) on `grabHand` that pulled the arm downward away from the backward reach, while keeping the dragged victim at full normal human body density (`0.70`, floor friction `0.55`).

### Files to Touch
- `src/shared/ActiveRagdollController.luau`
- `src/shared/survival/ProceduralActionAnim.luau`
- `src/server/survival/DownedInteractionService.luau`

## [gemini] 2026-12-06 - Duel Recharge Delay, Shot NPC Pain Behavior, Treatment Stillness & Closer Reverse-Grip Finisher [DONE]
### Goal
Implement all 4 approved upgrades from `implementation_plan.md`:
1. **Duel Post-Stumble Energy Recharge Delay**: Smoothly recharge exhausted fighter Energy `0 -> 100%` (`ExhaustRechargePerSec = 58.0`) after the `1.0s` Stumble finishes, blocking attacks until Energy reaches `100%` (both `DuelCombatService` and `NpcDuelistService`) and showing smooth recharge on the Opsi C bottom arc in `DuelGuardWidgetClient`.
2. **Gunshot NPC Pain Reaction**: On non-lethal bullet hit to an NPC (`PistolService`), trigger `1.15s` in-place `Stumble` + `WoundClutch` (`SurvivalPainStumbleUntil`), then walk progressively slower proportional to remaining vitality with hunched hurt posture & periodic subtle 3D wounded groans (`NpcWanderService` + `ActiveRagdollController`).
3. **Patient Stillness During Revive & Limb Reattach**: Stamp `SurvivalBeingTreatedBy` on victim during Revive & Limb Reattach holds (`DownedInteractionService`, `LimbReattachService`), pausing NPC AI (`NpcWanderService`, `NpcDuelistService`), freezing Crawl/walk (`WalkSpeed = 0`), calming `AgonyCurl` thrashing, and softly damping drift (`ActiveRagdollController`, `HitReactionController`, zero `Anchored`).
4. **Snappier Closer Finisher Approach + Reverse-Grip Sword Flip on `BladeImpale`**: Increase `ApproachSpeed = 20.5`, `MaxApproachSec = 0.50`, tighten stop distances (`DecapStopDist = 1.15`, `ImpaleStopDist = 1.10`, `UnarmedStopDist = 0.95`, `GunStopDist = 2.35`), add `MeleeService.SetBladeReverseGrip(char, reversed)` using pure `WeldConstraint`, and upgrade `"BladeImpale"` in `ProceduralActionAnim.luau` with wrist-flourish flip -> two-hand inverted overhead chamber -> vertical chest plunge -> forward-grip return.

### Files to Touch
- `src/shared/survival/SurvivalTypes.luau`
- `src/shared/survival/DuelConfig.luau`
- `src/shared/survival/MedicalConfig.luau`
- `src/shared/survival/ProceduralActionAnim.luau`
- `src/server/survival/DuelCombatService.luau`
- `src/server/survival/NpcDuelistService.luau`
- `src/server/PistolService.luau`
- `src/server/NpcWanderService.luau`
- `src/server/survival/MeleeService.luau`
- `src/server/survival/DownedInteractionService.luau`
- `src/server/survival/LimbReattachService.luau`
- `src/shared/HitReactionController.luau`
- `src/shared/ActiveRagdollController.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`

## [gemini] 2026-12-06 - Restore Real Human Body Weight on Dragged Victim & Realistic Weighted Arm Pull During Carry [DONE]
### Goal
Make dragging a downed character genuinely feel like hauling real human body weight:
1. **Restore normal human body density & floor friction on dragged victim (`DownedInteractionService.luau`)**: Replace the old ultra-light `0.06` density override (`DRAG_VICTIM_PHYS`) with full normal R15 body density (`0.70`, floor friction `0.55`, elasticity `0.0`), tune one-way `AlignPosition` (`MaxForce = 14000`, `Responsiveness = 62`, `ReactionForceEnabled = false`) and `AlignOrientation` (`MaxTorque = 95`) so the full-weight body trails heavily across the ground with realistic inertia and zero carrier spin, and scale the downward world-Y weight load on `grabHand` (`-26 -> -180`) to match Roblox gravity (`196.2`).
2. **Tune 50%-`MaxTorque` arm spring stiffness (`ActiveRagdollController.luau`)**: Soften `AngularStrength` (`55 -> 30`) and `AngularDamping` (`12 -> 10`) on the dragging arm at 50% `MaxTorque` (`92.5`) so the downward body weight visibly sags and loads the arm on every stride.
3. **Heavier drag walking pace (`MedicalConfig.luau`)**: Lower `CarryWalkSpeed` (`9.8 -> 7.8`) so hauling a full-weight body feels grounded and heavy.

### Files to Touch
- `src/server/survival/DownedInteractionService.luau`
- `src/shared/ActiveRagdollController.luau`
- `src/shared/survival/MedicalConfig.luau`

## [gemini] 2026-12-06 - Realistic Enemy Energy Exhaustion (Opsi C + 1.0s Stumble Combo) & 50% MaxTorque Dragging Arm [DONE]
### Goal
Implement both approved features from `implementation_plan.md`:
1. **Realistic Enemy Energy Drain -> Opsi C Diegetic Low-Energy Arc -> `0%` Exhaust Knockback & `1.0s` Stumble Combo**:
   - Tune real energy economy in `DuelConfig.luau` (`LightCost = 14`, `HeavyCost = 22`, `AttackerBlockedLightDrain = 6`, `AttackerBlockedHeavyDrain = 10`, `ParriedPenaltyCost = 28`, `LightParriedPenaltyCost = 32`, `ParryRewardStamina = 20`, `RegenDelaySec = 1.35`, `LowEnergyThreshold = 30`, `ExhaustStumbleSec = 1.0`, `ExhaustKnockbackMassMult = 13.5`).
   - Implement `triggerExhaustStumble` in `DuelCombatService.luau` (whenever attacker energy hits `0` from attacking/getting blocked/getting parried -> controlled backward knockback `~4-5` studs, `Stumble` `1.0s` unable to Block/Parry/Attack so full Combo connects unblockable, then auto-recover Energy to `100%` & `ActiveWalk`; remove distracting per-parry Riposte banner on Parry 1-2).
   - Adjust Bandit Duelist cadence in `NpcDuelistService.luau` so sustained defense/parries naturally exhaust them.
   - Build **Opsi C** quiet bottom energy arc + pulsing `LOW ENERGY` (`<= 30%`) + 360-degree golden `STUMBLE 1.0s | COMBO!` countdown ring + enemy gold `Highlight` + `200ms` edge flash in `DuelGuardWidgetClient.luau`, `DuelClient.luau`, and `MobileControlsClient.luau`.
2. **Weighted 50% `MaxTorque` Dragging Arm While Carrying a Downed Person**:
   - Stamp `SurvivalCarryArmSide` (`"Right"` / `"Left"`) and attach clean downward-only weight `VectorForce` (`0, -26, 0` world-down on `grabHand`, zero yaw spin) in `DownedInteractionService.luau`.
   - Switch the dragging arm's 3 `AnimationConstraint`s to `IsKinematic = false` at 50% dynamic `MaxTorque` (`92.5 N*m`, `AngularStrength = 55`, `AngularDamping = 12`) in `ActiveRagdollController.luau` while `IsCarrying == true`, restoring default tuning cleanly on drop; add weighted shoulder sag in `ProceduralActionAnim.luau`.

### Files to Touch
- `src/shared/survival/SurvivalTypes.luau`
- `src/shared/survival/DuelConfig.luau`
- `src/shared/survival/ProceduralActionAnim.luau`
- `src/server/survival/DuelCombatService.luau`
- `src/server/survival/NpcDuelistService.luau`
- `src/server/survival/DownedInteractionService.luau`
- `src/shared/ActiveRagdollController.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`
- `src/client/survival/DuelClient.luau`
- `src/client/survival/MobileControlsClient.luau`

## [gemini] 2026-12-06 - Make Duel Counter-Attack (Riposte) 100% Reliable (LMB Unswallowed, Instant Anim Cancel, Early Impact Apex, Universal Counter Trigger & Limp-Safe Step-In) [DONE]
### Goal
Fix all 6 root causes making Duel Counter-Attacks unreliable:
1. **Sync Riposte Impact Apex & Generous Window (`DuelConfig.luau`)**: Add `RiposteLightImpactRatio = 0.66`, `RiposteHeavyImpactRatio = 0.72`, and widen `RiposteWindowSec = 1.45` so Riposte hits land on the exact blade pierce/cleave frame.
2. **Reliable Server Counter-Attack Priority, Universal `RMB`/`Q` Counter & Ragdoll-Safe Reach (`DuelCombatService.luau`)**: Use dedicated `RiposteLightImpactRatio`/`RiposteHeavyImpactRatio` on guaranteed Ripostes; allow pressing `Q`/`RMB` during an active `RiposteWindow` to bypass `BufferedParry`/`WrongSide` suppression and immediately unleash the guaranteed unblockable Counter (`Heavy` for Light/OOS Parry, `Light` for Heavy Parry, while still prioritizing immediate 1v2 live-window Parry); reduce Parry pushback (`9.5 -> 6.5` torso mass), increase `riposteReachBonus` (`2.4 -> 4.0` studs), and measure distance to the closer of `UpperTorso` or `HumanoidRootPart` so OOS `FullRagdoll` enemies never dodge a Riposte.
3. **Cancel Parry Reaction Pose on Attack & Enable Limp-Safe Auto Step-In (`ActiveRagdollController.luau`)**: Clear `DuelReactionKind = "None"` inside `TriggerDuelAttack` so Counter-Attacks immediately play their dedicated Lunge-Thrust / Executioner Cleave pose on frame 0; allow Riposte Auto Step-In even while limping or stumbling (only block when `Crawling`/`FullRagdoll`/`Recovering`) and track `UpperTorso` if target is ragdolled.
4. **Unswallow Desktop `LMB` & Update Controls Readout (`DuelClient.luau`, `DuelGuardWidgetClient.luau`)**: Handle `MouseButton1` (`LMB`) before `gameProcessed` during Desktop Lock-On (cursor is locked & hidden) so `Tool`/HUD never eats Counter clicks; skip local `BlockRecoil` snap during active Riposte window; update Counter Banner subtext to clearly show `LMB / RMB / Q`.

### Files to Touch
- `src/shared/survival/DuelConfig.luau`
- `src/server/survival/DuelCombatService.luau`
- `src/shared/ActiveRagdollController.luau`
- `src/client/survival/DuelClient.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`

## [gemini] 2026-12-06 - Snappy Parry UX Overhaul (Server Clock Sync, Parry Input Buffer, Live Late-Parry Runway, Anim Sync & 0ms Client Snap) [DONE]
### Goal
Make Duel Mode Parrying feel razor-sharp, fair, and instant across Desktop & Mobile by fixing all 6 root causes of sluggish/late timing:
1. **Align Enemy Sword Swing Apex with Visual Impact & Live Late-Parry Runway (`DuelConfig.luau`, `ProceduralMeleeAnim.luau`)**: Separate `VisualImpactRatio` (`0.84` Light / `0.86` Heavy, exact blade-crossing & ring-contact apex) from `ServerImpactRatio` (`0.94` Light / `0.95` Heavy, giving `+58..79ms` real live late-parry runway), widen golden window (`0.36..0.94` Light, `0.42..0.95` Heavy), tighten `GuardSwitchCooldownSec` (`0.025s`) & `ParryAttemptCooldownSec` (`0.16s`), and align enemy swing `windupEnd`/`slashEnd` (`0.54/0.84` Light, `0.60/0.86` Heavy) + faster `ParryRiposte` snap (`0.14`).
2. **Server-Synchronized Clock, Early Parry Input Buffer & Anti-Suicide Heavy Guard (`DuelCombatService.luau`)**: Use `Workspace:GetServerTimeNow()` for attacks and broadcast `serverStartAt` in `"AttackStart"`, accept clamped `clientPressServerTime`, add a `0.22s` `BufferedParry` so pressing slightly early auto-parries at window entry instead of locking the player into a suicidal unblocked Heavy attack, and emit `"ParryMiss"` (`"WrongSide"`) when clicking Parry mid-swing on the wrong side instead of forcing Heavy fallback.
3. **Zero-Latency 0ms Client Feedback, Flick Decay & Guaranteed Guard Sync (`DuelClient.luau`, `DuelGuardWidgetClient.luau`, `ActiveRagdollController.luau`, `SurvivalClientBootstrap.luau`, `init.client.luau`)**: Sync contracting ring & remote enemy swing `initialElapsedSec` to `Workspace:GetServerTimeNow()`, add `0ms` ring/arc pulse + local blade-raise snap on Parry press, add opening sweet-spot flash + Guard-Matched vs Wrong-Side cue on the widget, smoothly decay mouse guard accumulator (`10.5px` deadzone) with pending guard flush so no flick ever desyncs from server, and show clear `"PARRY SALAH ARAH"` feedback.

### Files to Touch
- `src/shared/survival/DuelConfig.luau`
- `src/shared/survival/ProceduralMeleeAnim.luau`
- `src/server/survival/DuelCombatService.luau`
- `src/shared/ActiveRagdollController.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`
- `src/client/survival/DuelClient.luau`
- `src/client/survival/SurvivalClientBootstrap.luau`
- `src/client/survival/DuelClient.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`
- `src/client/init.client.luau`

## [gemini] 2026-12-06 - Fix Respawn Parent-Locked Crash on LimbReattachWorldMarkers & Duel Counter Highlights [DONE]
### Goal
Fix the `The Parent property of LimbReattachWorldMarkers is locked` error triggered after player respawn (and the matching latent respawn destruction bug on Duel Counter-Attack `Highlight`s):
1. **`LimbReattachClient.luau`**: Parent `worldFolder` (containing `BillboardGui` markers) inside `screenGui` (which has `ResetOnSpawn = false`) instead of directly under `PlayerGui`, and parent `SeveredLimbHighlight` instances into a client-local `LimbReattachHighlights` `Folder` under `Workspace` so character respawn never destroys either container.
2. **`DuelGuardWidgetClient.luau`**: Parent `enemyCounterHighlight` and `bladeCounterHighlight` into a client-local `DuelCounterHighlights` `Folder` under `Workspace` instead of directly under `PlayerGui` so golden counter-attack highlights survive character respawn cleanly.

### Files to Touch
- `src/client/survival/LimbReattachClient.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`

## [gemini] 2026-12-06 - Fix Permanent Slow-Mo WalkSpeed After Finisher & Carry (Float32 Equality Bug) [DONE]
### Goal
Fix the permanent slow-mo walking bug after executing a Finisher (and the latent same bug after Drag-Carry):
1. **Replace exact `WalkSpeed == AppliedWalkSpeed` float equality with epsilon tolerance (`<= 0.25`) + store actual `f32` readback** in `DownedInteractionService.luau` (`endCarry`, `startCarry`, `finishExecutionSession`, `startFinisher`), because Roblox stores `Humanoid.WalkSpeed` as `float32` (`f32(1.4) = 1.399999976 ~= 1.4`, `f32(9.8) = 9.80000019 ~= 9.8`), causing exact `==` restoration checks to always fail and leave players permanently stuck at `WalkSpeed = 1.4`.
2. **Guard stale slow `PrevWalkSpeed`** in `DownedInteractionService.luau` (end any active carry on `actor` first and clamp floor `PrevWalkSpeed` to `16.0` if `< 4.0`).
3. **Add immediate client-side restoration guard** when `FinisherActive` ends in `ActiveRagdollController.luau` so healthy players immediately recover normal `OriginalWalkSpeed` with zero latency lag.

### Files to Touch
- `src/server/survival/DownedInteractionService.luau`
- `src/shared/ActiveRagdollController.luau`

## [gemini] 2026-12-06 - Severed Limb Retrieval & Reattach (Opsi B Hybrid + Self-Reattach), Duel Counter-Attack Cue/Anim & Auto-Approach Multi-Variation Finishers [DONE]
### Goal
Implement all 4 approved milestones from `implementation_plan.md`:
1. **Milestone 1 (Shared Contracts & Procedural Animations)**: Add `LimbReattach` remote + `CarryingLimb*`/`SeveredPiece*` attributes in `SurvivalTypes.luau` & `SurvivalRemotes.luau`; add `MedicalConfig.LimbReattach` and multi-variation `MedicalConfig.Finisher` configs; add dedicated Light Lunge-Thrust & Heavy Executioner-Cleave Riposte counter-attack animations in `ProceduralMeleeAnim.luau`; upgrade `ProceduralActionAnim.luau` with `"BladeDecap"`, `"BladeImpale"`, `"GunExec"`, `"Unarmed"`, `EvaluateFinisherApproach`, `"Reattach"` kneel, and `EvaluateHoldLimb`.
2. **Milestone 2 (Server Authority)**: Extend peripheral severed debris lifetime to `55s` with `SeveredPiece*` attributes + `SeveredOwnerModel` `ObjectValue`, add `ReattachSeveredRegion` (`35%` HP, removes matching stump, restores visuals/accessories/`WrapLayer`) and `FindNearbySeveredPieces` in `LimbHealthService.luau`; create `LimbReattachService.luau` (Pick Up via `WeldConstraint`, Drop, Manual Reattach, Self-Reattach, Hybrid Auto-Stitch `<= 8` studs); upgrade `DownedInteractionService.luau` with Hybrid Auto-Stitch on Revive and Auto-Approach + 3 Finisher variations (`BladeDecap` -> `SeverLimb("Head")`, `BladeImpale` -> chest wound, `GunExec` -> real `PistolVisual` shot + shotgun decap, `Unarmed` -> stomp); wire `LimbReattachService` & `charRemotes` in `SurvivalBootstrap.luau`.
3. **Milestone 3 (Rig Controller)**: Forward `DuelAttackRiposte` into `ProceduralMeleeAnim.EvaluatePose`, upgrade `TriggerFinisher` with dynamic wall-safe Auto-Approach straight to victim's `Head` or `UpperTorso` + live down-aim pitch for `GunExec`, and drive `"Reattach"` kneel + `EvaluateHoldLimb` carry pose in `ActiveRagdollController.luau`.
4. **Milestone 4 (Client UI & VFX)**: Create `LimbReattachClient.luau` (Opsi B: Anatomical Pulse Pin + `160ms` smooth morph pickup/self-reattach + Carried Limb Banner + `MATCH` owner badge + emerald suture VFX for Desktop & Mobile); integrate Smart Wheel Morph + per-variation Finisher VFX in `DownedActionWheelClient.luau`; add Opsi B Duel Counter-Attack Visual Cue (3D enemy gold `Highlight` + chest diamond reticle + player blade `Highlight` glow + top Counter Banner with linear timer + `180ms` gold edge flash + double-layer Riposte slash/thrust VFX) in `DuelGuardWidgetClient.luau` & `DuelClient.luau`; wire in `SurvivalClientBootstrap.luau` and `init.client.luau`.

### Files to Touch
- `src/shared/survival/SurvivalTypes.luau`
- `src/shared/survival/SurvivalRemotes.luau`
- `src/shared/survival/MedicalConfig.luau`
- `src/shared/survival/ProceduralMeleeAnim.luau`
- `src/shared/survival/ProceduralActionAnim.luau`
- `src/server/LimbHealthService.luau`
- `src/server/survival/LimbReattachService.luau` (new)
- `src/server/survival/DownedInteractionService.luau`
- `src/server/survival/SurvivalBootstrap.luau`
- `src/shared/ActiveRagdollController.luau`
- `src/client/survival/LimbReattachClient.luau` (new)
- `src/client/survival/DownedActionWheelClient.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`
- `src/client/survival/DuelClient.luau`
- `src/client/survival/SurvivalClientBootstrap.luau`
- `src/client/survival/DuelClient.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`
- `src/client/init.client.luau`

## [gemini] 2026-12-06 - Fix Stiff Stick Get-Up Animation When Body Parts Are Injured, Revived, or Leaving Crawl [DONE]
### Goal
Ensure full procedural floor get-up animations (supine sit-up + hip-prop, prone push-up + sprinter lunge, and crawl-prep) always play cleanly even when body parts are damaged, bleeding, revived, or transitioning out of Crawl, for both LocalPlayer and ServerNPC/Observers:
1. **Run procedural recovery joint poses on Observers (`ActiveRagdollController.luau`)**: Previously line 4440 returned early on `not self.IsLocalOwner`, while ServerNPC replicated `AnimationConstraint.IsKinematic = true` (without replicating `Transform`), causing every revived/recovering NPC or remote player to rise like a frozen rigid stick. Replicate wakeup heading/faceUp/rollDir/duration/seq attributes from `ServerNPC` and run full procedural recovery joint poses + FootIK + ArmIK on Observers while keeping `Humanoid`/`AlignPosition`/`AlignOrientation`/`CanCollide` authoritative-owner-only.
2. **Play prone floor push-up recovery when leaving `Crawl` (`ActiveRagdollController.luau`)**: Refactor floor recovery initialization into `_beginFloorRecovery(mode, fromCrawl)` so healing/reviving/splinting a crawling character plays the full prone floor push-up animation instead of snapping `HipHeight` straight upright via `_applyImmediatePreset`.
3. **Protect `Recovering` from `HitReactionController` overrides (`HitReactionController.luau`, `ActiveRagdollController.luau`)**: Guard `RestoreDefaultJointTuning` so bleeding stop/clot/revive never overwrites `WakeupJointsKinematic` mid-getup; yield `_stepStandingWoundClutch` and `_stepGazeLookAt` during the floor recovery window (`t < 0.84`) so arms and neck stay cleanly driven by the getup pose.
4. **Replace rigid `CFrame.identity` wounded-arm stick pose & ensure `FootIK` init (`ActiveRagdollController.luau`)**: Give wounded arms (`< 35%` HP) a relaxed bent hang target during recovery instead of ramrod-straight `CFrame.identity`, and lazily ensure `self.FootIK` exists inside `_stepRecovery`.

### Files to Touch
- `src/shared/ActiveRagdollController.luau`
- `src/shared/HitReactionController.luau`

## [gemini] 2026-12-06 - Orient Dragged Victim Facing Backward (Supine Trailing Pose + Zero-Reaction AlignOrientation) [DONE]
### Goal
Fix the initial victim drag pivot math (previously `-75°` X rotated head away from the carrier's hand) and keep the dragged victim smoothly facing backward (`madep belakang`, supine on their back with head/collar at `RightHand`, chest/face looking backward & up, and limp legs trailing cleanly behind) using a gentle one-way `AlignOrientation` (`ReactionTorqueEnabled = false`, `MaxTorque = 22`, `Responsiveness = 7`) attached to `rescuerRoot` so the carrier still feels zero reaction torque.

### Files to Touch
- `src/server/survival/DownedInteractionService.luau`

## [gemini] 2026-12-06 - Fix Carrier Spinning in Place During Drag-Carry (Zero-Reaction One-Way Hand AlignPosition) [DONE]
### Goal
Fix carrier spinning when standing still while dragging a victim: `BallSocketConstraint` transmits equal-and-opposite reaction force into the off-center `RightHand`, generating continuous yaw torque around `HumanoidRootPart`. Replace `BallSocketConstraint` with a one-way `AlignPosition` (`ReactionForceEnabled = false`, `ApplyAtCenterOfMass = false`, `Responsiveness = 95`, `MaxVelocity = 120`, `MaxForce = 6000`) directly linking `victim.UpperTorso` collar (`Attachment0`) to `rescuer.RightHand` palm (`Attachment1`) while keeping carrier network ownership so the victim stays tightly pinned to the hand with zero spin or tug on the carrier.

### Files to Touch
- `src/server/survival/DownedInteractionService.luau`

## [gemini] 2026-12-06 - Fix Intermittent Downed Radial HUD & Upgrade Drag-Carry to Hand BallSocket + Ultra-Low-Torque Limp Legs/Head [DONE]
### Goal
Fix both playtest findings cleanly:
1. **Make Downed Radial HUD 100% Reliable (Desktop & Mobile)**:
   - Add a non-headshot **Downed Death-Gate** in `LimbHealthService.ApplyBulletWound` so overkill body blows stop at `14%` HP `AgonyCurl` first instead of skipping Downed straight to `IsMortallyDying` (and slow `AgonyCurl` bleed tempo `0.72 -> 0.42` for a comfortable Finisher/Carry window).
   - Accept any helpless `FullRagdoll` target (in addition to `Crawl`/`AgonyCurl`) in `DownedInteractionService` & `DownedActionWheelClient`, expand reach to `12.0` studs measured in horizontal XZ, and raise Desktop `BillboardGui` offset to `2.3` studs.
   - Dynamically switch between Desktop 3D Billboard Wheel and Mobile Screen-Space Wheel (`lastInputWasTouch` / `not KeyboardEnabled` / narrow viewport) so Windows touchscreen laptops never get stuck in hidden/wrong touch mode while Studio Phone Emulator still gets the big Mobile wheel.
2. **Physical Hand-Attached Drag-Carry + Ultra-Low-Torque Limp Legs & Head**:
   - In `DownedInteractionService.luau`, replace floating torso `AlignPosition` tether with a direct **`BallSocketConstraint` (`SurvivalCarryHandSocket`)** attaching `victim.UpperTorso` collar directly to `rescuer.RightHand` palm (zero floating gap, natural rotational pivot), with temporary lightweight physical density on victim parts (real gravity, near-zero pull on carrier) and temporary `SetNetworkOwner(rescuer)` (restored on drop) for zero lag & zero fling.
   - In `ProceduralActionAnim.luau`, pose carrier's right arm reaching cleanly back-down behind right hip so `RightHand` visibly holds the victim's collar while walking.
   - In `ActiveRagdollController.luau` & `HitReactionController.luau`, suppress `AgonyCurl` curling while `BeingCarriedBy ~= ""` and apply ultra-low-torque `IsKinematic = false` limp drag tuning on victim's legs (`MaxTorque = 1.4`) and head (`MaxTorque = 0.9`) tracking live angles so dragged legs and head trail naturally without stiffening or snagging (`IsKinematic = true` in Roblox ignores `MaxTorque`, so `IsKinematic = false` + minimal torque achieves the exact ultra-soft drag feel).

### Files to Touch
- `src/shared/survival/MedicalConfig.luau`
- `src/shared/survival/ProceduralActionAnim.luau`
- `src/server/LimbHealthService.luau`
- `src/server/survival/DownedInteractionService.luau`
- `src/shared/HitReactionController.luau`
- `src/shared/ActiveRagdollController.luau`
- `src/client/survival/DownedActionWheelClient.luau`

## [gemini] 2026-12-06 - Downed Radial HUD (Opsi B Hybrid), Procedural Finisher/Carry/Revive/Rob, Off-Hand Left Sword Swap & Shield Break [DONE]
### Goal
Implement all 4 approved milestones from `/grill-me` + `/plan`:
1. **Milestone 1 (Shared Contracts & Procedural Animations)**: Add downed/arm-combat attributes (`DownedRobbed`, `DownedActorAction`, `FinisherActive`, `MeleeHand`, `GuardBroken`) in `SurvivalTypes.luau`, add Finisher/Off-Hand constants in `MedicalConfig.luau`, add left-hand mirroring + `HAND_SWAP_CROSS` transition in `ProceduralMeleeAnim.luau`, and create `ProceduralActionAnim.luau` (Finisher Blade Plunge, Finisher Ground Stomp, Drag-by-Collar Carry, Revive/Rob Kneel).
2. **Milestone 2 (Server Authority)**: Add `HealWorstIntactLimb`, 50% Finisher damage reduction, and `RefreshArmCombatState` (`MeleeHand` / `GuardBroken`) in `LimbHealthService.luau`; replace overlapping `ProximityPrompt`s in `DownedInteractionService.luau` with `DownedInteract` hold/confirm + Finisher sequence & heal reward (`+35 Vitality`, stop bleeding, `+20 HP` worst intact limb); add `LeftHand` `WeldConstraint` blade rebind in `MeleeService.luau`; enforce `+12%` off-hand Stamina cost and Guard Broken (no Block/Parry, Dodge-only) in `DuelCombatService.luau`.
3. **Milestone 3 (Rig Controller & HitReaction)**: Support `SurvivalMeleeHand` left-arm grip priority in `HitReactionController.luau`; wire `TriggerFinisher`, `HandSwap` transition, `Handedness` mirroring, `DragCarry`, and `KneelAction` into `ActiveRagdollController.luau`.
4. **Milestone 4 (Opsi B Hybrid Radial HUD + Shield Break UI)**: Create `DownedActionWheelClient.luau` (Desktop 3D Billboard Radial Wheel + Mobile Screen-Space Radial Wheel >= 52px with fast 0.35s hold + Finisher VFX/camera punch/heal feedback), add pure-UI vector Cracked Shield Break icon + `OFF-HAND (L)` badge to `DuelGuardWidgetClient.luau`, add `BROKEN` Parry state to `MobileControlsClient.luau`, and wire cleanly in `SurvivalHudClient.luau`, `SurvivalClientBootstrap.luau`, and `init.client.luau`.

### Files to Touch
- `src/shared/survival/SurvivalTypes.luau`
- `src/shared/survival/MedicalConfig.luau`
- `src/shared/survival/ProceduralMeleeAnim.luau`
- `src/shared/survival/ProceduralActionAnim.luau` (new)
- `src/server/LimbHealthService.luau`
- `src/server/survival/DownedInteractionService.luau`
- `src/server/survival/MeleeService.luau`
- `src/server/survival/DuelCombatService.luau`
- `src/shared/HitReactionController.luau`
- `src/shared/ActiveRagdollController.luau`
- `src/client/survival/DownedActionWheelClient.luau` (new)
- `src/client/survival/DuelGuardWidgetClient.luau`
- `src/client/survival/MobileControlsClient.luau`
- `src/client/survival/SurvivalHudClient.luau`
- `src/client/survival/SurvivalClientBootstrap.luau`
- `src/client/survival/DuelClient.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`
- `src/client/survival/MeleeClient.luau`
- `src/client/survival/DuelClient.luau`
- `src/client/init.client.luau`

## [gemini] 2026-12-06 - Fix Remaining C-Ragdoll to Respawn Arm Straightening (Zero-Restoring-Error Dead Pose Hold + Race Fix + Native AJU Health=0 Fallback + Diagnostic Trace) [DONE]
### Goal
Resolve the remaining bug where pressing `C` (`FullRagdoll`) and clicking Respawn (`Esc -> Reset Character`) still straightens arms:
1. **Fix `ActiveIsDead` vs `ActiveIsMortallyDying` attribute replication order** (`LimbHealthService.luau`, `HitReactionController.luau`): set `ActiveIsDead` BEFORE `ActiveIsMortallyDying`, add `IsDeadAttribute` to `HitReactionController`'s `traumaAttrs` listener, and track `self.IsDead` explicitly so `_stepMortalCollapse` never fires a 1-frame `63 N*m` / `95 N*m` torque spike toward `CFrame.identity`.
2. **Continuous Zero-Error Dead Pose Hold (`HoldCurrentDeadPose`)** (`ActiveRagdollController.luau`, `HitReactionController.luau`): while `IsDead` (or `IsMortallyDying` in `FullRagdoll`), continuously sync every non-Root `AnimationConstraint.Transform` to its exact live relative rotation (`att0.WorldCFrame:ToObjectSpace(att1.WorldCFrame).Rotation`) with soft non-zero viscous drag (`Core 1.6`, `UpperLimbs 0.8`, `LowerLimbs 1.2`) and clear `BulletTouchedJoints` — producing zero spring restoring force toward straight/T-pose while preserving AJU's native non-clipping anatomical limits.
3. **Disable Non-Root `AnimationConstraint`s on External `Health = 0` Fallback WITHOUT Modifying Native AJU `BallSocketConstraint` Limits** (`ActiveRagdollController.luau`, `RagdollRigSetup.luau`): if anything bypasses `ResetButtonCallback` and sets `Humanoid.Health = 0`, disable non-Root `AnimationConstraint.Enabled = false` and leave AJU's 16 built-in `BallSocketConstraint`s 100% untouched (zero animation snap, zero clipping).
4. **Early Module-Scope `ResetButtonCallback` Registration + Concise `[DEBUG-RESET]` Telemetry** (`init.client.luau`, `init.server.luau`, `ActiveRagdollController.luau`): hold `resetBindable` at module scope, register immediately after `remotes` loads (60 retries), and print concise `[DEBUG-RESET]` lines so Studio Output confirms whether `ResetButtonCallback` or `Humanoid.Died` ran.

### Files to Touch
- `src/server/LimbHealthService.luau`
- `src/shared/HitReactionController.luau`
- `src/shared/ActiveRagdollController.luau`
- `src/server/RagdollRigSetup.luau`
- `src/client/init.client.luau`
- `src/server/init.server.luau`

## [gemini] 2026-12-06 - Preserve Exact Last Ragdoll Pose on Esc->Reset & Direct Health=0 Deaths (ResetButtonCallback + Joint Pose Capture) [DONE]
### Goal
Fix the remaining repro where pressing `C` (`FullRagdoll`) and clicking Roblox's `Esc -> Reset Character` ("respawn") bypassed `LimbHealthService`'s natural Physics death flow and let Roblox's `Health = 0` (`Dead` state) snap the arms straight back to `CFrame.identity`:
1. **Route `Esc -> Reset Character` through natural Physics ragdoll death** (`CharacterRemotes.luau`, `LimbHealthService.luau`, `init.server.luau`, `init.client.luau`): add `ResetCharacterRequest` remote, register `StarterGui:SetCore("ResetButtonCallback", ...)` on client, and expose `LimbHealthService.KillCharacterNaturally(char)` which immediately calls `finalizeCharacterDeath(char)` (keeping `Humanoid` in `Physics` `FullRagdoll` with `ActiveIsDead = true` and respawning via `player:LoadCharacter()` after `Players.RespawnTime`).
2. **Zero Pose Override When Already Dead** (`HitReactionController.luau`): in `_stepMortalCollapse`, if `ActiveIsDead == true`, skip the `remain`/`curlFade` torque & waist-curl spike and keep soft dead-body damping (`Core 5`, `UpperLimbs 3`, `LowerLimbs 4`) without touching `Transform`, so a character already lying in `C` (`FullRagdoll`) stays in its exact last pose.
3. **Exact Pose Snapshot Fallback for External `Health = 0`** (`ActiveRagdollController.luau`, `RagdollRigSetup.luau`): if anything still sets `Humanoid.Health = 0` externally, snapshot `att0.WorldCFrame:ToObjectSpace(att1.WorldCFrame).Rotation` before destroying `Animator`, write `desc.Transform = savedRot` (plus `task.defer` + `0.06s` restore), and keep AJU's native limits untouched so arms never reset straight and limbs never clip.

### Files to Touch
- `src/shared/CharacterRemotes.luau`
- `src/server/LimbHealthService.luau`
- `src/server/init.server.luau`
- `src/client/init.client.luau`
- `src/shared/HitReactionController.luau`
- `src/shared/ActiveRagdollController.luau`
- `src/server/RagdollRigSetup.luau`

## [gemini] 2026-12-06 - Keep Dead Characters in Natural Physics FullRagdoll Until Respawn (No Dead-State Stiffening or Limb Clipping) [DONE]
### Goal
Instead of letting Roblox's `HumanoidStateType.Dead` (`Health = 0`) kick characters out of `Physics` state or hacking `BallSocketConstraint` limits (which caused limbs to clip through each other), keep both Players and NPCs in natural `Physics` `FullRagdoll` all the way from mortal collapse through death until respawn:
1. **`LimbConfig.luau` & `LimbHealthService.luau`**: Add `LimbConfig.IsDeadAttribute = "ActiveIsDead"`. When `MortalTimer` expires, keep `Humanoid.Health = 1.0` (so `Humanoid` remains in `Enum.HumanoidStateType.Physics` with AJU's native non-clipping anatomical constraints), mark `ActiveIsDead = true`, unequip tools, finalize severed limbs, fire `deathObservers` idempotently, block healing/reset on dead bodies, and respawn Players cleanly via `player:LoadCharacter()` after `Players.RespawnTime`.
2. **`HitReactionController.luau`**: Smoothly settle dead ragdoll muscle torques to soft natural dead weight (`Core 5`, `UpperLimbs 3`, `LowerLimbs 4`) once `MortalCollapse` completes so limbs drape naturally without clipping or snapping stiff.
3. **`ActiveRagdollController.luau` & `RagdollRigSetup.luau`**: Remove all temporary `[DEBUG-DEAD]` prints and remove the `DeadRagdollSocket_` / `UpperAngle = 115` / `TwistLimitsEnabled = false` noodle hacks; keep a minimal, non-destructive `Esc -> Reset` fallback that leaves AJU's native limits intact.
4. **`NpcDuelistService.luau`, `NpcWanderService.luau`, `VictimFeedbackClient.luau`**: Trigger NPC corpse-respawn timers on `ActiveIsDead` while keeping their `Physics` ragdoll alive until despawn, and display a crisp `YOU DIED` / `Respawning...` banner on `VictimFeedbackClient` when `ActiveIsDead == true`.

### Files to Touch
- `src/shared/LimbConfig.luau`
- `src/server/LimbHealthService.luau`
- `src/shared/HitReactionController.luau`
- `src/shared/ActiveRagdollController.luau`
- `src/server/RagdollRigSetup.luau`
- `src/server/survival/NpcDuelistService.luau`
- `src/server/NpcWanderService.luau`
- `src/client/survival/VictimFeedbackClient.luau`

## [gemini] 2026-12-06 - Unlock BallSocket TwistLimits (R15 X-Bend Axis) & Wide UpperAngle on Dead Corpses [DONE]
### Goal
Based on `[DEBUG-DEAD]` output (`AnimOn=1(Root) Kin=1 BS=16 Hinge=0 Rigid=5 Animate=false Tracks=0`), all 14 non-Root `AnimationConstraint`s are already disabled on death, so stiffness comes from `BallSocketConstraint` limits (on R15 `RigAttachment`s, `Attachment.Axis` is the X bending axis, so `TwistLimitsEnabled = true` with `-35..+35` or tight built-in AJU limits snaps bent knees/elbows/hips/shoulders straight!):
1. On every `BallSocketConstraint` in a dead corpse (both built-in AJU sockets and `DeadRagdollSocket_*`), set `TwistLimitsEnabled = false`, `UpperAngle = 115`, `LimitsEnabled = true`, `MaxFrictionTorque = 0`, `Enabled = true`.
2. Switch `Humanoid` to `Physics` before disabling `EvaluateStateMachine = false` post-death, wake `LowerTorso` lightly if sleeping (`vel < 0.2`), and include `BS` + `Rigid` names in `[DEBUG-DEAD]` for instant verification.

### Files to Touch
- `src/shared/ActiveRagdollController.luau`
- `src/server/RagdollRigSetup.luau`

## [gemini] 2026-12-06 - Fix Missing isFiniteNumber Helper in SmoothCameraController:AddTouchLookDelta [DONE]
### Goal
Fix runtime error `SmoothCameraController:249: attempt to call a nil value` when dragging the right-side touch look pad on Mobile by defining local `isFiniteNumber(n: number): boolean` right above `isFiniteVector` in `src/client/SmoothCameraController.luau`.

### Files to Touch
- `src/client/SmoothCameraController.luau`

## [gemini] 2026-12-06 - Diagnose & Fix LocalPlayer Dead Corpse Stiffening (EvaluateStateMachine, HingeConstraint & DEBUG-DEAD Probe) [DONE]
### Goal
Fix remaining LocalPlayer stiffening at `Humanoid.Died` and add a concise `[DEBUG-DEAD]` runtime probe (Client + Server) so if Studio still shows stiffness we get exact engine joint/state values in 1 playtest:
1. Disable `Humanoid.EvaluateStateMachine = false` **after** `Health <= 0` (`Died`) so Roblox's Humanoid state machine stops fighting dead ragdoll physics while keeping `Humanoid.Died` & `Players.RespawnTime` intact.
2. Inspect and relax `HingeConstraint` (set `ActuatorType = None` instead of stacking a conflicting `BallSocketConstraint`) and inspect every non-Root `AnimationConstraint` / `BallSocketConstraint` / `RigidConstraint` / `Animate` script on dead Player characters.
3. Emit 1 tagged `[DEBUG-DEAD]` summary line on Client and Server `0.25s` after a Player dies (HumanoidState, EvaluateStateMachine, HRP flags, enabled AnimationConstraints, BallSocket/Hinge/Motor/Weld counts, Animator tracks) for fast zero-guesswork verification.

### Files to Touch
- `src/shared/ActiveRagdollController.luau`
- `src/server/RagdollRigSetup.luau`

## [gemini] 2026-12-06 - Fix Dead Corpse T-Pose Snap by Disabling Non-Root AnimationConstraints & Using BallSocketConstraints [DONE]
### Goal
Fix why corpses still snapped stiff at `Humanoid.Health = 0` after the initial ragdoll fall:
- Keeping `AnimationConstraint.Enabled = true` with `MaxTorque = 1.8` (especially when `ImprovedAnimationConstraint` beta properties are absent) still drives lightweight R15 limbs (`0.07-0.4 kg`) rigidly back to `Transform = CFrame.identity` once `HumanoidStateType.Dead` stops the `Animator`.
- Fix in `ActiveRagdollController.luau` and `RagdollRigSetup.luau`: on death, keep only `LowerTorso.Root` coupled (`HRP.CanCollide = false`, `HRP.Massless = true`), ensure a zero-friction anatomical `BallSocketConstraint` (`LimitsEnabled = true`, `MaxFrictionTorque = 0`) is enabled on every intact non-Root joint (reusing AJU's built-in socket or creating one on the same attachments), and set **`AnimationConstraint.Enabled = false`** so zero animation motor torque can ever pull the corpse stiff again (plus `task.defer` + `0.12s` safety pass).

### Files to Touch
- `src/shared/ActiveRagdollController.luau`
- `src/server/RagdollRigSetup.luau`

## [gemini] 2026-12-06 - Fix Stiff Corpse Snap on Death (Limp Dead Ragdoll for Players & NPCs) [DONE]
### Goal
Prevent dead characters (Players, Wander NPC, and Bandit Duelists) from snapping stiff/upright when transitioning from Ragdoll into `Humanoid.Died`:
1. **`ActiveRagdollController.luau`**: On `Destroy()` when `humanoid.Health <= 0`, stop resetting `AnimationConstraint.Transform = CFrame.identity` and stop restoring `HumanoidRootPart.CanCollide = true`; instead apply `_enterDeadRagdollState()` (`IsKinematic = false`, `MaxTorque = 1.8`, `AngularStrength = 0.02`, `AngularDamping = 4.5`, intact limb `CanCollide = true`, `HumanoidRootPart.CanCollide = false`, `PlatformStand = true`) plus a 1-frame deferred re-apply against Roblox's `Dead` state transition.
2. **`RagdollRigSetup.luau` & `LimbHealthService.luau`**: Add server-authoritative `RagdollRigSetup.ApplyDeadCorpseRagdoll(character)` and invoke it before `humanoid.Health = 0.0`, on `humanoid.Died`, and via `task.defer` so corpses stay 100% limp ragdoll even if network ownership transfers to the server on death.
3. **`NpcDuelistService.luau`**: Attach server-side `ActiveRagdollController.new(npcModel, "ServerNPC")` + `SetNetworkOwner(nil)` + `ModeAttributeName` sync to Bandit Duelists (matching `NpcWanderService.luau`) so they ragdoll physically during combat and stay limp after death until respawn.

### Files to Touch
- `src/shared/ActiveRagdollController.luau`
- `src/server/RagdollRigSetup.luau`
- `src/server/LimbHealthService.luau`
- `src/server/survival/NpcDuelistService.luau`

## [gemini] 2026-12-06 - Fix Parry Timing Desync, RMB CameraModule Swallow, 1v2 Auto-Parry Deflect & Guard Chip Balance [DONE]
### Goal
Fix why players still took minor chip damage even when attempting to Parry:
1. **Sync `ParryEndRatio == ImpactRatio == 0.88`** (`DuelConfig.luau`, `DuelGuardWidgetClient.luau`): previously `ImpactRatio` fired at `0.78/0.80` while the golden Parry flash lasted to `0.94` and the contraction ring touched the arc at `1.00`, causing on-time ring presses to arrive after server `BlockClash` already dealt Heavy chip damage.
2. **Bypass `gameProcessed` for `MouseButton2` (`RMB`) while Locked-On** (`DuelClient.luau`): prevent Roblox default `CameraModule` right-click binding from swallowing Parry inputs; also display `[RMB/Q]` on the golden `PARRY` badge on Desktop.
3. **Add `0.38s` External Auto-Parry Deflect (`ParryInvulnUntil`)** (`DuelCombatService.luau`): simultaneous strikes from a second opponent right as you land a Parry are automatically deflected with 0 damage.
4. **Healthy Block = 0 HP Wound, OOS Block = Chip Damage** (`DuelCombatService.luau`): blocking a Heavy attack while having Stamina absorbs 100% HP (paying `18` Stamina pressure instead of spawning a blood wound on your chest), while blocking while `EXHAUSTED` (OOS) leaks chip damage.

### Files to Touch
- `src/shared/survival/DuelConfig.luau`
- `src/server/survival/DuelCombatService.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`
- `src/client/survival/DuelClient.luau`

## [gemini] 2026-12-06 - For Honor Authentic Parry Reward, Tiered Unblockable Riposte & Auto Step-In Counter [DONE]
### Goal
Make successful Parries genuinely rewarding and balanced with guaranteed counter-attack windows matching For Honor:
1. **Tiered Parry Rewards** (`DuelConfig.luau`, `DuelCombatService.luau`):
   - **Heavy Parry** -> enemy staggered `1.05s` (`Stumble` held `0.95s`), defender gains `+25` Stamina & `1.25s` `"Light"` Riposte window -> **Guaranteed Light Riposte** (`Unblockable`, `0` stamina, `0.68x` faster windup, `+35%` dmg/bleed); Heavy during Light Riposte window gets fast pressure mixup (`0.85x` speed, 50% stamina discount, `+15%` dmg, still blockable).
   - **Light Parry / OOS Parry** -> enemy staggered `1.38s` (`Stumble` held `1.28s`, or `FullRagdoll` on OOS), drains `34` attacker stamina, defender gains `+35` Stamina & `1.25s` `"Heavy"` Riposte window -> **Guaranteed Heavy or Light Riposte** (`Unblockable`, `0` stamina, `0.70x` Heavy / `0.68x` Light windup, `+50%` dmg/bleed on Heavy / `+35%` on Light).
   - Reduce Parry pushback impulse (`22 -> 9.5`) and add `+2.4` stud Riposte reach generosity so counter strikes never whiff.
2. **Auto Step-In Counter Lunge** (`ActiveRagdollController.luau`, `DuelClient.luau`, `SurvivalClientBootstrap.luau`, `init.client.luau`):
   - When executing a Guaranteed Riposte, smoothly square hips toward the parried target and drive forward velocity (`24..34 stud/s`) stopping at `3.0` studs with wall-blocker raycast (zero `Anchored`, zero `AssemblyMass`).
3. **Golden `COUNTER READY` Visuals & Mobile Feedback** (`DuelGuardWidgetClient.luau`, `DuelClient.luau`, `MobileControlsClient.luau`):
   - Variasi B widget switches to luminous gold `COUNTER READY` state with linear shrinking countdown ring, explicit top badge (`COUNTER: LMB` / `HEAVY COUNTER: Q / LMB`), HUD timer (`RIPOSTE READY (1.1s)`), golden Riposte slash flash VFX + deeper hit-stop (`0.095s`) on hit, and Mobile `COUNTER` / `HVY CNTR` button glow.

### Files to Touch
- `src/shared/survival/DuelConfig.luau`
- `src/server/survival/DuelCombatService.luau`
- `src/shared/ActiveRagdollController.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`
- `src/client/survival/DuelClient.luau`
- `src/client/survival/MobileControlsClient.luau`
- `src/client/survival/SurvivalClientBootstrap.luau`
- `src/client/survival/DuelClient.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`
- `src/client/survival/MeleeClient.luau`
- `src/client/survival/DuelClient.luau`
- `src/client/init.client.luau`

## [gemini] 2026-12-05 - Live Enemy Guard Outer Arc & Directional Incoming Attack Telegraph on Variasi B Widget [DONE]
### Goal
Make opponent guard stance and incoming attack direction unmistakably readable on the Variasi B (`Tactile Radial Arc`) widget:
1. Render a concentric outer Enemy Guard Arc (`R = 68px`) mirroring the locked target's live `SurvivalDuelGuard` attribute so players can read open guard sides even before an attack begins.
2. When an enemy launches a Light or Heavy attack, flash that exact directional sector bright crimson with a directional chevron indicator (`Top`/`Left`/`Right`), shrinking Parry contraction ring, and live `FOE` readout in `DuelStatusHud`, turning bright ivory-gold during the Parry window.
3. Cache active incoming threats in `DuelClient.luau` by attacker so locking onto an opponent mid-swing immediately displays the live incoming telegraph.

### Files to Touch
- `src/client/survival/DuelGuardWidgetClient.luau`
- `src/client/survival/DuelClient.luau`

## [gemini] 2026-12-05 - Fix Duel Lock-On Entry (Tab/Alt/Space CoreGui Bypass), Mouse Lock Enforcement & Duel Prompt Pill [DONE]
### Goal
Fix why players could not enter For Honor Duel Lock-On mode or see the Variasi B guard widget reliably in Roblox Studio:
1. Bypass `gameProcessed` for `Tab`, `LeftAlt`, `MouseButton3` (Lock-On toggle) and `Space` (Sidestep Dodge while locked on) in `DuelClient.luau`, since Roblox CoreGui Leaderboard & Jump mark `Tab` and `Space` as `gameProcessed = true`.
2. Enforce `MouseBehavior = LockCenter` + `MouseIconEnabled = false` at `RenderPriority.Camera.Value + 1` while Locked-On (matching `PistolClient`), restoring cleanly on Unlock or Menu open.
3. Add a subtle desktop contextual hint bar (`[Alt / MMB / Tab] Lock-On Duel` when holding blade -> `Mouse: Guard | LMB Light | Q/RMB Parry | E Feint | Space Dodge | Alt Unlock` when locked on) and crisp contrast backing on Variasi B arcs in `DuelGuardWidgetClient.luau`.

### Files to Touch
- `src/client/survival/DuelClient.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`

## [gemini] 2026-12-05 - Unified Low-HP Only Stumble Threshold (<= 32% Vitality) + Auto-Recover on Heal [DONE]
### Goal
Unify all combat stumble triggers (Melee, Duel, Firearms, and Bleed-out) so characters stay responsive in `ActiveWalk` during healthy/mid-HP combat and only enter `Stumble` when genuinely near death (`<= 32%` vitality, right above `25%` `AgonyCurl`), auto-returning to `ActiveWalk` when healed above `32%`.

### Files to Touch
- `src/shared/LimbConfig.luau`
- `src/shared/HitReactionController.luau`
- `src/server/LimbHealthService.luau`
- `src/server/PistolService.luau`
- `src/server/init.server.luau`
- `src/server/survival/MeleeService.luau`
- `src/server/survival/DuelCombatService.luau`

## [gemini] 2026-12-05 - Finetune Melee Hurt, Tiered Arm Injury & Auto-Recovering Combat Stagger [DONE]
### Goal
Fix melee combat feel where a single minor slash makes the sword arm go limp (`rightWorst < 0.999`) and traps the player permanently in drunk `Stumble` mode:
1. **Tiered Arm Injury** (`HitReactionController.luau`, `ActiveRagdollController.luau`): keep armed sword arm kinematic while HP > 0% (pain tremor at <= 35%, only limp when truly Broken at 0% or Severed); unarmed/off-hand weakens below 35%.
2. **Preserve `ActiveWalk` on Normal Melee Hits + Timed Stumble Auto-Recovery** (`WeaponConfig.luau`, `HitReactionController.luau`, `MeleeService.luau`, `DuelCombatService.luau`, `ActiveRagdollController.luau`): add `PreserveActiveWalk` on `BulletImpactPayload` so melee Light/Heavy hits give crisp short impact flinch (`0.20-0.32s`) without trapping fighters in permanent `Stumble`, and auto-recover Parry Stumble back to `ActiveWalk` after `0.85s` (while keeping critical `Vitality <= 35%`, OOS Parry `FullRagdoll`, leg injuries, and ballistic gunshot ragdoll intact).
3. **Suppress Wound-Clutch Interference During Melee/Duel** (`HitReactionController.luau`): prevent left-arm wound clutching and long micro-stagger lockouts from fighting player Block/Parry/Dodge controls.

### Files to Touch
- `src/shared/WeaponConfig.luau`
- `src/shared/HitReactionController.luau`
- `src/shared/ActiveRagdollController.luau`
- `src/server/survival/MeleeService.luau`
- `src/server/survival/DuelCombatService.luau`

## [gemini] 2026-12-05 - Opsi 1: Hybrid Free-Flow + For Honor Core (Variasi B) + Solo NPC Duelist + Full Cross-Platform Mobile Controls [DONE]
### Goal
Implement Opsi 1 (Hybrid Free-Flow + For Honor Core) with Variasi B (`Tactile Radial Arc`) Guard Widget, 1-2 active Bandit Duelist sparring NPCs for solo `F5` testing, and a complete context-aware Mobile Touch control & responsive HUD layer covering Melee, Duel, Ballistic Guns, and Survival UI (solo `[gemini]` execution, modular architecture for team collaboration).

### Milestones
1. **Shared Contracts & 3-Stance Anim**: `src/shared/survival/DuelConfig.luau` (new), `SurvivalTypes.luau`, `SurvivalRemotes.luau`, `ProceduralMeleeAnim.luau` (Left/Top/Right guard stances, directional Light/Heavy, Block recoil, Parry knock-aside, Feint cancel, Sidestep Dodge).
2. **Server Duel Engine & Sparring AI**: `src/server/survival/DuelCombatService.luau` (new, +110ms lag-comp Parry, Block, Feint, Dodge I-frames, Stamina/OOS), `NpcDuelistService.luau` (new, 2 Bandit Duelist NPCs), `MeleeService.luau`, `SurvivalBootstrap.luau`.
3. **Client Duel & Variasi B Widget**: `src/client/survival/DuelGuardWidgetClient.luau` (new, Variasi B Tactile Radial Arc + contraction Parry ring), `DuelClient.luau` (new, `Tab`/MMB Lock-On, mouse-delta guard, `LMB`/`Q`/`RMB`/`E`/`Space`), `ActiveRagdollController.luau`, `SmoothCameraController.luau`, `MeleeClient.luau`.
4. **Full Cross-Platform Mobile Touch & Responsive HUD**: `src/client/survival/MobileControlsClient.luau` (new, context-aware Melee Unlocked / Duel Variasi B Mini Guard Wheel / Gun Fire+Aim-Drag+ADS+Reload), `PistolClient.luau`, `SurvivalHudClient.luau` (Medical bar repositioned above hotbar on Touch), `LimbHUD.luau` (collapsible on small touch screens), `SurvivalClientBootstrap.luau`, `init.client.luau`.
5. **Verification & Docs**: `rojo sourcemap` + `rojo build`, full guardrail audit across all touched files, update `src/shared/survival/README.md`, release claims in `log.md`.

## [gemini] 2026-12-05 - Free-Flow Sword Combat System (Directional Target Lock, Gap-Closer Dash, Heavy Slam & 360 Whirlwind) [DONE]
### Goal
Apply the Free-Flow Sword Melee Combat architecture from `codenameglassy/Unity_FreeflowCombat` (`youtube.com/watch?v=p7uqAH6PrW0`) cleanly into our modular Roblox R15 Survival + Active Ragdoll codebase:
1. **Directional Soft-Target Detection (`src/client/survival/FreeFlowTargetClient.luau`, new)**: 10Hz camera-relative WASD + camera-forward target selector within `22` studs with tactical diamond reticle `BillboardGui` on the active target and target-lock freeze during active swings.
2. **Free-Flow Gap-Closer Dash & `FaceThis` Snap (`ActiveRagdollController.luau`)**: Smooth velocity-driven dash toward `TargetOffset(targetPos, stopDist)` with wall-blocking raycast safety (zero `Anchored`, zero `AssemblyMass`), predatory dash-in coil pose, and seamless free-swing lunge fallback when no target is in range.
3. **Quick (`LMB`) vs Heavy (`Q` / quick-tap `RMB`) Moveset (`ProceduralMeleeAnim.luau`, `MeleeConfig.luau`, `MeleeService.luau`, `MeleeClient.luau`)**: Add `Combo 6` (Heavy Overhead Slam) and `Combo 7` (360-degree Spinning Whirlwind Cleave hitting up to 6 surrounding targets), impact-frame synced server `MeleeSwing` firing so long-range dashes connect accurately on arrival, stronger knockback/hit-stop (`0.085s`), and 360-degree shockwave VFX.

### Files to Touch
- `src/client/survival/FreeFlowTargetClient.luau` (new)
- `src/shared/survival/MeleeConfig.luau`
- `src/shared/survival/ProceduralMeleeAnim.luau`
- `src/shared/ActiveRagdollController.luau`
- `src/server/survival/MeleeService.luau`
- `src/client/survival/MeleeClient.luau`
- `src/client/survival/SurvivalClientBootstrap.luau`
- `src/client/survival/DuelClient.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`
- `src/client/survival/MeleeClient.luau`
- `src/client/survival/DuelClient.luau`
- `src/client/init.client.luau`

## [gemini] 2026-12-05 - Melee Combo Forward Momentum Drive, Pelvis Weight-Shift & Hit-Stop Impact [DONE]
### Goal
Give every `ScrapCleaverBlade` combo hit genuine forward momentum, weight transfer, and visceral impact feel:
1. Replace the 1-frame velocity tap (which Roblox `Humanoid` braking immediately cancelled) with a smooth multi-frame forward step-in drive (`EvaluateMomentumSpeed` bell-curve across the active strike window) in `ProceduralMeleeAnim.luau` + `ActiveRagdollController.luau`, complete with chest-level anti-clip blocker raycast so lunges stop crisply at enemy/wall contact distance.
2. Add forward/back pelvis weight transfer (`RootZ`) and snappy whip-to-impact curves (`easeOutExpo` + brief apex hold) across Combos 1-5, plus gentle facing alignment into the swing direction during windup.
3. Add **Hit-Stop freeze-frame** (`TriggerMeleeHitStop`, `0.055s-0.075s`), hit-confirm camera thump, and impact ring VFX when a melee strike actually connects via `MeleeClient.luau`, `SurvivalClientBootstrap.luau`, and `init.client.luau`.

### Files to Touch
- `src/shared/survival/ProceduralMeleeAnim.luau`
- `src/shared/ActiveRagdollController.luau`
- `src/client/survival/MeleeClient.luau`
- `src/client/survival/SurvivalClientBootstrap.luau`
- `src/client/survival/DuelClient.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`
- `src/client/survival/MeleeClient.luau`
- `src/client/survival/DuelClient.luau`
- `src/client/init.client.luau`

## [gemini] 2026-12-05 - Fix False Hard-Landing Ragdoll on Jump & Jump Plunging Cleave [DONE]
### Goal
Prevent normal jumps off slight slopes and `Combo 5` Jump Plunging Cleaves from falsely triggering `Hard landing` FullRagdoll:
1. Add plunge-attack landing grace (`MeleePlungeLandGraceUntil`) in `ActiveRagdollController.luau` so intentional plunge downward velocity never trips `HardLandSpeed` or `MidAirRagdollSpeed`, and instead lands cleanly into the shock-absorbing crouch dip (only real high cliffs `dropHeight >= hardDrop + 6` can still collapse a plunging player).
2. Recalibrate `HardLandSpeedWalk` (`54 -> 72`) and `HardLandSpeedStumble` (`42 -> 58`) in `RagdollConfig.luau` so normal Roblox jumps (`~53.2 stud/s` at landing) have realistic headroom while genuine high drops (`>= 16 st` walk / `>= 10 st` stumble) still ragdoll reliably.

### Files to Touch
- `src/shared/ActiveRagdollController.luau`
- `src/shared/RagdollConfig.luau`

## [gemini] 2026-12-05 - Full-Body Melee Stance (Root + Legs), Mid-Air Jump Stance, Landing Dip & Plunging Cleave [DONE]
### Goal
Extend the modular procedural melee system so `Root` (pelvis) and legs (`Left/Right Hip, Knee, Ankle`) actively drive standing/combo stances and mid-air jumping feels responsive and weighty:
1. Full-body standing guard & combo footwork (`Root` crouch/yaw/pitch + wide planted legs that smoothly yield to normal walk/run strides when moving, while keeping dynamic `Root` crouch/lean/twist at all speeds).
2. True airborne detection via `_isCharacterGrounded()` + `VerticalSpeed`: heroic rising/falling mid-air jump poses + shock-absorbing landing crouch dip.
3. Dedicated **Jump Plunging Cleave (`Combo 5`)** when clicking LMB mid-air with downward/forward plunge boost, vertical plunging slash VFX, and landing weight.

### Files to Touch
- `src/shared/survival/ProceduralMeleeAnim.luau`
- `src/shared/ActiveRagdollController.luau`
- `src/client/survival/MeleeClient.luau`
- `src/client/survival/SurvivalClientBootstrap.luau`
- `src/client/survival/DuelClient.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`
- `src/client/survival/MeleeClient.luau`
- `src/client/survival/DuelClient.luau`
- `src/client/init.client.luau`

## [gemini] 2026-12-05 - Upgrade Procedural Melee to Dynamic Movement Stance, Combo-Hold Chaining & Running Slash [DONE]
### Goal
Make `ScrapCleaverBlade` handling and combo animations dynamic and fluid across standing, walking, sprinting, and chaining hits:
1. Dynamic locomotion stances (standing guard -> prowling walk stride -> trailing-blade sprint stance + strafe lean).
2. True stance-to-stance combo chaining (post-Hit 1 left-cross hold -> seamless Hit 2 backhand -> post-Hit 2 high-right coil -> Hit 3 heavy overhead finisher) + Running Dash-Slash when clicking LMB while running.
3. `Neck` eye-lock counter-rotation during `Waist` twists, subtle grounded forward step-in lunge during slashes, and combo-matched slash arc VFX + subtle camera swing kick.

### Files to Touch
- `src/shared/survival/ProceduralMeleeAnim.luau`
- `src/shared/ActiveRagdollController.luau`
- `src/client/survival/MeleeClient.luau`
- `src/client/survival/SurvivalClientBootstrap.luau`
- `src/client/survival/DuelClient.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`
- `src/client/survival/MeleeClient.luau`
- `src/client/survival/DuelClient.luau`
- `src/client/init.client.luau`

## [gemini] 2026-12-05 - Fix ScrapCleaverBlade Upright Grip & Modular 3-Hit Procedural Melee Animation [DONE]
### Goal
Fix `ScrapCleaverBlade` looking/handling like a pistol by (1) rebuilding its geometry & grip upright along Tool `+Y` with cutting edge along `-Z`, (2) adding a dedicated modular `src/shared/survival/ProceduralMeleeAnim.luau` (combat guard idle stance + 3-hit combo swing animation: diagonal cleave, reverse backhand, overhead chop), and (3) wiring local + remote observer swing playback through `ActiveRagdollController`, `MeleeClient`, `SurvivalClientBootstrap`, and `init.client.luau`.

### Files to Touch
- `src/shared/survival/ProceduralMeleeAnim.luau` (new)
- `src/server/survival/MeleeService.luau`
- `src/shared/ActiveRagdollController.luau`
- `src/client/survival/MeleeClient.luau`
- `src/client/survival/SurvivalClientBootstrap.luau`
- `src/client/survival/DuelClient.luau`
- `src/client/survival/DuelGuardWidgetClient.luau`
- `src/client/survival/MeleeClient.luau`
- `src/client/survival/DuelClient.luau`
- `src/client/init.client.luau`

## [claude] 2026-12-05 - Phase 1 Step 2: 6 Survival Server Services + 4 Surgical Edits [DONE]
### Goal
Execute the `[claude]` track of the Phase 1 plan below against Gemini's frozen contracts in `src/shared/survival/*` (read-only), so Gemini can do Step 3 wiring without touching combat/law/medical logic.

### Steps
1. `LimbHealthService.luau`: add decoupled APIs `StopBleeding`, `HealLimbRegion`, `HealVitality`, `ForceMortalCollapse`, `RecordAttacker`/`GetLastAttacker`, `IsDowned`, `HasSeveredLimb`, `RegisterDeathObserver` (idempotent), and stamp a `SurvivalDownedState` character attribute (`None`/`Crawl`/`AgonyCurl`).
2. `PistolService.luau`: `SetCombatHooks`, `BindSurvivalRemotes` (`ReloadRequest`), server-authoritative `AmmoInMag`/`IsReloading`, reject fire while reloading/empty/downed/right arm severed, `IsPvpAllowed` gate, `RecordAttacker` + `OnAttackLanded`.
3. `PistolClient.luau`: `[R]` reload (lazy lookup of `SurvivalSystemRemotes.ReloadRequest`, zero extra wiring), local fire guards, auto-reload request on empty trigger pull.
4. `SmoothCameraController.luau`: `AddHitFlinch(hitDirWorld, intensity)` damped spring punch for Shoulder Cam and Custom Cam (undo-before-CameraModule so default camera never drifts).
5. `src/server/survival/`: `ZoneService`, `MasteryService`, `MedicalService`, `BountyCrimeService`, `MeleeService`, `DownedInteractionService` (Revive / Carry / Drop / Rob / Execute), each with `Start(remotes)` and functions matching `SurvivalTypes.CombatHooks` signatures.
6. Verify: `rojo sourcemap` + `rojo build`, guardrail scans (`--!strict`, `Motor6D`, `AssemblyMass`, `MaxTorque = 0`, `Anchored = true` on HRP, optional tuple returns, em dash). Release claims + handoff notes for Step 3 wiring in `log.md`.

### Files to Touch
- `src/server/LimbHealthService.luau`, `src/server/PistolService.luau`, `src/client/PistolClient.luau`, `src/client/SmoothCameraController.luau`
- `src/server/survival/ZoneService.luau`, `MasteryService.luau`, `MedicalService.luau`, `BountyCrimeService.luau`, `MeleeService.luau`, `DownedInteractionService.luau` (new)

## [gemini + claude] 2026-12-05 - Phase 1 Multi-Agent Modular Implementation (Beyond The Wall) [DONE]
### Goal
Implement Phase 1 of **Beyond The Wall** (Post-Industrial Collapse Survival Hunt MMORPG) with zero-collision ownership between `[gemini]` and `[claude]` and clean modular folders for future human team members.

### Locked Ownership Split
- **Gemini Track (Step 1 Contracts + World Builder + Client Survival + Step 3 Final Wiring/QA)**:
  - `src/shared/survival/*` (`README.md`, `SurvivalTypes`, `ZoneConfig`, `MasteryConfig`, `MedicalConfig`, `MeleeConfig`, `CrimeConfig`, `SurvivalRemotes`) [SINGLE SOURCE OF TRUTH]
  - `src/shared/WeaponConfig.luau` (add `TearPower`, `ArmorPierce`, `WeakpointMult`, `MagSize`, `ReloadTime`, `AmmoType`)
  - `src/server/survival/SandboxWorldBuilder.luau` (fallback Shelter, Gate, Watchtower, Ring 1-3, Smuggler Camp)
  - `src/client/survival/*` (`MeleeClient`, `VictimFeedbackClient`, `SurvivalHudClient`, `SurvivalClientBootstrap`)
  - Final Wiring (after Claude finishes): `src/server/survival/SurvivalBootstrap.luau`, `src/server/init.server.luau`, `src/client/init.client.luau`
- **Claude Track (6 Core Server Services + 4 Surgical Edits, Read-Only on `src/shared/survival/*`)**:
  - `src/server/survival/ZoneService.luau`
  - `src/server/survival/MasteryService.luau`
  - `src/server/survival/BountyCrimeService.luau`
  - `src/server/survival/MedicalService.luau`
  - `src/server/survival/MeleeService.luau`
  - `src/server/survival/DownedInteractionService.luau` (includes `Carry`, `Drop`, `Revive`, `Rob`, `Execute`)
  - `src/server/LimbHealthService.luau`
  - `src/server/PistolService.luau`
  - `src/client/PistolClient.luau`
  - `src/client/SmoothCameraController.luau`

### Execution Sequence
1. **[DONE - `[gemini]`]** Built frozen contracts (`src/shared/survival/*`), updated `WeaponConfig.luau`, built `SandboxWorldBuilder.luau` and `src/client/survival/*`, verified `rojo build` exit 0 (`GUARDRAILS=0`), and released all claims in `log.md`.
2. **[DONE - `[claude]`]** Implemented all 6 server services + 4 surgical edits against the frozen contracts, verified `rojo build` + guardrails, released claims. Exact wiring snippet + follow-ups for Gemini's files are in the `[claude]` entry of `log.md`.
3. **[DONE - `[gemini]`]** Wired `SurvivalBootstrap.luau`, `init.server.luau`, `init.client.luau`, fixed all 6 cross-contract review findings (trauma attribute keys, own-body prompt hiding, Mastery/Perks HUD drawer, README keybinds), verified `rojo sourcemap` + `rojo build` exit `0` & full 39-file guardrail audit, and released all claims. Ready for Studio `F5` Solo + 2-Player playtesting.

## [gemini] 2026-12-05 - Convert Interactive HTML Pitch Deck to Widescreen 10-Page PDF [DONE]
### Goal
Export `docs/team-pitch-deck.html` into a clean, presentation-ready 10-page widescreen PDF (`docs/team-pitch-deck.pdf`) with all interactive tabs/timelines expanded cleanly so zero information is hidden in static PDF format, zero overflow/clipping per page, and full visual verification.

### Steps
1. Write a headless Playwright PDF export script (`scratch/export_pitch_pdf.mjs`) that renders all 10 slides at exact 16:10 widescreen (`1440x900` / `15in x 9.375in`), auto-expands interactive tabs (Story beats, Danger Rings, HZD Parts, Mastery Roles, Weapon Mods, Roadmap Phases) into clean print grids, and asserts zero overflow per slide.
2. Export `docs/team-pitch-deck.pdf`, verify page count = 10 and visually inspect pages.
3. Update `plan.md` (`[DONE]`) and `log.md` (release claim + record verification).

### Files to Touch
- `docs/team-pitch-deck.pdf` (new)

## [gemini] 2026-12-05 - Add Opsi A Story & Worldbuilding (Post-Industrial Collapse) to Plan & Pitch Deck [DONE]
### Goal
Lock the approved Opsi A narrative premise (Post-Industrial Collapse / Core Fracture, mineral-mutated HZD monsters, Iron Wall Shelter vs Ring 2 Outer Villages, Scrap-Modern crafting, Warden vs Smuggler conflict, and Ring 3 Ground Zero mystery) into both `implementation_plan.md` and `docs/team-pitch-deck.html` (expanding to 10 slides with an interactive Story & Visual Direction slide).

### Steps
1. Add the Worldbuilding & Story Premise section to `implementation_plan.md`.
2. Insert interactive Slide 2 ("Cerita & Dunia: 40 Tahun Pasca-Kebocoran") into `docs/team-pitch-deck.html` (10 slides total, keyboard `1`-`9` + `0` for Slide 10, interactive 4-beat Lore Timeline + Visual Direction guide for 3D/Map/VFX teams).
3. Update and run headless Playwright QA (`qa_pitch_deck.mjs`) across desktop (`1280x800`) and mobile (`375x812`), verify zero em dashes/buzzwords/errors/overflow, and visually inspect the new Story slide screenshot.
4. Update `plan.md` (`[DONE]`) and `log.md` (release claim + record QA results).

### Files to Touch
- `docs/team-pitch-deck.html`

## [gemini] 2026-12-05 - Interactive HTML Team Pitch Deck & Crew Breakdown [DONE]
### Goal
Create a standalone, zero-slop interactive HTML presentation (`docs/team-pitch-deck.html`) for the user to pitch the finalized Wall-Bound Survival Hunt MMORPG plan (AoT x MHW x HZD x Lawless PK) to their development team, including all locked `/grill-me` systems, interactive diagrams/simulators, 3 visual theme presets, and a complete team roster & Week-1 kickoff plan.

### Steps
1. Build `docs/team-pitch-deck.html` with 9 varied-layout slides, interactive Danger Ring map, HZD Monster Component inspector, Mastery Role switcher, Weapon Mod Slot simulator, Team Roster filter/table, keyboard navigation, overview grid, and 3 high-contrast WCAG AA themes.
2. Verify zero em dashes, zero buzzwords, zero JS syntax errors, and run headless Playwright QA across desktop & mobile viewports testing every slide, button, tab, interactive diagram, theme switch, and overflow check.
3. Update `plan.md` & `log.md`.

### Files to Touch
- `docs/team-pitch-deck.html`

## [gemini] 2026-12-03 - Fix Severed Limb Colors/Clothing, Layered-Clothing Leg Hiding & Auto-Crawl Recovery on 1-Leg Sever [DONE]
### Goal
Fix three playtest issues with dismemberment and leg-loss recovery:
1. **Exact Avatar Colors & Clothing on Detached Limbs (`LimbHealthService.luau`)**: Preserve original R15 part names (`LeftUpperArm`, `LeftLowerLeg`, `Head`, etc.) inside the detached debris `Model`, clone `BodyColors`, `Shirt`, `Pants`, and `ShirtGraphic` from the source character, and attach a display-only `Humanoid` (`EvaluateStateMachine = false`, `DisplayDistanceType = None`, `HealthDisplayType = AlwaysOff`) so Roblox renders the exact skin tone, shirt sleeves, and pants texture on the flying severed limb.
2. **True Leg Visibility Removal Including Layered Clothing (`LimbHealthService.luau`)**: Hide matching `WrapLayer` / 3D layered accessories (`LeftShoe`, `RightShoe`, `Pants`, `Shorts`, `DressSkirt` on leg sever; `Jacket`, `Sweater`, `Shirt` on arm sever) in addition to weld-attached accessories so 3D layered pants/shoes never stay floating over a severed invisible leg, and restore them cleanly on `Reset All HP`.
3. **Auto-Recover Into Crawl (Ngesot) When Even 1 Leg Is Severed (`ActiveRagdollController.luau` + `LimbHealthService.luau`)**: Add `_requiresCrawl()` (`(HealthLeftBroken and HealthRightBroken) or HealthLeftSevered or HealthRightSevered`) listening to `LimbSevered` attributes on legs. When a leg is severed, the character collapses dramatically (`IsAutoFallRagdoll = true`) and automatically recovers straight into the `Crawl` (ngesot) animation instead of attempting to stand on a missing leg.

### Steps
1. Upgrade `LimbHealthService.luau` (`spawnWeldedSeveredChain` exact R15 appearance cloning, layered-clothing hide/restore, and letting `ActiveRagdollController` handle leg-sever collapse -> auto-crawl).
2. Add `HealthLeftSevered`, `HealthRightSevered`, `_requiresCrawl()`, and `LimbSevered` listeners in `ActiveRagdollController.luau` across `_refreshLegInjuryState`, `_stepRecovery`, `_stepAutoFallRecovery`, `_applyImmediatePreset`, and `SetMode`.
3. Verify via `rojo sourcemap`, `rojo build`, and guardrail scans, then finalize `plan.md` & `log.md`.

### Files to Touch
- `src/server/LimbHealthService.luau`
- `src/shared/ActiveRagdollController.luau`

## [gemini] 2026-12-03 - Dismemberment Polish (Stump Caps, Welded Chains, Blood Burst) & Satisfying Gun Feel (Cam Shake, Body Recoil, Muzzle Flash) [DONE]
### Goal
1. **Polish Dismemberment (`LimbHealthService.luau` + `HitReactionController.luau`)**:
   - Attach clean anatomical **flesh + bone stump caps** (`WeldConstraint`, `Massless = true`, `CanCollide = false`) with a brief crimson `ParticleEmitter` burst right on the parent rig attachment (`NeckRigAttachment`, `Left/RightShoulderRigAttachment`, `Elbow`, `Hip`, `Knee`, etc.) whenever a limb severs, and clean them up completely on `Reset All HP`.
   - **Weld detached limb chains together** (`UpperArm+LowerArm+Hand` or `UpperLeg+LowerLeg+Foot`) into one cohesive spinning physical limb piece instead of 3 disconnected loose blocks, and include attached accessories for ALL severed limbs (not just Head).
   - Ensure `HitReactionController` never tries to `SolveReach` onto a severed invisible limb (redirects wound clutch to parent stump torso/limb instead).
2. **Satisfying Gun Firing Feel (`WeaponConfig.luau`, `SmoothCameraController.luau`, `ActiveRagdollController.luau`, `PistolClient.luau`, `init.client.luau`)**:
   - Add per-weapon attributes `CameraShake`, `FovPunchDeg`, and `BodyRecoil` to `WeaponConfig`.
   - Add crisp **Camera Shake** (position + roll kick with damped oscillation) + **FOV Punch** in `SmoothCameraController:AddRecoilKick`.
   - Add **Shooter Upper-Torso & Shoulder Recoil Kick** (`ActiveRagdollController:TriggerWeaponFireRecoil`) pushing `Waist`, `RightShoulder`, and `RightElbow` back smoothly on every shot so the shooter visibly reacts to firing.
   - Upgrade **Muzzle Flash** in `PistolClient`: crossed bright star flash + dynamic `PointLight` illumination + expanding gunsmoke puff + brass shell casing eject + reticle bloom pulse on every shot.

### Steps
1. Add `CameraShake`, `FovPunchDeg`, `BodyRecoil` attributes to `src/shared/WeaponConfig.luau`.
2. Upgrade `SeverLimb` / `restoreSeveredLimbs` in `src/server/LimbHealthService.luau` (stump caps, welded severed chains, all-limb accessory detach, blood burst emitter) and guard severed wound targets in `src/shared/HitReactionController.luau`.
3. Add camera shake + FOV punch to `src/client/SmoothCameraController.luau`, upper-torso shooter recoil to `src/shared/ActiveRagdollController.luau`, and multi-layer muzzle flash + light + smoke + shell eject + reticle bloom to `src/client/PistolClient.luau`, wired via `src/client/init.client.luau`.
4. Verify via `rojo sourcemap`, `rojo build`, and guardrail scans, then finalize `plan.md` & `log.md`.

### Files to Touch
- `src/shared/WeaponConfig.luau`
- `src/server/LimbHealthService.luau`
- `src/shared/HitReactionController.luau`
- `src/shared/ActiveRagdollController.luau`
- `src/client/SmoothCameraController.luau`
- `src/client/PistolClient.luau`
- `src/server/PistolService.luau`
- `src/client/init.client.luau`

## [gemini] 2026-12-03 - 3-Weapon Arsenal (Pistol, Shotgun, Full-Auto SMG) & Point-Blank Limb Dismemberment [DONE]
### Goal
Add multi-weapon support with configurable point-blank dismemberment (detached physical limb parts flying off on close-range heavy firepower or rapid limb-shredding, restoring cleanly on `Reset All HP`) and full-auto hold-to-fire:
1. Extend `src/shared/WeaponConfig.luau` with `IsAutomatic`, `PelletCount`, `SpreadDeg`, `CanDismember`, `DismemberRangeStuds`, `DismemberRequiresZeroHp`, `DismemberThrowSpeed` attributes and 3 ready presets: `BlockPistol`, `BlockShotgun` (6 pellets, high point-blank power, instant point-blank dismemberment), and `BlockSMG` (fast full-auto `0.085s`, point-blank limb shred at 0 HP).
2. Implement `LimbHealthService.SeverLimb` & `restoreSeveredLimbs` in `src/server/LimbHealthService.luau`: hides the hit peripheral limb + downstream chain (`UpperArm->LowerArm->Hand`, `UpperLeg->LowerLeg->Foot`, `Head` + head accessories), spawns unanchored spinning physical debris clones launched along `bulletDir`, zeroes limb HP, triggers rapid fatal collapse on head sever, and restores every severed limb & accessory cleanly on `Reset All HP`.
3. Guard severed parts (`LimbSevered == true`) in `src/shared/ActiveRagdollController.luau` so invisible severed limbs never re-enable `CanCollide`.
4. Build `BlockShotgun` & `BlockSMG` blocky tools (`Part` + `WeldConstraint`, zero `Motor6D`) in `src/server/PistolService.luau`, add multi-pellet spread raycasting, per-character aggregated impact, and point-blank dismemberment trigger; add hold-LMB automatic firing in `src/client/PistolClient.luau`.

### Steps
1. Extend `src/shared/WeaponConfig.luau` with dismemberment/pellet/auto attributes and 3 presets.
2. Add `SeverLimb` & clean reset restoration in `src/server/LimbHealthService.luau`, plus `LimbSevered` CanCollide guard in `src/shared/ActiveRagdollController.luau`.
3. Add `BlockShotgun` & `BlockSMG` builders + multi-pellet & dismemberment logic in `src/server/PistolService.luau`, and full-auto hold-to-fire in `src/client/PistolClient.luau`.
4. Verify via `rojo sourcemap`, `rojo build`, and guardrail scans, then finalize `plan.md` & `log.md`.

### Files to Touch
- `src/shared/WeaponConfig.luau`
- `src/server/LimbHealthService.luau`
- `src/shared/ActiveRagdollController.luau`
- `src/server/PistolService.luau`
- `src/client/PistolClient.luau`

## [gemini] 2026-12-03 - Attribute-Driven Weapon Config & Distance Falloff / Close-Range Ramp [DONE]
### Goal
Make guns easily configurable via `Tool` attributes (both in Roblox Studio Properties and via `WeaponConfig` presets) so adding new weapons requires zero script changes, and scale damage, bleed, and bullet impact smoothly by shot distance (stronger up close, weaker at long range):
1. Create `src/shared/WeaponConfig.luau` with:
   - Full flat `Tool` attribute schema (`IsBallisticGun`, `WeaponId`, `FireRate`, `MaxRange`, `HeadshotInstantRagdoll`, `CloseRangeStuds`, `CloseRangeDamageMult`, `OptimalRangeStuds`, `MaxDropoffRangeStuds`, `MinRangeDamageMult`, `LimbDamageHead/Torso/Arm/Leg`, `VitalityDamageHead/Torso/Arm/Leg`, `BleedRateHead/Torso/Arm/Leg`, `ImpactHead/Torso/Arm/Leg/Ragdoll`, `StaggerStepSpeed`, `StaggerStepDuration`, `HeadshotThrowPower`, `RecoilPitchDeg`, `RecoilYawDeg`).
   - `WeaponConfig.ApplyAttributesToTool(tool, presetName)` and `WeaponConfig.ReadFromTool(tool)` (live attribute reading so tweaking attributes in Studio takes effect immediately).
   - `WeaponConfig.IsBallisticGun(tool)` so ANY custom `Tool` with `IsBallisticGun = true` works automatically with aiming, tracers, distance-scaled damage, and hit reactions.
   - `WeaponConfig.ComputeDistanceMultiplier(stats, distanceStuds)` implementing close-range bonus ramp (`CloseRangeDamageMult -> 1.0`) and long-range falloff (`1.0 -> MinRangeDamageMult`).
   - `WeaponConfig.EvaluateShot(stats, region, distanceStuds)` returning exact distance-scaled limb damage, vitality damage, bleed rate, and `BulletImpactPayload`.
2. Update `src/server/LimbHealthService.luau` (`ApplyBulletWound` optional `vitalityDamageOverride` & `bleedRateOverride`) and `src/shared/HitReactionController.luau` (`TriggerBulletHit` optional `impactPayload`).
3. Update `src/server/PistolService.luau` & `src/client/PistolClient.luau` to recognize any ballistic gun via `WeaponConfig.IsBallisticGun`, stamp `BlockPistol` attributes automatically, evaluate distance-scaled damage/impact per shot, and read live `FireRate`/`MaxRange`/`Recoil` attributes.

### Steps
1. Create `src/shared/WeaponConfig.luau`.
2. Update `src/server/LimbHealthService.luau` and `src/shared/HitReactionController.luau` to accept weapon-computed wound & impact overrides.
3. Update `src/server/PistolService.luau` and `src/client/PistolClient.luau` to drive all firing/damage/impact from `Tool` attributes.
4. Verify via `rojo sourcemap`, `rojo build`, and guardrail scans, then finalize `plan.md` & `log.md`.

### Files to Touch
- `src/shared/WeaponConfig.luau` (new)
- `src/server/LimbHealthService.luau`
- `src/shared/HitReactionController.luau`
- `src/server/PistolService.luau`
- `src/client/PistolClient.luau`

## [gemini] 2026-12-03 - Modular Rewrite of All 9 Hit-Reaction & Trauma Subsystems (HitReactionController) [DONE]
### Goal
Rewrite all 9 hit-reaction & trauma subsystems cleanly from scratch in a dedicated, conflict-free module (`src/shared/HitReactionController.luau`) with strict single-writer priority arbitration, zero `AssemblyMass` kicks, zero `MaxTorque = 0`, zero `rootPart.Anchored = true`, and full compatibility with the jitter-free `AlignPosition`/`AlignOrientation` kinematic wakeup:
1. **Bullet Impulse**: Local `hitPart.Mass`-scaled micro-impulse + 1 light WASD-like stagger step away from shooter; Headshot triggers immediate `FullRagdoll` with subtle bullet-directed throw & two-hand head clutch; interruptible wakeup if shot while low (`RecoveryAlpha < 0.72`).
2. **Torso Shield**: `1.45s` `TorsoShieldTimer` + `IsChestBleedStumble` protection in `_evaluateOverLean` keeping chest-shot characters upright in `Stumble` above 25% vitality.
3. **Arm-Torque-Drop**: Instant damped limp spring (`MaxTorque = 14..24` by arm HP, never `0`) on wounded arm joints; healthy arm takes priority for clutching/bracing/pushup.
4. **Bleed-Out**: Clean server `LimbHealthService` `TraumaState` + `0.20s` bleed tick synced via attributes to `ActiveRagdollController` and `LimbHUD`, resetting cleanly on `Reset All HP`.
5. **Wound-Clutch ArmIK**: Exact local hit-point reach via `ProceduralArmIK:SolveReach` (chest anti-clip clearance + reachable back/side offset clamp), yielding cleanly to weapon tool and wakeup floor-prop hands.
6. **Agony Curl**: At `VitalityRatio <= 25%`, character collapses to `FullRagdoll` (auto-recovery blocked) and curls protectively on the floor while clutching the wound.
7. **Leg-Writhe**: When shot in the leg while in `FullRagdoll` (both non-fatal `> 25%` and `AgonyCurl`), pulls injured knee up and reaches hands toward leg wound cleanly without blocking `> 25%` auto-recovery.
8. **Mortal Collapse**: At `0%` vitality, 2.6s smooth exponential muscle-torque decay (`>= 5`) as hands slide limp off the wound before final `Humanoid.Health = 0` (`BreakJointsOnDeath = false`).
9. **Gaze / LookAt Reflex**: Smooth `Neck` (+ subtle `Waist` yaw on threat) glance toward shooter (over-shoulder if behind), wall-brace target, or wound, cleanly releasing when idle.

### Steps
1. Create `src/shared/HitReactionController.luau` with strict priority layers and clean host callbacks.
2. Restore clean server `TraumaState` / `ApplyBulletWound` / bleed loop in `src/server/LimbHealthService.luau` and wire `PistolService.luau` + `PistolClient.luau`.
3. Integrate minimal, clean hooks in `src/shared/ActiveRagdollController.luau`, `src/server/NpcWanderService.luau`, and `src/client/init.client.luau`.
4. Verify via `rojo sourcemap`, `rojo build`, guardrail scans, and finalize `plan.md` & `log.md`.

### Files to Touch
- `src/shared/HitReactionController.luau` (new)
- `src/server/LimbHealthService.luau`
- `src/server/PistolService.luau`
- `src/client/PistolClient.luau`
- `src/shared/ActiveRagdollController.luau`
- `src/server/NpcWanderService.luau`
- `src/client/init.client.luau`

## [gemini] 2026-12-02 - Clean Reset of Hit Reaction (Pure Stumble Mode Switch on Hit) & Jitter-Free AlignPosition/Orientation Getup [DONE]
### Goal
1. **Clean Slate on Hit Reaction**: Remove all accumulated bullet hit reaction, bleed-out, agony curl, mortal collapse, wound-clutch ArmIK, gaze reflex, leg-writhe, arm-torque-drop, and bullet impulse code across `PistolService`, `PistolClient`, `LimbHealthService`, `ActiveRagdollController`, `NpcWanderService`, and `init.client.luau`. When shot by the pistol, simply apply normal limb HP damage and switch the hit character directly into `"Stumble"` mode (no knockback impulses, no forced falls) so hit reactions can be rebuilt cleanly from scratch later.
2. **Fix Wakeup Jitter, Hip-Only Snap & NPC Fall-Again Loop**:
   - Replace `rootPart.Anchored = true` (which caused 20Hz replication jitter on NPCs and gravity-free hip dragging) with unanchored `AlignPosition` + `AlignOrientation` (`OneAttachment` on `LowerTorso.Root.Attachment0`) during floor phases (`t < 0.76`) so Roblox replicates silky 60 FPS motion.
   - Ramp ragdoll springs (`t = 0..0.14`) then drive `Core`/`UpperLimbs`/`LowerLimbs` at `IsKinematic = true` (`t = 0.14..0.78`) so the entire body (arms, torso, head, legs via `SolveWorldReach` & `SolveWorldFoot`) executes the full supine (`telentang`) or prone (`tengkurep`) getup instead of only moving the hip and snapping.
   - Reach 100% upright `rotStand` and `standHeight` before releasing aligners & handing over to `Running` + `Animate` at `t = 0.76`, with clean `PostRecoveryGraceTimer = 2.6s` and zeroed stumble springs so NPCs never fall repeatedly after standing up.

### Steps
1. Strip bullet hit reaction & bleed/trauma code from `src/server/PistolService.luau`, `src/client/PistolClient.luau`, `src/server/LimbHealthService.luau`, `src/client/init.client.luau`, and `src/server/NpcWanderService.luau`.
2. Strip bullet hit reaction / wound-clutch / gaze / trauma code from `src/shared/ActiveRagdollController.luau` and upgrade `_stepRecovery` / `SetMode` / `Destroy` with `AlignPosition` + `AlignOrientation` + kinematic floor getup.
3. Verify via `rojo sourcemap`, `rojo build`, and guardrail scans, then finalize `plan.md` & `log.md`.

### Files to Touch
- `src/server/PistolService.luau`
- `src/client/PistolClient.luau`
- `src/server/LimbHealthService.luau`
- `src/client/init.client.luau`
- `src/server/NpcWanderService.luau`
- `src/shared/ActiveRagdollController.luau`

## [gemini] 2026-12-02 - Distinct Supine (Telentang) vs Prone (Tengkurep) Quintic Getup Animations & Silky Auto/Manual Recovery [DONE]
### Goal
Make both manual (`Z`/`X`) and automatic (`AutoRecover` via `_stepAutoFallRecovery`) ragdoll getups noticeably smoother, free of physics jitter, and clearly differentiated between supine (`telentang`) and prone (`tengkurep`) poses:
1. **Separate Telentang vs Tengkurep Choreography (`_stepRecovery`)**:
   - **Tengkurep (`WakeupFaceUp == false`)**: Chest-down roll -> both palms plant under shoulders (`SolveWorldReach`) for a push-up -> healthier foot plants forward (`SolveWorldFoot`) into sprinter lunge -> push upright.
   - **Telentang (`WakeupFaceUp == true`)**: Ab-curl & hip-sit onto one buttock/hip (`+0.56` rad sit-up pitch instead of flipping upside down) with **rear support palm behind the hip** (`SolveWorldReach`) and opposite counterweight arm reaching forward while knees tuck up in front (`SolveWorldFoot`) -> push weight forward off rear prop hand onto planted feet -> drive upright smoothly.
2. **Silky-Smooth Quintic Curves & Zero Physics Jitter**:
   - Replace cubic smoothstep in `_stepRecovery` with `C2`-continuous quintic smootherstep (`quintic01`: `6t^5 - 15t^4 + 10t^3`) and interpolate height cleanly from exact `WakeupStartY - floorY` (zero initial velocity pop).
   - Anchor `HumanoidRootPart` cleanly during the floor phases (`t < 0.78` on `IsLocalOwner`, guaranteed unanchored at `t >= 0.78`, `t >= 1.0`, `SetMode("FullRagdoll")`, and `Destroy()`) so `196.2` stud/s² gravity never pulls the rig down between `PreSimulation` frames.
   - Have `Observer` clients yield to replicated owner/server poses during `IsRecoveringFromRagdoll` instead of writing competing out-of-sync IK constraints, and let `NpcWanderService` start fading in `IdleTrack` at `t >= 0.78` (`GetRecoveryAlpha`) so NPC auto/manual getups blend smoothly without an animation pop at `t = 1.0`.

### Steps
1. Expose `GetRecoveryAlpha` in `src/shared/ActiveRagdollController.luau` and blend `NpcIdleAnim` cleanly at `t >= 0.78` in `src/server/NpcWanderService.luau`.
2. Rewrite `ActiveRagdollController:_stepRecovery` (`FromRagdoll`), `SetMode`, and `Destroy` with quintic curves, `HumanoidRootPart` floor-phase stabilization, distinct supine vs prone trajectories, and clean observer/Stumble handoff.
3. Verify via `rojo sourcemap`, `rojo build`, and guardrail scans, then finalize `plan.md` & `log.md`.

### Files to Touch
- `src/shared/ActiveRagdollController.luau`
- `src/server/NpcWanderService.luau`

## [gemini] 2026-12-02 - Bulletproof Chest-Shot Stumble Stability & Grounded IK-Locked Getup Animation [DONE]
### Goal
Fix two remaining playtest issues:
1. **Chest Shots Still Causing Easy Falls**:
   - In `src/shared/LimbConfig.luau`, tune `Torso` vitality loss (`22 -> 14`) and bleed rate (`6.2 -> 3.2/s`) so 1-4 torso shots keep targets staggering/clutching in `Stumble` longer before entering `<= 25%` agony curl.
   - In `src/shared/ActiveRagdollController.luau`: during bleeding `Stumble` with healthy legs, skip `supportCollapse` (never false-ragdoll someone with healthy legs just for hunching in chest pain), raise lean tolerance (`68°` / `78°`), keep `Core.MaxTorque` floor firm (`>= 680`), reduce drunk lateral drift/pitch while clutching chest (`0.35x` drift, `0.55x` sway), and remove `exhaustHunch` over-bending (`<= 0.36` rad) so chest shots always stumble with a light WASD-tap step instead of collapsing.
2. **Natural Grounded Getting-Up Animation**:
   - Add `ProceduralFootIK:SolveWorldFoot(...)` in `src/shared/ProceduralFootIK.luau` (reusing `solveTwoBoneLeg`) to lock feet onto exact world floor positions (`floorY`) at any pelvis height.
   - Overhaul `ActiveRagdollController:_stepRecovery` (`FromRagdoll`): smoothly SLERP `HumanoidRootPart`'s actual world orientation from `WakeupStartWorldRot` -> side/prone roll -> athletic forward crouch -> upright (`0.0s` snap), lift knees/shins cleanly over the floor (`LowerLegs/Feet CanCollide = false` until recovery hands over), keep hands off the floor until rolled chest-down (`t >= 0.26`) before pushing up via `SolveWorldReach`, lock both feet onto `floorY` via `SolveWorldFoot` into a true front-foot sprinter lunge -> push up to standing, then blend cleanly into `Running` + `Animate` at `t >= 0.78`.

### Steps
1. Update torso damage/bleed pacing in `src/shared/LimbConfig.luau`.
2. Add `ProceduralFootIK:SolveWorldFoot` in `src/shared/ProceduralFootIK.luau`.
3. Harden chest-shot `Stumble` stability and rewrite `_stepRecovery` (`FromRagdoll`) in `src/shared/ActiveRagdollController.luau`.
4. Verify via `rojo sourcemap`, `rojo build`, and guardrail scans, then finalize `plan.md` & `log.md`.

### Files to Touch
- `src/shared/LimbConfig.luau`
- `src/shared/ProceduralFootIK.luau`
- `src/shared/ActiveRagdollController.luau`

## [gemini] 2026-12-02 - Tune NPC WalkSpeed, Shot-Arm Torque Drop, Anti-Clip Cross-Body ArmIK & Light Stumble Push on Chest Shots [DONE]
### Goal
Address 4 gameplay & realism refinements requested after playtesting:
1. **Lower NPC WalkSpeed**: Reduce `NpcWanderService` walking speed (`16 -> 10` stud/s) and scale `Stumble` walk speed proportionally to `OriginalWalkSpeed` so NPCs walk and stumble calmly instead of jogging.
2. **Immediate Shot-Arm MaxTorque Drop**: Detect damage on left/right arm limbs (`ArmNameSet`) via `LimbHealth` attributes + `TriggerBulletReaction` and immediately switch the struck arm's `UpperLimbs` joints (`Shoulder`/`Elbow`/`Wrist`) to low-torque limp springs (`IsKinematic = false`, `MaxTorque = 14..24` scaled by remaining HP, never `0`), persisting cleanly until healed.
3. **Prevent Opposite-Arm Body Clipping**: In `ProceduralArmIK`, orient `elbowPole` forward (`-Z`) for cross-body/front-torso reaches instead of backward (`+Z`) and clamp target coordinates against `UpperTorso` depth/reach limits (with inward-front grip coordinates for opposite-arm wounds in `ActiveRagdollController`) so the holding arm never cuts through the torso.
4. **Chest Shot = Stumble Mode + Light Single-Tap WASD Nudge Away From Shooter (No Fall)**: On torso/chest shots (`UpperTorso` / `LowerTorso`) above the 25% agony curl threshold, keep `Core` firm in `_applyBulletPhysicsWindow`, reduce excessive torso impulse/recoil pitch, trigger a brief single-tap WASD stagger step (`CatchStep` ~0.22s away from shooter along `flatUnit`, fixing `CatchStepHoldTimer` countdown consistency in `Stumble`), and guard `_evaluateOverLean` against false chest-hunch falls.

### Steps
1. Reduce `NPC_WALK_SPEED` to `10` in `src/server/NpcWanderService.luau`.
2. Add `LeftArmNames`, `RightArmNames`, and `ArmNameSet` in `src/shared/LimbConfig.luau`.
3. Update `src/shared/ProceduralArmIK.luau` with forward cross-body `elbowPole` and torso-clearance clamping.
4. Update `src/shared/ActiveRagdollController.luau` for wounded-arm torque drop, opposite-arm inner-front grip, NPC stumble speed scaling, unified `CatchStepHoldTimer`, light torso WASD-tap stagger, and torso over-lean fall protection.
5. Verify via `rojo sourcemap`, `rojo build`, and guardrail scans, then finalize `plan.md` & `log.md`.

### Files to Touch
- `src/server/NpcWanderService.luau`
- `src/shared/LimbConfig.luau`
- `src/shared/ProceduralArmIK.luau`
- `src/shared/ActiveRagdollController.luau`

## [gemini] 2026-12-02 - Euphoria Upgrade Phase 2: Gaze/LookAt Reflex, Backshot & Leg-Grab Writhe, and Interruptible Injury-Aware Wakeup [DONE]
### Goal
Implement Phase 2 of the GTA IV / RDR2 Euphoria physics upgrade (lightweight for 10-30 NPCs & multiplayer, preserving Observer LOD and zero regressions to Stumble/Fall/4-phase Wakeup):
1. **Gaze / LookAt Reflex (`_stepGazeLookAt`)**: Smoothly turn `Neck` (and subtle `Waist` yaw on threat) toward the shooter direction after getting hit (zero new remotes, computed from replicated `BulletHit`), toward the wall when bracing, or subtly down at an active wound, clamped strictly to natural human limits (`±0.62` rad yaw, `±0.40` rad pitch).
2. **Backshot & Ground Leg-Grab Writhe**:
   - Backshot (`localDir.Z < -0.25` / torso `Z > 0.14`): forward chest arch/lunge, head shock snap + over-shoulder twist, and reachable side-flank wound clamping (`resolveReachableWoundOffset`) so arms never clip through the ribcage.
   - Ground Leg-Grab Writhe: in `FullRagdoll` with a leg wound (both non-fatal `> 25%` vitality and fatal `<= 25%` agony curl), pull the wounded knee up toward chest while the healthy leg kicks/braces weakly, curl torso/head toward the shot leg, and reach both hands onto the exact leg wound via `ProceduralArmIK:SolveReach` without breaking auto-recovery above `25%`.
3. **Interruptible & Injury-Aware 4-Phase Wakeup**:
   - Shooting a character during `Recovering` interrupts wakeup back into `FullRagdoll` on headshots or torso/leg hits while low (`RecoveryAlpha < 0.76`) or critically bleeding (`VitalityRatio <= 0.45`), restoring `HipHeight` and syncing multiplayer/NPC via `OnAutoModeChanged`.
   - Wounded/limping characters take longer to rise (`1.85s -> 2.55s`), plant their **healthy leg** forward as the lunge leg, push off one-handed while keeping the other hand guarding their bleeding wound, and show subtle strain tremor/hunch.

### Steps
1. Add `GazeThreatDuration`, `GazeMaxYawRad`, `GazeMaxPitchRad`, and `GazeSmoothRate` to `RagdollConfig.Euphoria` in `src/shared/RagdollConfig.luau`.
2. Update `src/shared/ActiveRagdollController.luau` with helpers (`getLegWoundSide`, `resolveReachableWoundOffset`), interruptible wakeup + threat gaze capture in `TriggerBulletReaction`, backshot recoil in `_stepBulletReaction`, backshot clamping + leg-grab writhe in `_stepWoundClutchAndVitality`, `_stepGazeLookAt`, and injury-aware 4-phase wakeup in `SetMode` / `_applyImmediatePreset` / `_stepRecovery`.
3. Verify via `rojo sourcemap`, `rojo build`, and guardrail scans, then finalize `plan.md` & `log.md`.

### Files to Touch
- `src/shared/RagdollConfig.luau`
- `src/shared/ActiveRagdollController.luau`

## [gemini] 2026-12-02 - Calibrate Pistol Impact Force (Use Part Mass Instead of Full AssemblyMass So Chest Shots Stagger Without Knockdown) [DONE]
### Goal
Fix overly strong pistol knockback that launched and knocked characters into `FullRagdoll` on chest shots (`UpperTorso` / `LowerTorso`).

### Root Cause
`TriggerBulletReaction` in `src/shared/ActiveRagdollController.luau` multiplied localized `hitPart:ApplyImpulseAtPosition` calls by `hitPart.AssemblyMass` (~22+ units for the whole character) on top of `rootPart.AssemblyMass * 9.2`, injecting ~33.2 stud/s of whole-body velocity per shot while dropping `Core.MaxTorque` to `560`.

### Steps
1. Replace `hitPart.AssemblyMass` with `hitPart.Mass` in `src/shared/ActiveRagdollController.luau` and recalibrate standing, headshot, and ragdoll impulse scales, `_applyBulletPhysicsWindow`, and catch-step stagger speeds.
2. Lower `FALLBACK_HIT_IMPULSE_SCALE` (`12.0 -> 4.0`) in `src/server/PistolService.luau`.
3. Verify via `rojo sourcemap`, `rojo build`, and guardrail scans, then finalize `plan.md` & `log.md`.

### Files to Touch
- `src/shared/ActiveRagdollController.luau`
- `src/server/PistolService.luau`

## [gemini] 2026-12-02 - Natural 4-Phase Procedural Roll, Floor-Hand Pushup & Lunge Wakeup Animation [DONE]
### Goal
Replace the stick-like ("tongkat") vertical-snap recovery in `src/shared/ActiveRagdollController.luau` with a natural 4-phase GTA IV / RDR2-style procedural getup (~1.85s standing, ~1.05s broken-leg crawl):
1. Delay `GettingUp`/`Running` suspension and `rootPart.CanCollide` until `t >= 0.72`, keeping `Humanoid` in `Physics` while the character is on the ground so Roblox never yanks `HumanoidRootPart` upright into mid-air like a floating stick.
2. Anchor `t = 0` seamlessly to the ragdoll's exact lying `Position.Y` and `WakeupStartLocalRot` (zero snap), then interpolate through 4 articulated phases: (1) Roll onto hip & gather hands -> (2) Push chest up with both palms planted on the actual floor via `ProceduralArmIK:SolveWorldReach` while tucking one leg forward into a sprinter lunge -> (3) Shift torso weight forward over the planted front foot and drive upright from lunge/squat -> (4) Hand over smoothly to `Running` + ramped `HipHeight` + live `Animate` Idle/Walk blend.

### Steps
1. Add wakeup pose-tracking fields (`WakeupUprightRot`, `WakeupStartLocalRot`, `WakeupStartY`, `WakeupRollDir`) in `src/shared/ActiveRagdollController.luau`.
2. Update `SetMode` (`fromRagdoll` initialization without early `GettingUp`/`CanCollide` snap) and rewrite `_stepRecovery` with the 4-phase choreography + `SolveWorldReach` floor hand placement + `HipHeight` ramp handover.
3. Verify via `rojo sourcemap`, `rojo build`, and guardrail scans, then finalize `plan.md` & `log.md`.

### Files to Touch
- `src/shared/ActiveRagdollController.luau`

## [gemini] 2026-12-01 - Fix Ragdoll Wakeup Stiffness, Soft Physics-Spring Getup & Clean Animate Recovery [DONE]
### Goal
Fix the `FullRagdoll` wakeup stiffness bug (`C` -> `Z` / auto-recovery) in `src/shared/ActiveRagdollController.luau`:
1. Stop toggling `PlatformStand = true` in `_applyHumanoidPhysicsState(true)` and cleanly toggle the local `Animate` script off during ragdoll (`Physics`) and back on with `Running` state handoff during wakeup (`t >= 0.70`) so Roblox animations never freeze stiff on getup.
2. Keep non-root joints non-kinematic (`IsKinematic = false`) with a smooth physics spring ramp until `t >= 0.85`, soften root uprighting, and blend un-multiplied getup poses via `_blendOverlayAbsolute` into live `Idle`/`Walk` tracks.
3. Guarantee `Animate.Enabled` is restored on `t >= 1.0` and `Destroy()`.

### Steps
1. Add `_setAnimateScriptEnabled`, `AnimateDisabledByRagdoll`, and `WakeupAnimateRestored` in `src/shared/ActiveRagdollController.luau`.
2. Update `_applyHumanoidPhysicsState`, `_stepRecovery`, `SetMode`, and `Destroy()`.
3. Verify via `rojo sourcemap`, `rojo build`, and guardrail scans, then finalize `plan.md` & `log.md`.

### Files to Touch
- `src/shared/ActiveRagdollController.luau`

## [gemini] 2026-12-01 - Fix Stumble Leg Floppiness, Remove Destructive Joint Limit Overrides & Clean Humanoid-State Fall Ragdoll [DONE]
### Goal
Fix the two Phase 1 playtest regressions:
1. Restore crisp, natural `Stumble` (Mode `X`) legs by removing destructive `BallSocketConstraint`/`HingeConstraint` overrides (`ConfigureAnatomicalLimits`), preserving healthy `LowerLimbs` stiffness during chest/torso bleeding, and keeping `Root` vertical dip pre-IK instead of post-IK.
2. Replace robotic mid-air flailing/squatting with clean Roblox `Humanoid` state integration (`Freefall`, `Landed`, `PlatformStand`, `Physics`) + `Animator` track cleanup and subtle compliant face-forward impact bracing.

### Steps
1. Remove `RigUtils.ConfigureAnatomicalLimits` from `src/shared/RigUtils.luau`, `src/server/RagdollRigSetup.luau`, and `src/shared/ActiveRagdollController.luau`.
2. Update `RagdollConfig.Euphoria` in `src/shared/RagdollConfig.luau` with `Freefall`/`Landed` drop & speed thresholds.
3. Update `src/shared/ActiveRagdollController.luau`: track `Humanoid.StateChanged` (`Freefall`/`Landed`), clean `_applyHumanoidPhysicsState`/`_stepRecovery`/`Destroy()`, keep `LowerLimbs` crisp in `Stumble` + pre-IK dip, guard `_evaluateOverLean` while `IsFreefalling`, and replace `_stepCatchFallAndAirborne` with low-torque physics-first impact bracing.
4. Verify via `rojo sourcemap`, `rojo build`, and guardrail scans, then finalize `plan.md` & `log.md`.

### Files to Touch
- `src/shared/RigUtils.luau`
- `src/server/RagdollRigSetup.luau`
- `src/shared/RagdollConfig.luau`
- `src/shared/ActiveRagdollController.luau`

## [gemini] 2026-12-01 - Euphoria Upgrade Phase 1: Distance/State LOD, Anatomical Joint Limits, CatchFall/Airborne Flail & Wall Brace [DONE]
### Goal
Deliver Phase 1 of the GTA IV / RDR2 Euphoria physics upgrade engineered to stay lightweight for 10-30 NPCs & multiplayer:
1. **Smart Distance + State LOD**: Skip 60Hz observer visuals beyond `105` studs from camera and stagger all environment raycasts at `~13.3 Hz` (`0.075s` with per-rig random phase offset).
2. **Anatomical Joint Limits & Heavy Joint Friction**: Tune native Avatar Joint Upgrade `BallSocketConstraint` / `HingeConstraint` stops (`LimitsEnabled`, `TwistLimitsEnabled`, `Restitution = 0`, subtle `MaxFrictionTorque`) automatically on rig setup so joints never snap backwards or noodle-flop during hard tumbles.
3. **CatchFall + Airborne Flail**: Conscious characters falling in `FullRagdoll` windmill/pedal in mid-air (`height > 4.6` studs, `velY < -6.5`) and extend palms toward predicted ground/wall impact points via `ProceduralArmIK:SolveWorldReach` + chin tuck / knee bend to break their fall (respecting natural GTA IV hand priority with wounds).
4. **ReachForWall / Wall Brace**: Stumbling, limping, or bleeding characters probe nearby collidable walls (`~13.3 Hz` staggered) and plant their **free hand** flat onto the wall via `ProceduralArmIK:SolveWorldReach`, gaining subtle physical push-off stabilization while the hurt hand stays on the wound.

### Steps
1. Add `RagdollConfig.Euphoria` config block in `src/shared/RagdollConfig.luau`.
2. Add `RigUtils.ConfigureAnatomicalLimits(character)` in `src/shared/RigUtils.luau` and call it in `src/server/RagdollRigSetup.luau`.
3. Add `ProceduralArmIK:SolveWorldReach(...)` in `src/shared/ProceduralArmIK.luau`.
4. Upgrade `src/shared/ActiveRagdollController.luau` with Observer distance LOD, staggered environment probe scheduler, `_stepCatchFallAndAirborne(dt)`, and `_stepWallBrace(dt)` honoring natural GTA IV arm priority.
5. Verify via `rojo sourcemap`, `rojo build`, and guardrail scans (`Motor6D`/`.C0`/`.C1`/`MaxTorque = 0`/em-dash), then finalize `plan.md` & `log.md`.

### Files to Touch
- `src/shared/RagdollConfig.luau`
- `src/shared/RigUtils.luau`
- `src/shared/ProceduralArmIK.luau`
- `src/server/RagdollRigSetup.luau`
- `src/shared/ActiveRagdollController.luau`

## [gemini] 2026-12-01 - Critical Low-HP Agonal Curl-Up On Ground Until Death (No Forced Stand-Up Below 25% Vitality) [DONE]
### Goal
When a bleeding character's vitality drops to or below `25%` (`LimbConfig.CriticalCurlThresholdRatio`), stop forcing them to stand or recover — collapse them into `FullRagdoll` and play a physically grounded fetal/agonal curl-up animation on the ground (tucked knees, hunched trembling spine, hands clutching the exact bullet wound via `ProceduralArmIK`) that progressively weakens until `0%` vitality, where the curled limbs slowly relax and go completely limp on death.

### Steps
1. Add `CriticalCurlThresholdRatio = 0.25` and `IsAgonyCurlAttribute = "ActiveIsAgonyCurl"` to `src/shared/LimbConfig.luau`.
2. Update `src/server/LimbHealthService.luau`: set `ActiveIsAgonyCurl = true` and drop to `"FullRagdoll"` when `VitalityRatio <= 0.25` (with slightly lingering agonal bleed pace so the curl-up phase reads clearly before death), and clear cleanly on `ResetCharacterHealth`.
3. Update `src/server/NpcWanderService.luau` to pause wandering/tracks while `ActiveIsAgonyCurl == true`.
4. Upgrade `src/shared/ActiveRagdollController.luau`:
   - Sync `IsAgonyCurling` attribute, block `_stepAutoFallRecovery` when `IsAgonyCurling` so they never get forced back upright.
   - Drive soft-active fetal curl-up (`Waist`, `Neck`, staggered tucked `Hips`/`Knees`/`Ankles`, subtle writhing & shivering) + exact-spot `ProceduralArmIK` wound clutch while curled in `FullRagdoll`, scaling muscle strength smoothly down toward `0%` and softly uncurling into lifeless ragdoll during `IsMortallyDying`.
5. Surface `Curling in Pain (XX%)` in `LimbHUD` via `src/client/init.client.luau`.
6. Verify with `rojo sourcemap`, `rojo build`, and guardrail scans, then finalize `plan.md` & `log.md`.

### Files to Touch
- `src/shared/LimbConfig.luau`
- `src/server/LimbHealthService.luau`
- `src/server/NpcWanderService.luau`
- `src/shared/ActiveRagdollController.luau`
- `src/client/init.client.luau`

## [gemini] 2026-12-01 - Foot-Support-Only Standing Ragdoll Threshold & Instant Headshot Ragdoll With Two-Hand Head Clutch + Subtle Throw [DONE]
### Goal
1. Prevent body shots from prematurely forcing `FullRagdoll`: remove scripted tilt/single-leg knockdown in `TriggerBulletReaction`, calibrate standing bullet knockback so targets stagger without instantly toppling, and tune `_evaluateOverLean` + `RagdollConfig.OverLean` so standing/stumbling characters only ragdoll when their feet (`LeftFoot`/`RightFoot`) genuinely fall far from `HumanoidRootPart`/CoM or extreme tilt makes recovery impossible.
2. Make any `Head` shot immediately trigger `FullRagdoll` with a subtle directional impact throw away from the shot (`Head` impulse + subtle `Root` push/topple torque) while both hands actively reach and clutch the exact bullet spot on `Head` via `ProceduralArmIK` even while tumbling on the floor, then gradually lose strength and slip limp on mortal death.

### Steps
1. Tune `RagdollConfig.OverLean` thresholds in `src/shared/RagdollConfig.luau` so hunching/stumbling in pain does not false-trigger angle collapse while feet are still underneath root.
2. Update `src/server/PistolService.luau` to immediately switch `Head` shots to `"FullRagdoll"` while keeping chest/torso/bleeding shots in `"Stumble"`.
3. Update `src/shared/ActiveRagdollController.luau`:
   - `TriggerBulletReaction`: add immediate headshot ragdoll + subtle directional throw + head-clutch hold; remove premature body-shot knockdown and soften standing root knockback so catch-steps can recover unless feet genuinely lag far behind root.
   - `_evaluateOverLean`: measure real foot-to-root & CoM support distance cleanly so falls happen only when feet cannot support the root.
   - `_stepWoundClutchAndVitality`: keep active clutching `UpperLimbs` torque + two-hand `ProceduralArmIK` head clutch running during headshot `FullRagdoll`, smoothly fading to limp on `IsMortallyDying`.
4. Verify with `rojo sourcemap`, `rojo build`, and guardrail scans, then finalize `plan.md` & `log.md`.

### Files to Touch
- `src/shared/RagdollConfig.luau`
- `src/server/PistolService.luau`
- `src/shared/ActiveRagdollController.luau`

## [gemini] 2026-12-01 - Realistic Bleeding Out, Exact-Spot 2-Bone Arm IK Wound Clutch, Progressive Weakening & Limp Mortal Collapse [DONE]
### Goal
Upgrade the injury system to realistic gunshot trauma:
1. Shooting vital zones (chest `UpperTorso`, belly `LowerTorso`, `Head`, or stacking wounds) immediately transitions the target into Mode `"X"` (`Stumble`) and starts server-authoritative bleeding.
2. Solve real **2-Bone Analytical Arm IK** (`ProceduralArmIK.luau`) so the character's hand literally presses onto the exact 3D bullet-impact point (`ActiveWoundLimb`, `ActiveWoundOffset`, `ActiveWoundNormal`) even while stumbling and swaying in Mode `"X"`.
3. Drain limb HP and character `VitalityRatio` smoothly over time (`LimbHealthService` Heartbeat loop), progressively weakening joint torques (`Core`/`UpperLimbs`/`LowerLimbs`, keeping `Root` protected and all torques `>= 5`), slowing `WalkSpeed`, deepening pain hunch/head droop, and finally collapsing into a 2.4s fading-tension limp death (`FullRagdoll`, `BreakJointsOnDeath = false`, no auto-recovery) once health reaches `0`.

### Steps
1. Extend `src/shared/LimbConfig.luau` with vitality/bleeding constants & attribute names.
2. Create `src/shared/ProceduralArmIK.luau` implementing analytical Law-of-Cosines 2-Bone Arm IK (`SolveReachToLocalPoint` / `SolveReachToWorldPoint`) using `AnimationConstraint.Transform` only (zero `Motor6D`).
3. Extend `src/server/LimbHealthService.luau` with `ApplyBulletWound`, per-character bleeding tracker, `Heartbeat` bleed tick updating limb HP + `VitalityRatio` + `Humanoid.Health` + `LimbStateSync`, mortal collapse trigger (`IsMortallyDying = true`, `FullRagdoll`) -> delayed `Humanoid.Health = 0`, and full revive/cleanup in `ResetCharacterHealth`.
4. Update `src/server/RagdollRigSetup.luau`, `src/server/NpcWanderService.luau`, and `src/server/PistolService.luau`: set `BreakJointsOnDeath = false`, pause NPC AI while dying, pass exact part-local hit offset/normal into `ApplyBulletWound`, and trigger `Stumble` (Mode `"X"`) immediately on vital/chest shots.
5. Upgrade `src/shared/ActiveRagdollController.luau`: bind wound/vitality attributes, drive exact-spot `ProceduralArmIK` wound-clutching during `Stumble`/`Limp`/`ActiveWalk`, scale muscle strength + walk speed + hunch progressively as `VitalityRatio -> 0`, execute 2.4s fading-strength limp collapse on `IsMortallyDying`, and preserve corpse `CanCollide` in `Destroy()`.
6. Update `src/client/init.client.luau` to surface live Bleeding/Vitality percentage in `LimbHUD`.
7. Verify with `rojo sourcemap`, `rojo build`, and guardrail scans (`Motor6D`/`.C0`/`.C1`/`MaxTorque = 0`/em-dash), then finalize `plan.md` & `log.md`.

### Files to Touch
- `src/shared/LimbConfig.luau`
- `src/shared/ProceduralArmIK.luau` (new)
- `src/shared/ActiveRagdollController.luau`
- `src/server/LimbHealthService.luau`
- `src/server/RagdollRigSetup.luau`
- `src/server/NpcWanderService.luau`
- `src/server/PistolService.luau`
- `src/client/init.client.luau`

## [gemini] 2026-12-01 - Fix GTA V Shoulder Camera Crash (UserGameSettings:GetCameraYInvertValue) & Direct Character Yaw Aiming [DONE]
### Goal
Fix the runtime error in `SmoothCameraController` (`UserGameSettings.MouseYInvert` -> `UserGameSettings:GetCameraYInvertValue()`) that froze the `Scriptable` camera in place on equip, and directly align character yaw smoothly with the GTA V shoulder camera when upright and armed.

### Steps
1. Fix `SmoothCameraController.luau`: replace invalid `UserGameSettings.MouseYInvert` with safe `UserGameSettings:GetCameraYInvertValue()`, lock `MouseBehavior` immediately on `_enterShoulderCam`, and smoothly align upright `HumanoidRootPart` yaw to `ShoulderYaw` when `CanRotateCharacterProvider()` allows (restoring `Humanoid.AutoRotate` cleanly on exit/ragdoll/destroy).
2. Pass `canRotateCharacterProvider` into `SmoothCameraController.new` in `src/client/init.client.luau`.
3. Verify via `rojo sourcemap`, `rojo build`, and guardrail scans, then finalize `plan.md` & `log.md`.

### Files to Touch
- `src/client/SmoothCameraController.luau`
- `src/client/init.client.luau`

## [gemini] 2026-12-01 - Fix Wakeup Recovery Animation, GTA V Over-the-Shoulder Weapon Camera & Heavy Euphoria Bullet Impact [DONE]
### Goal
Fix three playtest issues cleanly in one cohesive pass:
1. **Fix Wakeup (`Recovering`) animation** in `ActiveRagdollController`: eliminate `FallingDown` stalls, stiff `CFrame.identity` plank spin, duplicate `SetMode` recovery resets, and observer desync by implementing a real deterministic procedural floor-getup sequence (face-down push-up vs face-up sit-up -> staggered crouch rise -> smooth uncurl into `ActiveWalk`/`Limp`/`Crawl`/`Stumble`) while locking out `FallingDown`/`Ragdoll` states and floor limb collisions during getup.
2. **Upgrade armed camera to GTA V Over-the-Shoulder (`SmoothCameraController` + `PistolClient` + `PistolService`)**:
   - Switch to smooth `Scriptable` GTA V over-the-right-shoulder camera while holding `BlockPistol` (mouse-locked `LockCenter`, `MouseIconEnabled = false`, scroll zoom, RMB ADS zoom/FOV tighten, wall-collision raycast, recoil kick, and camera-pitch arm aiming so the pistol visibly aims up/down).
   - Add a minimal GTA V 4px center aim dot (with brief red hit-confirm flash, zero floating cursor) and pass exact 3D `aimPoint` to `PistolService` so server muzzle raycasts converge directly onto the exact aimed limb without third-person parallax/latency misses.
3. **Make bullet impact unmistakably felt & seen** (`ActiveRagdollController` + `PistolService`):
   - Add a `0.32s` active-physics impact window (temporarily setting hit upper-body/hit-leg joints to non-kinematic damped springs while keeping `Root` kinematic & protected) + strong localized `hitPart:ApplyImpulseAtPosition` whip on the exact shot limb.
   - Add weighty root knockback + forced Euphoria backward stagger step (`IsCatchStepping` so `NpcWanderService` yields cleanly during stagger) + critical/fatal knockdown into `FullRagdoll` when legs break or hit off-balance.
   - Strengthen anatomical wound-clutching poses & pain hunch (`Head`, `UpperTorso`, `LowerTorso`, `Left/Right Arms`, `Left/Right Legs`) so every shot triggers an unmistakable physical whip followed by clutching the exact shot spot.

### Steps
1. Update `src/shared/ActiveRagdollController.luau`:
   - Fix `_stepRecovery` & `SetMode` with face-up/face-down procedural getup animation, `FallingDown`/`Ragdoll` guard during wakeup, duplicate-recovery guard, and clean `WalkSpeed`/`AutoRotate` ramp.
   - Upgrade `TriggerBulletReaction` & `_stepBulletReaction` with `0.32s` non-kinematic impact physics window (excluding `Root`), localized limb `ApplyImpulseAtPosition`, strong root knockback + forced backward Euphoria stagger step, heavy-hit ragdoll collapse on critical leg/balance breaks, stronger anatomical wound-clutch poses, and `SetWeaponAimPitch` for GTA V pistol arm aiming.
2. Update `src/client/SmoothCameraController.luau`:
   - Implement GTA V over-the-shoulder `Scriptable` camera when `AimLockActive` (mouse delta rotation respecting user sensitivity/invert, scroll zoom, RMB ADS zoom + FOV lerp, recoil kick spring, anti-wall-clip raycasts, seamless handoff to/from `Custom` camera).
3. Update `src/server/PistolService.luau`:
   - Accept exact world `aimPoint: Vector3` (with backward-compatible direction fallback & range/NaN validation) so server computes `(aimPoint - rayOrigin).Unit` for dead-accurate third-person hits without parallax drift.
4. Update `src/client/PistolClient.luau` & `src/client/init.client.luau`:
   - Wire GTA V shoulder camera, RMB ADS, scroll zoom, recoil kick, camera-pitch weapon arm aiming, minimal 4px GTA V center dot with hit-confirm flash (no floating cursor), and `aimPoint` firing.
5. Verify via `rojo sourcemap`, `rojo build`, guardrail scans (`Motor6D`/`.C0`/`.C1`/`MaxTorque = 0`/em-dash), and finalize `plan.md` & `log.md`.

### Files to Touch
- `src/shared/ActiveRagdollController.luau`
- `src/client/SmoothCameraController.luau`
- `src/server/PistolService.luau`
- `src/client/PistolClient.luau`
- `src/server/PistolService.luau`
- `src/client/init.client.luau`

## [gemini] 2026-11-27 - Remove Custom Cursor, Enforce Camera Mouse-Lock & Add Biomechanical Bullet Impact + Wound-Clutch Reaction [DONE]
### Goal
1. Remove the custom crosshair/cursor ScreenGui from `PistolClient` completely and enforce smooth third-person mouse-locked aiming (`MouseBehavior = LockCenter` + `UserGameSettings.RotationType = CameraRelative` on `RenderPriority.Camera + 1`, with automatic unlock on unequip / ESC menu / chat / holding `LeftAlt`, plus subtle over-the-shoulder right offset in `SmoothCameraController` so the character never blocks center aim).
2. Implement realistic, physically grounded bullet reactions (proportional knockback force + off-center yaw twist impulse + sharp directional flinch + anatomical wound-clutching reaction where hands reach to hold the exact shot limb/zone) directly inside `ActiveRagdollController`, working seamlessly across ServerNPC, LocalPlayer, and all Observer clients with zero glowing orb hacks or `Motor6D` usage.

### Steps
1. Extend `src/shared/ActiveRagdollController.luau` with a per-character controller registry + `TriggerBulletReaction(limbName, bulletDir, hitPos)` and `_stepBulletReaction(dt)`:
   - Physical force on network owner (`IsLocalOwner`): region-scaled horizontal knockback + off-center yaw angular impulse on `HumanoidRootPart`, brief `WalkSpeed` stagger, spring kick into Limp/Stumble integrators on leg shots, and direct `ApplyImpulseAtPosition` on the shot limb when in `FullRagdoll`.
   - Procedural impact flinch + anatomical wound-clutch pose for all 15 limbs (`Head`, `UpperTorso`, `LowerTorso`, `Left/Right Arms`, `Left/Right Legs`) cleanly blended over `ActiveWalk`, `Limp`, `Stumble`, and `Crawl`, guarding the right arm when a `Tool` is equipped.
2. Update `src/server/PistolService.luau`:
   - Clean up unused imports/banner comments and non-blocking player tool grant (`task.delay`).
   - Add head-to-muzzle anti-wall-clip check, tune clean blocky pistol geometry/grip, trigger `ActiveRagdollController.TriggerBulletReactionForCharacter` for server-owned NPCs, and broadcast `remotes.BulletHit:FireAllClients(hitCharacter, hitLimb, aimDir.Unit, hitPoint)`.
3. Update `src/client/SmoothCameraController.luau`:
   - Add `SetAimLockActive(active: boolean)` for smooth over-the-shoulder right offset when pistol aim-lock is active in third person (auto-zeroing in first person or ragdoll).
4. Rewrite `src/client/PistolClient.luau` and wire callbacks in `src/client/init.client.luau`:
   - Remove custom cursor/crosshair ScreenGui completely.
   - Enforce `MouseBehavior = LockCenter` + `UserGameSettings.RotationType = CameraRelative` every frame at `RenderPriority.Camera + 1` while pistol is equipped (respecting ESC menu, chat focus, `LeftAlt` free-cursor hold, and Crawl/Ragdoll states), keeping Roblox's native center cursor cleanly usable.
   - Guard close-range third-person aim behind muzzle plane.
   - Route `remotes.BulletHit` directly to `ActiveRagdollController.TriggerBulletReactionForCharacter`.
5. Verify with `rojo sourcemap`, `rojo build`, guardrail scans (`Motor6D`/`.C0`/`.C1`/`MaxTorque = 0`/em-dash/banner comments), and finalize `plan.md` & `log.md`.

### Files to Touch
- `src/shared/ActiveRagdollController.luau`
- `src/server/PistolService.luau`
- `src/client/SmoothCameraController.luau`
- `src/client/PistolClient.luau`
- `src/server/PistolService.luau`
- `src/client/init.client.luau`

## [gemini] 2026-11-27 - Blocky Pistol Tool With Per-Limb Hit Detection & Tracers [DONE]
### Goal
Create a blocky (`Part` + `WeldConstraint`, zero `Motor6D`) Pistol `Tool` automatically granted to players so they can shoot the wandering NPC (or other tracked R15 rigs) and reduce health on the exact hit R15 limb, complete with shared R15 limb-piercing raycasts (ignoring `HumanoidRootPart`/`Accessory`/`Tool` clutter), muzzle flash, bullet tracers, hit sparks, ballistic knock impulse, and instant HUD focus on hit.

### Steps
1. Extend `src/shared/CharacterRemotes.luau` with `PistolFire` and `PistolVisual` `RemoteEvent`s inside `"CharacterSystemRemotes"`.
2. Add shared `RigUtils.RaycastLimbTarget` in `src/shared/RigUtils.luau` (and `LimbConfig.PistolDamage = 25` or config constant) so Client aiming and Server hit verification share the exact same R15 limb-piercing raycast logic cleanly.
3. Create `src/server/PistolService.luau`:
   - Build a crisp blocky pistol `Tool` programmatically (`Handle`, `Frame`, `Slide`, `TriggerGuard`, `MuzzleTip`, `MuzzlePoint` Attachment welded via `WeldConstraint`, no `Motor6D`/`.C0`/`.C1`), auto-give cleanly on spawn/respawn.
   - Validate `PistolFire` on server with rate limit (`0.22s`), finite-vector checks, muzzle/head origin anti-wall-clip fallback, `RigUtils.RaycastLimbTarget`, `LimbHealthService.ApplyLimbDamage`, proportional knock impulse on hit part/root, and `PistolVisual:FireAllClients`.
4. Create `src/client/PistolClient.luau`:
   - Track equipped blocky pistol, render crisp minimal crosshair dot following reticle when equipped, compute aimed world point on `Tool.Activated` using `RigUtils.RaycastLimbTarget`, fire `PistolFire`, render muzzle flash + neon tracer beam + hit sparks on `PistolVisual`, and notify local HUD target focus when landing a hit on a tracked NPC.
5. Wire `PistolService` in `src/server/init.server.luau` and `PistolClient` in `src/client/init.client.luau`.
6. Verify via `rojo sourcemap`, `rojo build`, stale-ref & guardrail scans (`Motor6D`/`.C0`/`.C1`/`MaxTorque = 0`), then finalize `plan.md` & `log.md`.

### Files to Touch
- `src/shared/CharacterRemotes.luau`
- `src/shared/LimbConfig.luau`
- `src/shared/RigUtils.luau`
- `src/server/PistolService.luau` (new)
- `src/server/init.server.luau`
- `src/client/PistolClient.luau` (new)
- `src/client/init.client.luau`

## [gemini] 2026-11-27 - Wandering Player-Clone NPC Integrated with R15 Injury System [DONE]
### Goal
Spawn an R15 NPC using the live playing user's character appearance (`Humanoid:GetAppliedDescription()` -> `CreateHumanoidModelFromDescriptionAsync`, with clean rig clone fallback), initialize it at full 100% health across all 15 limbs via `LimbHealthService` + `RagdollRigSetup`, drive it with a server-authoritative `ActiveRagdollController` (`"ServerNPC"`) + healthy Walk/Idle `Animator` tracks + grounded wandering AI (`NpcWanderService`), and allow inspecting/testing the NPC cleanly via `LimbHUD`'s target switcher while keeping zero 3D click-to-hit.

### Steps
1. Move `ProceduralFootIK.luau` & `ActiveRagdollController.luau` from `src/client/` to `src/shared/` so both Client (`LocalPlayer`/`Observer`) and Server (`ServerNPC`) share identical IK & active ragdoll logic:
   - Extend `ActiveRagdollController.new(character, ownerModeOrLocal)` with `ControllerOwnerMode = "LocalPlayer" | "ServerNPC" | "Observer"`, guarding client-only `UserInputService`/`BindToRenderStep` behind `"LocalPlayer"` and adding server `Heartbeat` catch-stepping + AI `MoveDirection` steering detection + raycast-backed Observer `FloorMaterial` fallback (`_isCharacterGrounded`) + `GetIsCatchStepping()`.
2. Create `src/server/NpcWanderService.luau`:
   - Clone live playing player's avatar description & animation IDs on `CharacterAppearanceLoaded` into a fresh R15 rig (`CreateHumanoidModelFromDescriptionAsync` + AJU template clone fallback), strip client scripts, place cleanly on grounded offset nearby, and set `HumanoidRootPart:SetNetworkOwner(nil)`.
   - Run server `ActiveRagdollController("ServerNPC")`, sync attribute-driven `Mode`/`SimulatedLimp` + `AutoMode` changes, drive healthy `Idle`/`Walk` tracks when uninjured, and execute raycast + `PathfindingService` wandering AI that pauses gracefully during `FullRagdoll`/`Recovering`/`CatchStep` and adapts automatically to `Limp`/`Crawl`/`Stumble`.
3. Update `src/server/init.server.luau`, `src/client/LimbHUD.luau`, and `src/client/init.client.luau`:
   - Allow `ModeRequest`/`LimpSimulateRequest` to target tracked workspace NPCs alongside the player's own authorized character, guard duplicate rig initialization, and start `NpcWanderService` for the first joined player.
   - Update `src/client/init.client.luau` to require `ActiveRagdollController` from `Shared`, add a `Switch Target` HUD button (44px accessible control) in `LimbHUD` so players can inspect & test damage/modes/reset on either themselves or the wandering NPC, and keep Observer runtime status live.
4. Verify via `rojo sourcemap`, `rojo build`, stale-reference & guardrail scans (`Motor6D`/`.C0`/`.C1`/`MaxTorque = 0`), then finalize `plan.md` & `log.md`.

### Files to Touch
- `src/shared/ProceduralFootIK.luau` (moved from `src/client/`)
- `src/shared/ActiveRagdollController.luau` (moved from `src/client/`)
- `src/client/ProceduralFootIK.luau` (remove after move)
- `src/client/ActiveRagdollController.luau` (remove after move)
- `src/server/NpcWanderService.luau` (new)
- `src/server/init.server.luau`
- `src/client/LimbHUD.luau`
- `src/client/init.client.luau`

## [gemini] 2026-11-27 - Full Multiplayer Replication (Observer Sync for Limp, Crawl, Stumble, Ragdoll & V Key) [DONE]
### Goal
Make all procedural states (Limp + kesandung + no-jump look, Ngesot Crawl, Stumble `X`, FullRagdoll `C`, and manual simulated limp `V`) clearly visible and smoothly rendered on every other player's screen via server attribute replication + local-vs-observer mode in `ActiveRagdollController`.

### Steps
1. Update `src/shared/CharacterRemotes.luau` & `src/shared/RagdollConfig.luau`:
   - Add `LimpSimulateRequest = "SetSimulatedLimp"` to `CharacterRemotes` and `SimulatedLimpAttributeName = "ActiveSimulatedLimp"` to `RagdollConfig`.
2. Update `src/server/RagdollRigSetup.luau` & `src/server/init.server.luau`:
   - Initialize `ActiveSimulatedLimp = "None"` on character spawn, expose `IsValidLimpSide` & `SetCharacterSimulatedLimp`.
   - Handle `LimpSimulateRequest` from clients (with `SessionId` guard) and reset `SimulatedLimp = "None"` on `LimbReset`.
3. Update `src/client/ActiveRagdollController.luau`:
   - Add `isLocalOwner: boolean` mode (`true` for local character, `false` for remote player observers).
   - Ensure Observers never mutate `Humanoid` state (`WalkSpeed`, `HipHeight`, `Jumping`, `AutoRotate`, `ChangeState`), `CanCollide`, `ApplyImpulse`, or `BindToRenderStep`, while syncing `Mode` and `SimulatedLimp` attributes + `LimbHealth` attributes to render exact procedural `StepCrawl`, `_stepLimpMotion`, `_stepDrunkStumbleMotion`, and ragdoll unlocking.
   - Replace `MoveDirection` check fallback on Observers so `Crawl` intent smoothly uses replicated `planarSpeed`.
4. Update `src/client/init.client.luau`:
   - Replicate `V` (`CycleSimulatedLimp`) and reset simulated limp cleanly via `remotes.LimpSimulateRequest`.
   - Attach Observer `ActiveRagdollController`s for all other players (`Players.PlayerAdded` / `CharacterAdded`) and clean them up on respawn/leave.
5. Verify via `rojo sourcemap`, `rojo build`, reference/guardrail scans, and update `plan.md` & `log.md`.

### Files to Touch
- `src/shared/CharacterRemotes.luau`
- `src/shared/RagdollConfig.luau`
- `src/server/RagdollRigSetup.luau`
- `src/server/init.server.luau`
- `src/client/ActiveRagdollController.luau`
- `src/client/init.client.luau`

## [gemini] 2026-11-27 - Unified Architecture Consolidation & Remove 3D Character Click-to-Hit [DONE]
### Goal
Unify the previously split Limb Health/HUD system and Active Ragdoll/IK/Camera system into one cohesive architecture under single Shared contracts, single Server orchestration, and single Client lifecycle/HUD control, while completely removing 3D viewport click-to-hit on characters (`HitDetector.luau`).

### Steps
1. Shared consolidation (`src/shared/`):
   - Remove unused template `src/shared/Hello.luau`.
   - Update `src/shared/LimbTypes.luau` (drop unused `HitResultPayload`).
   - Update `src/shared/LimbConfig.luau` (drop dead `MaxRayDistance` and split remote names; export `InjuredThresholdRatio`, `CriticalThresholdRatio`, `LeftLegNames`, `RightLegNames`, `LegNameSet` as single source of truth).
   - Add `src/shared/CharacterRemotes.luau` (single `"CharacterSystemRemotes"` folder with `ModeRequest`, `LimbHit`, `LimbReset`, `LimbStateSync` + `EnsureServerRemotes` & `WaitForClientRemotes`).
   - Add `src/shared/RigUtils.luau` (shared `WaitForWorkspaceParent` and `EnsureCharacterNoCollisions` reused by both Server and Client).
   - Update `src/shared/RagdollConfig.luau` (`HealthThresholdRatio = LimbConfig.InjuredThresholdRatio`, drop redundant split remote folder field).
2. Server consolidation (`src/server/`):
   - Simplify `src/server/RagdollRigSetup.luau` to expose clean rig setup (`InitializeCharacter`, `SetCharacterMode`) using `RigUtils` without duplicate `Players`/`CharacterAdded`/remote loops.
   - Simplify `src/server/LimbHealthService.luau` to expose clean limb state operations (`RegisterCharacter`, `ApplyLimbDamage`, `ResetCharacterHealth`, `GetAllStates`) without duplicate player loops or remote creation.
   - Unify `src/server/init.server.luau` as the single server entrypoint initializing rigs + limb health in deterministic order per character spawn and handling all remotes (`ModeRequest`, `LimbHit`, `LimbReset`).
3. Client + Character consolidation (`src/client/`, removing split `src/character/` & `HitDetector.luau`):
   - Remove `src/client/HitDetector.luau` (zero 3D click-to-hit or selection boxes on character).
   - Move `ProceduralFootIK.luau`, `SmoothCameraController.luau`, and `ActiveRagdollController.luau` into `src/client/` (updating `ActiveRagdollController` to reuse `LimbConfig` leg lists & `RigUtils`).
   - Remove split `src/character/ActiveRagdollClient.client.luau` (merging controller/camera/hotkey/attribute lifecycle directly into `src/client/init.client.luau`) and remove `"StarterCharacterScripts"` from `default.project.json`.
   - Update `src/client/LimbHUD.luau` to display live locomotion/limp state (`SetRuntimeStatus`), remove 3D click prompt text, and wire footer `Reset All HP` + `Recover (Z)` buttons cleanly.
4. Verify via `rojo sourcemap`, `rojo build`, grep reference/guardrail scans, then finalize `plan.md` & `log.md`.

### Files to Touch
- `default.project.json`
- `src/shared/Hello.luau` (delete)
- `src/shared/LimbTypes.luau`
- `src/shared/LimbConfig.luau`
- `src/shared/CharacterRemotes.luau` (new)
- `src/shared/RigUtils.luau` (new)
- `src/shared/RagdollConfig.luau`
- `src/server/RagdollRigSetup.luau`
- `src/server/LimbHealthService.luau`
- `src/server/init.server.luau`
- `src/client/HitDetector.luau` (delete)
- `src/client/LimbHUD.luau`
- `src/client/init.client.luau`
- `src/client/ProceduralFootIK.luau` (moved from `src/character/`)
- `src/client/SmoothCameraController.luau` (moved from `src/character/`)
- `src/client/ActiveRagdollController.luau` (moved from `src/character/`)
- `src/character/*` (remove obsolete directory)

## [gemini] 2026-11-27 - Tune Limp Balance & Trip Recovery (Prevent Too-Easy Ragdoll Falls) [DONE]
### Goal
Keep the dramatic miring-miring limp and exciting "kesandung" stumbles, while raising `Limp` fall thresholds and softening self-trip impulse slightly so limping characters recover dramatically from stumbles on flat ground instead of ragdolling too easily.

### Steps
1. Update `src/shared/RagdollConfig.luau`:
   - Raise `OverLean` limp & critical tilt thresholds (`LimpRagdollAngleDeg = 46.0`, `LimpInstantRagdollAngleDeg = 65.0`, `LimpGraceTime = 0.46`, `LimpSupportMinTiltDeg = 32.0`, `LimpSupportRadius = 1.18`, `LimpInstantSupportRadius = 1.58`, `CriticalActiveWalkMinTiltDeg = 28.0`, `CriticalActiveWalkSupportRadius = 0.85`).
   - Space out `Limp` kesandung frequency slightly (`TripCooldownMin = 3.6`, `TripCooldownMax = 6.5`).
2. Update `src/character/ActiveRagdollController.luau`:
   - Slightly soften `_stepLimpMotion` self-trip velocity/impulse kicks so flat-ground kesandung stumbles look dramatic with flailing arms and catch-steps without immediately exceeding `46°` fall limits.
3. Verify via `rojo sourcemap`, `rojo build`, and guardrail scan, then finalize `plan.md` & `log.md`.

### Files to Touch
- `src/shared/RagdollConfig.luau`
- `src/character/ActiveRagdollController.luau`

## [gemini] 2026-11-27 - No-Jump While Limping + Stumble/Kesandung Merge with Mode X [DONE]
### Goal
Disable jumping while limping (`EffectiveLimpSide ~= "None"`) or crawling, weave Mode-`X` (`Stumble`) sideways miring-miring drift, ramp pull, braking catch-steps, and episodic "kesandung" trips directly into injured locomotion (`_stepLimpMotion` & `_evaluateOverLean`), and also blend antalgic limp bias back into `_stepDrunkStumbleMotion` when `X` + limp are active together.

### Steps
1. Update `src/shared/RagdollConfig.luau`:
   - Extend `OverLeanConfig`/`OverLean` with limp trip thresholds (`LimpRagdollAngleDeg = 37.0`, `LimpInstantRagdollAngleDeg = 55.0`, `LimpGraceTime = 0.28`, `LimpSupportRadius = 0.98`, `LimpInstantSupportRadius = 1.35`, `LimpSupportMinTiltDeg = 20.0`).
   - Extend `LimpConfig`/`Limp` with stumble-drift and kesandung parameters (`LateralDriftStrength = 10.5`, `SwayRollRad = 0.12`, `SwayPitchRad = 0.08`, `TripCooldownMin = 2.4`, `TripCooldownMax = 4.4`, `TripDuration = 0.42`).
2. Update `src/character/ActiveRagdollController.luau`:
   - Add `_syncJumpPermission()` (and enforce `humanoid.Jump = false` in `_stepPreSimulation`) so limping or crawling reliably blocks jumping without breaking recovery/heal restore.
   - Add `LimpTripCooldown`, `LimpTripTimer`, `LimpTripDir` state tracking.
   - Upgrade `_stepLimpMotion` with miring-miring organic sway, lateral/downhill drift impulses, periodic/turn/slope "kesandung" trip lunges + balance-flail recovery, and braking-overshoot catch-steps.
   - Update `BindToRenderStep` to also drive `CatchStepDir` when limping in `ActiveWalk`.
   - Upgrade `_evaluateOverLean` to apply limp trip thresholds when `EffectiveLimpSide ~= "None"` (keeping healthy 100% `ActiveWalk` rock-solid at `54°`).
   - Blend antalgic limp lean, impact buckles, guarding arm, and speed hitch into `_stepDrunkStumbleMotion` when Mode `X` runs alongside an injury.
3. Verify via `rojo sourcemap`, `rojo build`, and guardrail scan (`Motor6D`/`.C0`/`.C1`/`MaxTorque = 0`), then update `plan.md` & `log.md`.

### Files to Touch
- `src/shared/RagdollConfig.luau`
- `src/character/ActiveRagdollController.luau`

## [gemini] 2026-11-27 - Dramatic Wounded Limp Animation (Jalan Pincang Dramatis Overhaul) [DONE]
### Goal
Make procedural limping (`Limp` in `ActiveWalk`, triggered automatically at <= 60% leg HP or manually with `V`) dramatically expressive and clearly pained while keeping simulated `V` strength safely above `CriticalSupportStrengthThreshold` (`0.35`) and keeping overdamped springs bounce-free.

### Steps
1. Update `src/shared/RagdollConfig.luau`:
   - Boost `Limp` visual & speed contrast (`MinSeverity = 0.54`, `SimulatedSeverity = 0.64`, `MaxSpeedReduction = 0.66`, `BothLegsSpeedReduction = 0.74`, `StrideHitchRatio = 0.54`, `DipStuds = 0.36`, `AntalgicLeanRad = 0.34`, `ForwardHunchRad = 0.28`, `IdleWeightShiftStuds = 0.22`, `GuardArmBendRad = 1.15`).
2. Update `src/character/ProceduralFootIK.luau`:
   - Make hurt leg shuffle ultra-low and barely extend past pelvis (`1 - legInjury * 0.78` lead, `1 - legInjury * 0.72` low arc, toes dragging downward `-0.28 * swingArc`), while healthy leg reaches quicker to catch weight.
   - Add standing heel-off unloading on single-leg injuries (foot rests forward-outward raised slightly on toes so weight visibly avoids the hurt leg even when standing still).
3. Update `src/character/ActiveRagdollController.luau`:
   - Upgrade `_stepLimpMotion` with `visSev` amplitude scaling, hurt-hip swing hike + heavy drop impact (`PelvisBouncePos` up to `0.30`), deep forward torso hunch + lateral Trendelenburg lurch + twist toward aching hip, pained head wince drops, deep `WalkSpeed` stall on hurt-leg stance (`>= 2.6` studs/s), hurt-side arm cradling/clutching inward over hip/ribs (`Guard` arm) while opposite arm flares wide/high as dynamic counterweight.
4. Verify via `rojo sourcemap`, `rojo build`, and guardrail scan (`Motor6D`/`.C0`/`.C1`/`MaxTorque = 0`), then finalize `plan.md` and `log.md`.

### Files to Touch
- `src/shared/RagdollConfig.luau`
- `src/character/ProceduralFootIK.luau`
- `src/character/ActiveRagdollController.luau`

## [gemini] 2026-11-27 - Dramatic Agony Crawl Animation (Ngesot Kesakitan Overhaul) [DONE]
### Goal
Upgrade Ngesot (`Crawl`) upper-body, arm, head, speed-surge, and leg-drag choreography so crawling feels unmistakably like someone dragging themselves in severe pain rather than a symmetrical robotic crawl, while preserving the exact floor-raycast leg placement (`StepCrawl` floor clearance) already confirmed working.

### Steps
1. Update `src/shared/RagdollConfig.luau`:
   - Tune `Crawl` cadence and lunge-vs-stall speed contrast (`BaseWalkSpeed = 1.35`, `PullSurgeAmplitude = 5.45`, `CycleRateMin = 2.65`, `CycleRateMax = 3.85`, `HipHeight = 0.54`, `PelvisDropStuds = 0.10`).
2. Update `src/character/ProceduralFootIK.luau`:
   - Keep `StepCrawl` floor/knee raycast clamps untouched so legs stay cleanly atop the floor, while adding subtle asymmetric limp-tug lag and ankle quiver coupled to the drag wave.
3. Update `src/character/ActiveRagdollController.luau`:
   - Add `CrawlClock`, `CrawlMoveBlend`, and `CrawlSmoothedSurge` tracking (reset in `_setCrawlState`).
   - Extract a clean parameterized `evaluateCrawlArm(armPhase, sideSign, isCrampedSide)` helper with C1-continuous Reach -> Plant/Claw -> Violent Yank -> Exhausted Collapse keyframes (plus asymmetric off-beat timing between Left/Right).
   - Upgrade `_stepCrawlMotion` with move-intent-driven phase progression (never stalling on slow collapse speed), dramatic 48°-70° chest heave/slump + yaw/roll writhing, agonizing head grimace/drop/tremor, and collapsed pain idle (right forearm weak prop + left arm clutching ribs/torso with ragged breathing & periodic pain winces).
4. Verify with `rojo sourcemap`, `rojo build`, and guardrail scan (`Motor6D`/`.C0`/`.C1`/`MaxTorque = 0`), then update `plan.md` & `log.md`.

### Files to Touch
- `src/shared/RagdollConfig.luau`
- `src/character/ProceduralFootIK.luau`
- `src/character/ActiveRagdollController.luau`

## [gemini] 2026-11-27 - Floor-Raycast Procedural Crawl Legs (Eliminate Floor Clipping During Ngesot) [DONE]
### Goal
Fix ragdoll legs clipping through the Baseplate floor during Ngesot (`Crawl`) — Roblox's `Humanoid` `Running` state continuously forces `CanCollide = false` on leg parts every frame regardless of script flags — by driving both dragged legs with a **floor-raycast 2-Bone Crawl Solver** in `ProceduralFootIK:StepCrawl()` (`IsKinematic = true` on `LowerLimbs`). Both legs trail behind on top of real ground/ramp surfaces (`>= groundY + clearance`), whip laterally on turns, drag asymmetrically during alternating hand pulls, and stay 100% above the floor.

### Steps
1. Update `src/character/ProceduralFootIK.luau`:
   - Extract/share a clean parameterized `solveTwoBoneLegWithPole(...)` helper reused by both walking `Step()` and crawling `StepCrawl()`.
   - Add `StepCrawl(dt, rootTransform, moveBlend, pullWave, yawRate)` raycasting both trailing ankle targets and mid-knee ground clearance so thighs, shins, and feet rest flush above terrain/ramps and flex outward naturally without dipping underground.
2. Update `src/shared/RagdollConfig.luau`:
   - Set `Crawl.LowerLimbs.IsKinematic = true` cleanly (`PelvisDropStuds = 0.08`, `HipHeight = 0.56`) so legs track exact floor heights crisply without falling through the floor.
3. Update `src/character/ActiveRagdollController.luau`:
   - Keep `LowerLimbs` kinematic in `_setCrawlState` and invoke `self.FootIK:StepCrawl(...)` inside `_stepCrawlMotion` to drive `Left/RightHip`, `Left/RightKnee`, and `Left/RightAnkle`.
4. Verify with `rojo sourcemap`, `rojo build`, and guardrail check.

### Files to Touch
- `src/character/ProceduralFootIK.luau`
- `src/shared/RagdollConfig.luau`
- `src/character/ActiveRagdollController.luau`

## [gemini] 2026-11-27 - True Ragdoll Legs During Ngesot Crawl (`IsKinematic = false` LowerLimbs) [DONE]
### Goal
Make both broken legs true physics ragdolls during Ngesot crawl (`0%` HP on both legs) while keeping `Root`, `Core`, and crawling `UpperLimbs` kinematic and stable:
1. Update `RagdollConfig.Crawl` with physics-compliant crawl `HipHeight = 0.52`, `PelvisDropStuds = 0.12` (exact hip socket clearance so ragdoll thighs/shins rest cleanly on top of floors/ramps without underground pinching or HipHeight bouncing), plus soft `LowerLimbs` ragdoll tuning (`IsKinematic = false`, `MaxTorque = 12`, `AngularStrength = 5`, `AngularDamping = 4`).
2. Ensure full self-part `NoCollisionConstraint` coverage (`LowerTorso`/`UpperTorso` vs legs, left leg vs right leg) so ragdoll legs collide with the world (`CanCollide = true`) cleanly without self-snagging, and restore `OriginalCanCollide` on crawl exit/destroy.
3. Refine `_stepCrawlMotion` upper-body crouch (`~46°` forward hunch) and floor-pull shoulder/elbow angles (`+0.55 .. +1.65 rad`) so hands visibly plant and pull the torso forward while dead ragdoll legs trail behind over terrain.

### Steps
1. Update `src/shared/RagdollConfig.luau`: adjust `Crawl` (`HipHeight = 0.52`, `PelvisDropStuds = 0.12`, add `LowerLimbs: JointGroupTuning`).
2. Update `src/character/ActiveRagdollController.luau`:
   - Expand `_ensureRootNoCollision()` to also prevent leg-vs-leg and torso-vs-leg self-snagging.
   - Update `_setCrawlState(active)`: set `LowerLimbs` to soft ragdoll (`IsKinematic = false`, `CanCollide = true`) with identity `Transform`, keep `Root`/`Core`/`UpperLimbs` kinematic (`IsKinematic = true`), and restore `CanCollide = joint.OriginalCanCollide` cleanly when exiting crawl or destroying.
   - Update `_stepCrawlMotion(dt)` torso hunch, neck counter-pitch, and alternating floor-pull arm angles; do not overwrite ragdoll leg `Transform`s.
   - Raise crawl flip-over guard in `_evaluateOverLean` to `105°` so crawling forward hunch never false-triggers.
3. Verify with `rojo sourcemap`, `rojo build`, and guardrail check.

### Files to Touch
- `src/shared/RagdollConfig.luau`
- `src/character/ActiveRagdollController.luau`

## [gemini] 2026-11-27 - Fix Stumble Stand-Up Re-Fall Loop & Add Ngesot Crawl When Both Legs = 0% HP [DONE]
### Goal
Fix immediate re-falling after standing up in `Stumble` (`X`) at 100% leg HP, and add a procedural **Ngesot / Drag Crawl** mode whenever both legs drop to `0%` HP (`Broken`):
1. **Smooth Stand-Up Recovery (Zero Immediate Re-Fall at 100% HP):**
   - Blend toward strong stand-up joint torque (`ActiveWalk` stiffness) during `GettingUp` in `_stepRecovery` and wait until torso is reasonably upright (`upDot >= 0.78`) or hard timeout (`2.6s`) before flipping back to soft `Stumble`.
   - Grant a `PostRecoveryGraceTimer` (`1.6s`) right after recovering out of `FullRagdoll` during which `OverLean` / `SupportFailure` stay suppressed while the character plants its feet and ramps drunk sway back in smoothly.
2. **Ngesot / Crawl (`0%` HP on Both Legs):**
   - Breaking both real legs (`HealthLeftBroken and HealthRightBroken`) tumbles into `FullRagdoll` (`1.6s`), then transitions into seated **Ngesot** (`_setCrawlState(true)`): lowers `Humanoid.HipHeight` cleanly (`0.28`, saved/restored safely via `OriginalHipHeight`), drags limp broken legs along the floor, and drives alternating floor-pull crawl strokes with surging `WalkSpeed` & torso twist (`_stepCrawlMotion`).
   - Clicking **Reset** in the Limb HUD heals legs -> restores `OriginalHipHeight` -> smoothly stands right back up.

### Steps
1. Update `src/shared/RagdollConfig.luau`: add `CrawlConfig` (`Crawl` section) and recovery tuning (`RecoveryMaxTimeout = 2.6`, `PostRecoveryGraceTime = 1.6`).
2. Update `src/character/ActiveRagdollController.luau`:
   - Save `OriginalHipHeight`, track `PostRecoveryGraceTimer`, `IsCrawling`, `CrawlPhase`.
   - Upgrade `_stepRecovery`, `_evaluateOverLean`, `_stepDrunkStumbleMotion`, and `_stepAutoFallRecovery` to fix immediate stand-up re-falls cleanly.
   - Implement `_setCrawlState(enabled)` and `_stepCrawlMotion(dt)` and hook into `_refreshLegInjuryState`, `_applyImmediatePreset`, `_stepPreSimulation`, `SetMode`, and `Destroy`.
3. Verify with `rojo sourcemap`, `rojo build`, and guardrail check.

### Files to Touch
- `src/shared/RagdollConfig.luau`
- `src/character/ActiveRagdollController.luau`

## [gemini] 2026-11-27 - Scale Leg Weight-Support Strength & Torque Directly from Leg Health (100% = Normal, Broken = Buckles) [DONE]
### Goal
Connect real `LimbHealth` on Left & Right legs directly to weight-bearing support strength:
1. At `100%` (above `60%` threshold): `LegStrength = 1.0`, normal locomotion behaves completely normally (`ActiveWalk`), and full support capacity holds.
2. From `60% -> 0%` HP (`Injured -> Critical -> Broken`): `LegStrength` drops cleanly from `0.62 -> 0.0`, increasing limp depth/speed loss, shrinking `Stumble` per-leg motor torque (`Left/Right` hip, knee, ankle scaled individually), and shrinking `Stumble` weight-support capacity on whichever foot bears the lean.
3. Critical/Broken legs (`<= 20%` real HP / `LegStrength <= 0.35`): overloading tilted weight onto the damaged leg buckles even in `ActiveWalk`; breaking **both** legs (`0 HP` on Left and Right) collapses into `FullRagdoll` (`"Both legs broken"`) until healed/Reset in HUD. (`V` simulated limp uses `0.62` severity -> `0.38` strength so manual limp simulation walks cleanly without floor-locking).

### Steps
1. Update `src/shared/RagdollConfig.luau`: tune `Limp.SimulatedSeverity = 0.62` and `OverLean.CriticalSupportStrengthThreshold = 0.35`, `CriticalActiveWalkSupportRadius = 0.72`, `CriticalActiveWalkMinTiltDeg = 18.0`, `BrokenLegRecoveryMinHealthRatio = 0.05`.
2. Update `src/character/ActiveRagdollController.luau`:
   - Track `HealthLeftBroken` / `HealthRightBroken` & `LeftLegStrength` / `RightLegStrength`.
   - Scale per-side `LowerLimbs` joint torque/strength dynamically in `Stumble` (`_applyStumbleLegStrength()`).
   - Auto-collapse immediately when both real legs hit `0 HP` (`Broken`), pause auto-stand recovery until at least one leg is healed above `0`, and stand back up cleanly when healed/Reset.
   - Use `activeLegStrength` (`(1 - footAlpha) * leftStr + footAlpha * rightStr`) in `_evaluateOverLean` so healthy legs hold normal movement steadily while weak/critical legs buckle under leaning weight.
3. Verify with `rojo build` and guardrail check.

### Files to Touch
- `src/shared/RagdollConfig.luau`
- `src/character/ActiveRagdollController.luau`

## [gemini] 2026-11-27 - Fix False Falls in Normal Mode (`ActiveWalk`) & Mid-Stride Velocity Projection [DONE]
### Goal
Fix the false ragdoll collapse in Normal mode (`ActiveWalk`) caused by projecting voluntary walking velocity across the moving foot line segment and running `Stumble`-style support checks during normal locomotion:
1. Keep Normal mode (`ActiveWalk`) steady and resistant to falling (`ActiveWalkRagdollAngleDeg = 54°`, `ActiveWalkInstantAngleDeg = 75°`, no CoM foot-support collapse trigger).
2. Restrict CoM foot-support collapse (`SupportFailureEnabled`) strictly to `Stumble` mode, require real body lean (`SupportMinTiltDeg = 16°`), and subtract intentional steering velocity (`MoveDirection`) so walking forward/backward mid-stride never false-triggers while sideways/downhill slips or pushes still collapse cleanly.

### Steps
1. Update `src/shared/RagdollConfig.luau`: separate `OverLean` normal thresholds (`ActiveWalkRagdollAngleDeg`, `ActiveWalkInstantAngleDeg`, `SupportMinTiltDeg`) from `Stumble` thresholds (`RagdollAngleDeg = 32°`, `StumbleSupportRadius = 0.88`, `StumbleInstantSupportRadius = 1.25`).
2. Update `src/character/ActiveRagdollController.luau`: inside `_evaluateOverLean`, apply normal high thresholds in `ActiveWalk`, run CoM support failure only when `inStumble` and `tiltAngleDeg >= SupportMinTiltDeg`, and project only non-voluntary slip/outward velocity (`velXZ - intendedDir * velXZ:Dot(intendedDir)` when steering).
3. Verify with `rojo build` and guardrail check.

### Files to Touch
- `src/shared/RagdollConfig.luau`
- `src/character/ActiveRagdollController.luau`

## [gemini] 2026-11-27 - Anatomical Body Part Mass Distribution + CoM-vs-Foot Support Failure Ragdoll [DONE]
### Goal
Give every R15 body part realistic anatomical mass/friction/elasticity (`CustomPhysicalProperties`) so upper torso/head gravity pull is real, and upgrade `_evaluateOverLean` into a combined **Angle + Center-of-Mass Support Base failure detector**: when the body leans and its `AssemblyCenterOfMass` (+ outward slip velocity) goes beyond what `LeftFoot` & `RightFoot` can support (accounting for leg injury severity), the character immediately buckles and collapses into `FullRagdoll` along the fall direction.

### Steps
1. Update `src/shared/RagdollConfig.luau`:
   - Add `PartPhysicalSpec`, `PhysicalBodyConfig`, `PhysicalWeightsAttributeName`, per-part anatomical densities (`UpperTorso = 1.45`, `Head = 1.15`, `LowerTorso = 1.35`, `HRP = 0.40`, `Feet = 0.95` high grip / low bounce, etc.), and shared `ApplyBodyWeights(character)` helper.
   - Extend `OverLeanConfig` with CoM-support failure thresholds (`SupportFailureEnabled`, `StumbleSupportRadius`, `StumbleInstantSupportRadius`, `ActiveWalkSupportRadius`, `ActiveWalkInstantSupportRadius`, `SupportGraceTime`, `SupportVelocityLookahead`, `InjurySupportPenalty`, `LandingGraceTime`).
2. Update `src/server/RagdollRigSetup.luau`:
   - Apply `RagdollConfig.ApplyBodyWeights(character)` in `initializeRig` and stamp `PhysicalWeightsAttributeName = true` so weighted bodies replicate cleanly.
3. Update `src/character/ActiveRagdollController.luau`:
   - Fallback-apply `RagdollConfig.ApplyBodyWeights` if server attribute not present.
   - Track `LandingGraceTimer` (Air -> Ground transition) and upgrade `_evaluateOverLean` to measure both torso tilt AND `AssemblyCenterOfMass` XZ offset outside `[LeftFoot, RightFoot]` (+ outward velocity & injured-leg capacity), applying directional angular + horizontal topple impulse when support fails.
4. Verify with `rojo sourcemap`, `rojo build`, and guardrail scan.

### Files to Touch
- `src/shared/RagdollConfig.luau`
- `src/server/RagdollRigSetup.luau`
- `src/character/ActiveRagdollController.luau`

## [gemini] 2026-11-27 - Eliminate Springy Root Bounce in Limp & Stumble (Stabilize vs Roblox Humanoid Auto-Balance) [DONE]
### Goal
Fix the springy/"pogo" Root oscillation noticed during Limp (`V` / leg HP <= 60%) and tighten damping in `Stumble`:
1. In sober `Limp` (`ActiveWalk`), keep `Core`, `UpperLimbs`, and `LowerLimbs` `AnimationConstraint` joints kinematic (`IsKinematic = true`) so springy torso/leg lag never fights Roblox `Humanoid`'s internal upright auto-balance gyro and `HipHeight` spring.
2. Convert `Limp` and `Stumble` procedural `PelvisBounce`, `SpringRoll`, and `SpringPitch` integrators from underdamped (`zeta < 1.0`) to overdamped (`zeta > 1.1`), clamp `PelvisBouncePos >= 0.0` (heavy sink without upward rebound), and soften foot-plant velocity slaps / WalkSpeed hitches.
3. Slightly increase `Stumble.Core` and `Stumble.LowerLimbs` `AngularDamping` so drunk physics wobble stays weighty rather than ringing like a stiff spring against Humanoid auto-balance.

### Steps
1. Update `src/shared/RagdollConfig.luau`: set `Limp.Core/UpperLimbs/LowerLimbs` to `IsKinematic = true` matching `ActiveWalk` stability, refine `Limp.DipStuds`/`StrideHitchRatio`/`AntalgicLeanRad`, and increase `Stumble.Core.AngularDamping` & `Stumble.LowerLimbs.AngularDamping`.
2. Update `src/character/ActiveRagdollController.luau`: overdamp `SpringRoll`/`SpringPitch`/`PelvisBounce` in both `_stepLimpMotion` and `_stepDrunkStumbleMotion`, clamp `PelvisBouncePos >= 0.0`, soften step impact impulses, and drive limp `WalkSpeed` smoothly using filtered `load`.
3. Verify with `rojo build` and guardrail check.

### Files to Touch
- `src/shared/RagdollConfig.luau`
- `src/character/ActiveRagdollController.luau`

## [gemini] 2026-11-27 - Procedural Limp System (Auto-Triggered by Leg Health <= 60% + Hotkey `V` Simulator) [DONE]
### Goal
Add a realistic biomechanical procedural limping (antalgic gait) system using our 2-Bone Foot-Locking IK and 2nd-order spring-damper that (1) automatically triggers whenever either leg's `LimbHealth` drops to `<= 60%` (`Injured` / `Critical` / `Broken`) via the existing Limb Hit Detection & HUD system and scales smoothly with injury severity, and (2) can also be toggled/cycled manually with hotkey `V` (`Off -> Left -> Right -> Both -> Off`) for instant testing.

### Steps
1. Update `src/shared/RagdollConfig.luau`:
   - Add `LimpSide` (`"None" | "Left" | "Right" | "Both"`) and `LimpConfig` (`Enabled`, `HealthThresholdRatio = 0.60`, `MinSeverity = 0.35`, `SimulatedSeverity = 0.85`, `MaxSpeedReduction`, `DipStuds`, `AntalgicLeanRad`, `ForwardHunchRad`, `GuardArmBendRad`, `Core`/`UpperLimbs`/`LowerLimbs` joint tuning).
2. Update `src/character/ProceduralFootIK.luau`:
   - Add optional `LimpStepProfile` (`LeftInjury`, `RightInjury`) to `Step()` and expose `LeftIsStepping`, `RightIsStepping`, `LeftSwingArc`, `RightSwingArc` in `LegIKTransforms`.
   - Implement antalgic foothold kinematics: shorter hesitant stride lead, lower shuffling arc height, slower injured swing, faster healthy catch-step trigger, and idle injured-foot unloading offset.
3. Update `src/character/ActiveRagdollController.luau`:
   - Track left/right leg parts and listen to `GetAttributeChangedSignal("LimbHealth")` to compute live `HealthLeftInjury` / `HealthRightInjury` (0..1) automatically without per-frame polling.
   - Add `SetSimulatedLimp(side)` / `CycleSimulatedLimp()` / `GetLimpState()` / `SetLimpChangedCallback()` API.
   - Implement `_stepLimpMotion(dt)` for sober injured walking in `ActiveWalk` (2-Bone FootIK antalgic gait, Trendelenburg torso lean synced to `healthySwingArc`, pelvis drop/bounce on injured foot-plant, hitch-step WalkSpeed rhythm, idle healthy-leg weight shift, asymmetric guarding/counterweight arms) and pass `limpProfile` into `Stumble` as well so drunk + injured stack naturally.
   - Smoothly switch constraint compliance ONCE on entering/leaving limp state and restore native `ActiveWalk` cleanly when healed or toggled off.
4. Update `src/character/ActiveRagdollClient.client.luau`:
   - Bind hotkey `V` to `controller:CycleSimulatedLimp()` and log both manual and health-driven limp state changes.
5. Verify with `rojo sourcemap`, `rojo build`, and guardrail check.

### Files to Touch
- `src/shared/RagdollConfig.luau`
- `src/character/ProceduralFootIK.luau`
- `src/character/ActiveRagdollController.luau`
- `src/character/ActiveRagdollClient.client.luau`

## [gemini] 2026-11-27 - Continuous ~1s Random Drunk Weight Shifting (Zero Idle Pause Intervals) [DONE]
### Goal
Eliminate multi-second dead pauses between drunken weight shifts in `Stumble` mode by replacing zero-centered Perlin sway with a continuous ~0.75–1.15s random-direction weight-shift generator (guaranteed directional shift every ~1s with zero pause gaps, blended through the 2nd-order spring-damper + Perlin micro-sway) and tightening idle balance-step cooldowns so the character constantly shifts balance like a real drunk person.

### Steps
1. Update `src/shared/RagdollConfig.luau`:
   - Add `WeightShiftIntervalMin` / `WeightShiftIntervalMax` (`0.75s`–`1.15s`) and `IdleSwayIntensity` (`0.88`) to `StumbleMotionConfig`.
   - Tighten `ActiveBalance` idle step cooldowns (`BalanceStepCooldownMin = 0.10`, `BalanceStepCooldownMax = 0.28`, `IdleStepLeanThresholdRad = 0.065`) so Euphoria XZ steps continuously keep pace with the ~1s weight shifts.
2. Update `src/character/ActiveRagdollController.luau`:
   - Add continuous weight-shift target state (`WeightShiftTimer`, `WeightShiftAngle`, `WeightShiftTargetRoll`, `WeightShiftTargetPitch`) initialized & reset when entering `Stumble`.
   - Every `0.75s–1.15s`, immediately rotate `WeightShiftAngle` by a large random delta (`±105°` to `±175°`) with non-zero lean amplitude (`0.72`–`1.0`) so weight continuously shifts across center without pausing upright, layered with subtle Perlin micro-drift and integrated smoothly by the 2nd-order spring-damper.
3. Verify with `rojo build` and guardrail check.

### Files to Touch
- `src/shared/RagdollConfig.luau`
- `src/character/ActiveRagdollController.luau`

## [gemini] 2026-11-27 - 2-Bone Foot-Locking IK + Perlin Spring-Damper Upper Body & Organic Balance Arms [DONE]
### Goal
Eliminate foot skating/crossing, repetitive sine-wave upper-body motion, and stiff robotic arms in `Stumble` mode by introducing: (1) a dedicated analytical 2-Bone Foot-Locking IK solver (`ProceduralFootIK.luau`) that plants feet solidly to real raycast floor/ramp footholds with alternating parabolic steps, (2) non-repeating Perlin noise (`math.noise`) + 2nd-order spring-damper torso/pelvis/head motion coupled to actual foot-plant impacts, and (3) asymmetric, independent Perlin + spring-damped balance arms with relaxed forearm compliance.

### Steps
1. Create `src/character/ProceduralFootIK.luau` (`--!strict`, `--!native`):
   - Measure exact thigh (`L1`), shin (`L2`), and sole height directly from native R15 `RigAttachment`s.
   - Maintain world-space planted foot positions & surface normals via downward raycasts (zero floor sliding on flat ground and automatic uneven foot height on slopes/ramps).
   - Solve analytical Law-of-Cosines 2-Bone IK (`Hip`, `Knee`, `Ankle` `CFrame` transforms) with strict forward pole vector so knees never invert or cross.
   - Trigger alternating single-foot parabolic steps when planted foot drifts past trigger distance from ideal stance + velocity lead, and emit foot-plant weight-transfer events.
2. Update `src/shared/RagdollConfig.luau`: soften `Stumble.UpperLimbs` (`MaxTorque = 190`) for looser organic forearms while keeping `Core` strong (`1550`), and keep `LowerLimbs` crisp (`2600`) for locked IK footing.
3. Update `src/character/ActiveRagdollController.luau`:
   - Integrate `ProceduralFootIK` during `Stumble` (`Reset()` on enter, `Step()` in `PreSimulation`).
   - Replace periodic `math.sin` torso/head sway with multi-octave `math.noise` + spring-damper coupled to real foot-plant impacts and slope/acceleration forces.
   - Drive Left & Right shoulders/elbows/wrists with independent Perlin noise + asymmetric spring-damped counter-balance (lifting high side arm, lowering low side brace arm, trailing turns naturally).
4. Verify with `rojo sourcemap` and `rojo build`.

### Files to Touch
- `src/character/ProceduralFootIK.luau`
- `src/shared/RagdollConfig.luau`
- `src/character/ActiveRagdollController.luau`

## [gemini] 2026-11-27 - Tune Stumble Weight-Shift Tempo Out of Slow-Mo [DONE]
### Goal
Dial `RagdollConfig.luau` sway speed, weight-shift filter rate, and step cadence into the natural human sweet spot (`SwaySpeedMultiplier = 0.78`, `WeightShiftSmoothRate = 6.0`, `SmoothingRate = 6.5`, `WindmillSpeed = 2.4`, snappier balance step cadence) so it feels weighty without slow-mo lag.

### Files to Touch
- `src/shared/RagdollConfig.luau`

## [gemini] 2026-11-27 - Slope Gravity Stumble, Slower Heavy Weight Shift & Calibrated Over-Lean Ragdoll (32 deg) [DONE]
### Goal
Fix three feel/physics issues reported on ramps and flat ground: (1) add real downward-raycast slope detection so ramps physically pull the character downhill and lean their torso downhill, (2) slow down and low-pass filter upper-body weight shifting so drunk sway feels heavy and natural instead of rushed, and (3) recalibrate `OverLean` thresholds (`32°` sustained `0.35s`, `52°` instant) so severely tilted upper bodies reliably collapse into `FullRagdoll` while normal flat drunk walking stays standing.

### Steps
1. Update `src/shared/RagdollConfig.luau`:
   - Recalibrate `OverLean` (`RagdollAngleDeg = 32.0`, `InstantRagdollAngleDeg = 52.0`, `GraceTime = 0.35`).
   - Add `SlopePhysicsConfig` (`MinSlopeAngleDeg = 10.0`, `DownhillPullStrength = 34.0`, `SlopeLeanGain = 0.85`, `SlopeStepThresholdDeg = 14.0`).
   - Slow down `StumbleMotion` sway speed (`SwaySpeedMultiplier = 0.55`, `WeightShiftSmoothRate = 3.2`) and calm `WindmillSpeed = 1.8`.
2. Update `src/character/ActiveRagdollController.luau`:
   - Add `_sampleFloorSlope()` downward raycast (cached `RaycastParams` excluding character) to extract `slopeAngleDeg` and horizontal `downhillDir`.
   - Apply downhill gravity pull, downhill torso lean projection, and downhill Euphoria XZ balance stepping when standing/walking on ramps in `Stumble`.
   - Smooth `SmoothedTargetRoll` & `SmoothedTargetPitch` with `WeightShiftSmoothRate = 3.2` for slow, weighty human weight transfer.
3. Verify with `rojo build`.

### Files to Touch
- `src/shared/RagdollConfig.luau`
- `src/character/ActiveRagdollController.luau`

## [gemini] 2026-11-27 - 100% Pure Procedural Legs, Feet & Balance Arms in Stumble Mode (No Default Walk Animation) [DONE]
### Goal
Completely replace Roblox's default cartoon Walk/Idle animation during `Stumble` mode by directly writing full-body directional procedural `CFrame` targets to `AnimationConstraint.Transform` inside `RunService.PreSimulation` (velocity-driven forward/backward/lateral stepping on hips, knees, and flat-leveling ankles; asymmetric bent-elbow balance arms; synchronized pelvis step bob and hip/waist counter-twist) while seamlessly returning to native animations in `ActiveWalk`.

### Steps
1. Update `src/character/ActiveRagdollController.luau`:
   - Add `_setAbsoluteTransform(joint, targetCFrame)` to cleanly override default Animator `Transform` during `Stumble` while keeping `_clearProceduralTransforms()` restoring identity/unmodified poses on mode exit.
   - Add velocity-integrated `StridePhase` + smooth planted-stance rest convergence when idle so feet never freeze mid-air.
   - Compute 100% procedural directional kinematics for all 15 R15 joints (`Root`, `Waist`, `Neck`, `Left/RightShoulder`, `Left/RightElbow`, `Left/RightWrist`, `Left/RightHip`, `Left/RightKnee`, `Left/RightAnkle`) driven by local XZ velocity (`localForward`, `localRight`), drunk sway, and balance reflexes.
2. Verify with `rojo build`.

### Files to Touch
- `src/character/ActiveRagdollController.luau`

## [gemini] 2026-11-27 - Smooth Anti-Jitter Camera Proxy (`SmoothCameraController.luau`) [DONE]
### Goal
Eliminate camera jitter during `Stumble`, `FullRagdoll`, and `ActiveWalk` caused by Roblox's default `CameraSubject = Humanoid` tracking the physically simulated bobbling `Head`/`HumanoidRootPart` directly. Introduce a dedicated critically-damped camera anchor proxy updated right before `Enum.RenderPriority.Camera`.

### Steps
1. Create `src/character/SmoothCameraController.luau` (`--!strict`, `--!native`) managing an invisible, anchored, `CanQuery = false` camera proxy part bound at `Enum.RenderPriority.Camera.Value - 1` with smooth exponential damping (`16.0` in locomotion, `8.5` in `FullRagdoll`) and automatic cleanup/restoration on death/respawn.
2. Wire `SmoothCameraController` inside `src/character/ActiveRagdollClient.client.luau` so it tracks the controller's active state (`FullRagdoll` vs locomotion) and cleans up cleanly on character death/removal.
3. Verify with `rojo build`.

### Files to Touch
- `src/character/SmoothCameraController.luau`
- `src/character/ActiveRagdollClient.client.luau`

## [gemini] 2026-11-27 - Euphoria-Style XZ Balance Stepping, Braking Overshoot & Side-Step Without AutoRotate Spin [DONE]
### Goal
Make the character physically shift XZ position when balancing in `Stumble` mode like Rockstar's Euphoria system: (1) idle/drunk XZ stagger steps aligned with torso lean, (2) braking overshoot steps when releasing WASD, (3) external knockback catch-steps, all running cleanly after `PlayerModule` (`BindToRenderStep` at `Character + 1`) with `AutoRotate = false` during balance steps so the character sidesteps and backsteps naturally without spinning 180°.

### Steps
1. Update `src/shared/RagdollConfig.luau`: add Euphoria XZ stepping parameters (`IdleStepLeanThresholdRad`, `BalanceStepSpeed`, `BalanceStepDurationMin/Max`, `BalanceStepCooldownMin/Max`, `BrakingOvershootSpeedThreshold`, `BrakingOvershootDuration`).
2. Update `src/character/ActiveRagdollController.luau`:
   - Detect live player keyboard steering via `UserInputService:IsKeyDown` so our Euphoria stepper never fights manual WASD input.
   - Bind a clean `RunService:BindToRenderStep` callback at `Enum.RenderPriority.Character.Value + 1` (running right after Roblox's `PlayerModule`) to drive smooth XZ `Humanoid:Move(stepDir, false)` with `Humanoid.AutoRotate = false` during balance/overshoot steps.
   - Trigger Euphoria XZ steps on: (a) external velocity/Capture Point knockback, (b) braking momentum overshoot right after releasing WASD, and (c) idle drunk torso lean exceeding `IdleStepLeanThresholdRad`.
   - Unbind `BindToRenderStep` and restore `AutoRotate` cleanly on mode change and `Destroy()`.
3. Verify with `rojo build`.

### Files to Touch
- `src/shared/RagdollConfig.luau`
- `src/character/ActiveRagdollController.luau`

## [gemini] 2026-11-27 - Eliminate Active Balance Feedback Jitter (Critically Damped Smooth Balance) [DONE]
### Goal
Fix high-frequency jitter in `Stumble` mode caused by (1) `UpperTorso` -> `Waist` self-feedback oscillation, (2) `ApplyAngularImpulse` fighting `Humanoid` upright gyro, (3) per-frame `MaxTorque` mutation shocks, and (4) `Humanoid:Move` catch-step chatter without hysteresis. Replace with critically damped, smooth, open-reference balance reactions driven by `RootPart` tilt + low-pass filtered acceleration/velocity.

### Steps
1. Update `src/shared/RagdollConfig.luau` with smoother, calmer `ActiveBalance` parameters (`SmoothingRate = 5.5`, slower `WindmillSpeed = 2.6`, hysteresis thresholds `CatchStepStartStuds = 1.45` / `CatchStepStopStuds = 0.65`, `CatchStepMinHold = 0.35`).
2. Update `src/character/ActiveRagdollController.luau`:
   - Remove `UpperTorso` -> `Waist` self-feedback loop (derive lean response strictly from `RootPart` tilt + heavily smoothed acceleration/turn rate + organic drunk sway).
   - Remove per-frame `rootPart:ApplyAngularImpulse` and per-frame `MaxTorque` writes inside `_stepDrunkStumbleMotion`.
   - Add hysteresis + minimum hold duration to reactive catch-step so `Humanoid:Move` never toggles rapidly.
   - Smoothly low-pass filter all balance pose targets (`SmoothedDanger`, `SmoothedLeanForward`, `SmoothedLeanRight`) for fluid, jitter-free human movement.
3. Verify with `rojo build`.

### Files to Touch
- `src/shared/RagdollConfig.luau`
- `src/character/ActiveRagdollController.luau`

## [gemini] 2026-11-27 - Closed-Loop Biomechanical Active Balance (Hip Hinge, Arm Windmill, Head Leveling, Catch-Step) [DONE]
### Goal
Upgrade balance retention in `Stumble` mode from open-loop sway to closed-loop human biomechanics reacting directly to real-time torso tilt and Center-of-Mass Capture Point: horizon-leveling head reflex, hip counter-hinge & knee crouch to lower CoG, natural bent elbows + directional arm windmilling & backward-slip arm throw, reactive catch-stepping, and dynamic core muscle stiffening under danger.

### Steps
1. Update `src/shared/RagdollConfig.luau` with `ActiveBalanceConfig` parameters (horizon leveling gain, hip counter-shift, windmill speed/amplitude, elbow flexion range, catch-step capture radius, danger core stiffening multiplier).
2. Update `src/character/ActiveRagdollController.luau`:
   - Cache `LeftFoot` and `RightFoot` references to compute real-time Center-of-Mass Capture Point vs. foot support midpoint.
   - Compute real torso local forward/sideways tilt errors (`actualLeanForward`, `actualLeanRight`) in `RunService.PreSimulation`.
   - Layer closed-loop balance corrections onto `Root` (CoG crouch + hip counter-shift), `Waist` (active counter-tilt fighting the fall), `Neck` (vestibular horizon leveling), `LeftShoulder`/`RightShoulder` + `LeftElbow`/`RightElbow` (bent-elbow directional windmilling & forward/backward slip arm swing), `LeftHip`/`RightHip` + `LeftKnee`/`RightKnee` (stance widening + balance crouch), dynamic core torque stiffening, and reactive catch-step (`Humanoid:Move`) when Capture Point drifts outside foot support.
3. Verify with `rojo build`.

### Files to Touch
- `src/shared/RagdollConfig.luau`
- `src/character/ActiveRagdollController.luau`

## [gemini] 2026-11-27 - Stronger Realistic Drunk Upper-Body Tone & Over-Lean Auto-Ragdoll [DONE]
### Goal
Stiffen upper-body (`Core` & `UpperLimbs`) muscle tone in `Stumble` mode so the character feels authentically drunk without flopping like spaghetti, and add an over-lean auto-ragdoll threshold (sustained tilt >= `46°` for `0.35s` or instant collapse >= `68°`) so the character resists falling normally but collapses naturally into `FullRagdoll` when leaning critically far, with smooth auto-recovery back up once settled.

### Steps
1. Update `src/shared/RagdollConfig.luau`:
   - Strengthen `Stumble` joint torques/damping (`Core`: `1650`, `UpperLimbs`: `340`, `LowerLimbs`: `2400`) and refine `StumbleMotion` amplitudes for grounded drunk realism.
   - Add `OverLeanConfig` (`RagdollAngleDeg = 46.0`, `InstantRagdollAngleDeg = 68.0`, `GraceTime = 0.35`, `AutoRecoverDelay = 2.6`).
2. Update `src/character/ActiveRagdollController.luau`:
   - Measure live torso tilt (`UpperTorso.CFrame.UpVector` vs `Vector3.yAxis`) inside `RunService.PreSimulation`.
   - Trigger `FullRagdoll` with directional topple impulse only when tilt persists beyond `GraceTime` or passes `InstantRagdollAngleDeg`, and optionally auto-recover back to previous locomotion mode after resting on the ground (`AutoRecoverDelay` + settled velocity).
   - Expose `OnModeChanged` callback so `ActiveRagdollClient.client.luau` replicates auto-ragdoll state changes cleanly to the server.
3. Verify with `rojo build`.

### Files to Touch
- `src/shared/RagdollConfig.luau`
- `src/character/ActiveRagdollController.luau`
- `src/character/ActiveRagdollClient.client.luau`

## [gemini] 2026-11-27 - Procedural Drunk Stumble & Weighted Realistic Walk (AJU Transform) [DONE]
### Goal
Make `Stumble` feel organically drunk/off-balance (layered sway, lurching speed oscillation, lateral weave drift, arm counter-flailing, head bobble, uneven knee crouch) and give `ActiveWalk` natural physical weight (acceleration lean, turn banking, subtle upper-body inertia) using safe `AnimationConstraint.Transform` layering in `RunService.PreSimulation` without ever touching `Motor6D` or letting unanimated joints accumulate drift.

### Steps
1. Update `src/shared/RagdollConfig.luau` with typed procedural tuning tables for `WalkMotion` (realistic lean/banking) and `StumbleMotion` (drunk sway amplitudes, arm counter-flail, speed cadence lurch, lateral drift strength, crouch dip) plus softer `Stumble` upper-body/arm torques.
2. Update `src/character/ActiveRagdollController.luau`:
   - Add drift-proof `AnimationConstraint.Transform` offset layering (`LastAppliedOffset` / `LastWrittenTransform` fuzzy check) inside `RunService.PreSimulation`.
   - Implement `_stepActiveWalkMotion(dt)` for natural acceleration pitch, turn banking, and head counter-stabilization.
   - Implement `_stepDrunkStumbleMotion(dt)` for multi-frequency pelvis/torso/neck drunk sway, counter-balance shoulder flail, heavy uneven knee bend, dynamic `WalkSpeed` cadence lurch, and subtle sideways weave impulse when walking.
   - Cleanly strip procedural `Transform` offsets and restore `OriginalWalkSpeed` when switching to `FullRagdoll`, returning to `ActiveWalk`, or calling `Destroy()`.
3. Verify build with `rojo build`.

### Files to Touch
- `src/shared/RagdollConfig.luau`
- `src/character/ActiveRagdollController.luau`

## [gemini] 2026-11-27 - Fix Stumble Mode Self-Collision Rocket Launch Bug [DONE]
### Goal
Eliminate the physics launch/flying bug in `Stumble` mode caused by non-kinematic `UpperTorso` and limbs colliding inside `HumanoidRootPart` (and leg limbs fighting `Humanoid.HipHeight` while walking).

### Steps
1. Update `src/shared/RagdollConfig.luau`: set `Stumble.EnableLimbCollisions = false` so active Humanoid locomotion uses native R15 collision flags without fighting `HipHeight`, and tune `Stumble` joint group torques smoothly.
2. Update `src/server/RagdollRigSetup.luau`: inject `NoCollisionConstraint` between `HumanoidRootPart` and ALL R15 body `BasePart`s (especially `UpperTorso`, `LowerTorso`, `Head`, shoulders, hips) plus `LeftUpperLeg`<->`RightUpperLeg` so dynamic limbs never collide inside `HumanoidRootPart`.
3. Update `src/character/ActiveRagdollController.luau`: ensure client-side `_ensureRootNoCollision` covers `HumanoidRootPart` against every tracked limb `BasePart` (cleaning up any client-created fallback constraints on `Destroy`).

### Files to Touch
- `src/shared/RagdollConfig.luau`
- `src/server/RagdollRigSetup.luau`
- `src/character/ActiveRagdollController.luau`

## [gemini] 2026-11-27 - Add ActiveRagdoll Client Init/Mode Output Logs [DONE]
### Goal
Add concise `print` diagnostics in `src/character/ActiveRagdollClient.client.luau` when the controller initializes and changes modes so runtime confirmation is immediately visible in Roblox Studio Output after restarting Rojo.

### Files to Touch
- `src/character/ActiveRagdollClient.client.luau`

## [gemini] 2026-11-27 - Production Active Ragdoll System (Avatar Joint Upgrade) [DONE]
### Goal
Implement a production-ready, strictly-typed (`--!strict`) modular Active Ragdoll system tailored for R15 Avatar Joint Upgrade (`AnimationConstraint` + `BallSocketConstraint` + `NoCollisionConstraint`) using Standard Humanoid locomotion, strict Server/Client authority boundaries, all 5 hard physics guardrails, and full defensive guards against NaN velocity spikes, custom/missing R15 hierarchies, and respawn state desync.

### Steps
1. Update `default.project.json` to map `src/character` -> `StarterPlayer.StarterCharacterScripts.ActiveRagdoll` while preserving existing `src/shared`, `src/server`, and `src/client` mappings.
2. Create `src/shared/RagdollConfig.luau` with strict types and presets (`ActiveWalk`, `Stumble`, `FullRagdoll`) separated by joint group (`Root`, `Core`, `UpperLimbs`, `LowerLimbs`), optional `SoftRootSway` parameters, recovery rates, and velocity-clamp thresholds.
3. Create `src/server/RagdollRigSetup.luau` for server-side spawn safety (waiting for `Workspace` ancestry & `LowerTorso.Root` `AnimationConstraint`, injecting missing `NoCollisionConstraint` between `HumanoidRootPart` and `LowerTorso`, managing `ActiveRagdollMode` replication via RemoteEvent/Attributes without ever mutating `Humanoid` states from Server).
4. Update `src/server/init.server.luau` to start `RagdollRigSetup` alongside `LimbHealthService`.
5. Create `src/character/ActiveRagdollController.luau` (`--!strict`, `--!native`) implementing the client-side state machine (`ActiveWalk`, `Stumble`, `FullRagdoll`, `Recovering`), `SetMode(mode)`, guarded beta property probing (`AngularStrength`/`AngularDamping`/`LinearStrength`/`LinearDamping`), smooth `GettingUp` recovery, `NaN`/extreme velocity sanitization in `RunService.PreSimulation`, and full cleanup on `Humanoid.Died` / character removal.
6. Create `src/character/ActiveRagdollClient.client.luau` as a thin character lifecycle bootstrap wiring `ActiveRagdollController` with server replication and mode test hotkeys (`Z`/`X`/`C`).
7. Verify Rojo sourcemap and place build (`rojo sourcemap` + `rojo build`).

### Files to Touch
- `default.project.json`
- `src/shared/RagdollConfig.luau`
- `src/server/RagdollRigSetup.luau`
- `src/server/init.server.luau`
- `src/character/ActiveRagdollController.luau`
- `src/character/ActiveRagdollClient.client.luau`

## [gemini] 2026-11-27 - R15 Limb Hit Detection & Body Health HUD (Click-to-Damage) [DONE]
### Goal
Build a clean, modular, strictly-typed R15 Avatar Joint Upgrade limb hit-detection and localized limb health system with an anatomical 15-limb paper-doll UI. Players can click any R15 limb with the cursor (3D raycast hit detection on their own character or any R15 rig/NPC in Workspace, plus direct UI limb click testing) to reduce that specific limb's HP on the server and inspect real-time per-limb health and joint info on the HUD.

### Steps
1. Create `src/shared/LimbTypes.luau` with strict Luau types for all 15 R15 limbs, health states, status levels (`Healthy`, `Injured`, `Critical`, `Broken`), and hit payloads.
2. Create `src/shared/LimbConfig.luau` mapping all 15 R15 Avatar Joint Upgrade limbs (`Head`, `UpperTorso`, `LowerTorso`, Left/Right Arms/Legs/Hands/Feet) with `MaxHealth`, `JointName`, display labels, and paper-doll layout coordinates.
3. Create `src/server/LimbHealthService.luau` for server-authoritative per-limb HP tracking, `BasePart` attribute synchronization (`LimbHealth`, `LimbMaxHealth`, `LimbStatus`), `RemoteEvent` handlers (`LimbHit`, `LimbReset`, `LimbStateSync`), and automatic initialization for all R15 player characters and R15 NPCs in Workspace.
4. Update `src/server/init.server.luau` as a thin bootstrap script starting `LimbHealthService`.
5. Create `src/client/HitDetector.luau` implementing cursor raycast hit detection (`Camera:ViewportPointToRay` + `Workspace:Raycast` filtered specifically to R15 limb `BasePart`s so hats/accessories never block headshots), live hover `SelectionBox` feedback, and click hit reporting.
6. Create `src/client/LimbHUD.luau` rendering an anatomical 15-limb R15 paper-doll HUD with per-limb HP bars/numbers, status badges (color + text), hovered/selected limb inspector (showing exact R15 limb name + Avatar Joint Upgrade joint name), clickable limb damage testing, Reset All HP button, and collapsible toggle.
7. Update `src/client/init.client.luau` as a thin bootstrap wiring `HitDetector`, `LimbHUD`, and server remotes.
8. Verify project structure with `rojo sourcemap default.project.json`.

### Files to Touch
- `src/shared/LimbTypes.luau`
- `src/shared/LimbConfig.luau`
- `src/server/LimbHealthService.luau`
- `src/server/init.server.luau`
- `src/client/HitDetector.luau`
- `src/client/LimbHUD.luau`
- `src/client/init.client.luau`

## [gemini] 2026-11-27 - Remove All DNS Files & Reset to Clean Rojo Template [DONE]
### Goal
Delete all DNS files (`src/character/`, `src/shared/Types.luau`, `src/shared/DNSConfig.luau`, `src/server/ImpulseTester.server.luau`) and reset `default.project.json` to the clean default Rojo project structure as requested by the user.

### Steps
1. Delete `src/character` directory and DNS files in `src/shared` and `src/server`.
2. Reset `default.project.json` to standard Rojo mapping (`src/shared`, `src/server`, `src/client`).
3. Verify `rojo sourcemap default.project.json`.

### Files to Touch
- `default.project.json`
- `src/shared/Types.luau`
- `src/shared/DNSConfig.luau`
- `src/character/MuscleController.luau`
- `src/character/ReflexController.luau`
- `src/character/DNSClient.client.luau`
- `src/server/ImpulseTester.server.luau`

## [gemini] 2026-10-23 - Active Balancing & Stumble Stepping Before Ragdoll [DONE]
### Goal
Fix premature ragdoll collapse so the character actively tries to balance itself first (reactive stumble stepping toward the Center of Mass velocity/offset vector, counter-tilt restoring torque, and arm counter-balancing), and only transitions to Full Ragdoll if recovery fails after a sustained critical imbalance or extreme tilt.

### Steps
1. Update `src/shared/Types.luau` and `src/shared/DNSConfig.luau`:
   - Tune `BalanceRadius` (`0.75`) so the balancing reflex engages early when pushed.
   - Add `StumbleStepGain`, `BalanceRestoringTorque`, `CriticalFallGraceTime` (`0.35s`), and raise `RagdollImpulseThreshold` so impacts trigger localized hit + active stumble balancing first instead of instant ragdoll.
2. Update `src/character/ReflexController.luau`:
   - Implement active stumble stepping (`Humanoid:Move(stepVector, false)`) in the direction of the Capture Point (`HorizontalOffset + HorizontalVelocity * 0.22`) so the character visibly steps to catch its balance.
   - Apply proportional uprighting counter-torque (`ApplyAngularImpulse`) on the torso while balancing.
   - Require critical imbalance (`offsetDistance >= RagdollBalanceRadius` or `tiltAngleDeg >= RagdollTiltAngleDeg`) to persist beyond `CriticalFallGraceTime` (or exceed extreme tilt `60°`) before surrendering to Full Ragdoll.
3. Update `src/server/ImpulseTester.server.luau`:
   - Tune projectile mass and speed range so impacts push the character off-balance to showcase active stumble recovery, with heavier shots occasionally overwhelming balance into full ragdoll.

### Files to Touch
- `src/shared/Types.luau`
- `src/shared/DNSConfig.luau`
- `src/character/MuscleController.luau`
- `src/character/ReflexController.luau`
- `src/server/ImpulseTester.server.luau`

## [gemini] 2026-10-23 - Full Ragdoll State Transition (Excluding Root Joint) [DONE]
### Goal
Implement automatic transition to Full Ragdoll state when the character exceeds critical balance thresholds (or critical tilt / heavy knockback), loosening all limb torques except the `Root` (`LowerTorso` <-> `HumanoidRootPart`) joint to prevent root separation/controller bugs, and automatically recovering (`GettingUp`) once settled.

### Steps
1. Update `src/shared/Types.luau` and `src/shared/DNSConfig.luau` with ragdoll tuning parameters (`RagdollBalanceRadius`, `RagdollTiltAngleDeg`, `RagdollImpulseThreshold`, `RagdollMinDuration`, `RagdollWakeSpeed`).
2. Update `src/character/MuscleController.luau`:
   - Exclude the `Root` joint (`LowerTorso` / `Root` `AnimationConstraint`) from loosening so `LowerTorso` stays firmly coupled to `HumanoidRootPart`.
   - Add `SetFullRagdoll(active: boolean)` which drops all non-Root limb torques to `PassiveTension` (`IsKinematic = false`, `CanCollide = true` on limbs), switches `Humanoid` to `Enum.HumanoidStateType.Physics`, and restores `Enum.HumanoidStateType.GettingUp` on wake.
   - Trigger full ragdoll automatically if a single impact exceeds `RagdollImpulseThreshold`.
3. Update `src/character/ReflexController.luau`:
   - Detect critical fall conditions in `PreSimulation`: COM offset exceeding `RagdollBalanceRadius` OR torso tilt angle exceeding `RagdollTiltAngleDeg`.
   - Trigger `MuscleController:SetFullRagdoll(true)` and manage recovery timer once the character settles on the ground.

### Files to Touch
- `src/shared/Types.luau`
- `src/shared/DNSConfig.luau`
- `src/character/MuscleController.luau`
- `src/character/ReflexController.luau`

## [gemini] 2026-10-23 - R15 Digital Nervous System (DNS) Architecture Setup [DONE]
### Goal
Generate the complete Rojo project configuration, directory structure, and production-ready strict Luau source code for an R15 "Digital Nervous System" (Active Ragdoll, Localized Muscle Tension, and Reflexes) using `AnimationConstraint` + `BallSocketConstraint` and `RunService.PreSimulation`.

### Steps
1. Create `default.project.json` mapping `src/shared`, `src/server`, and `src/character`.
2. Create `src/shared/Types.luau` with strict type definitions (`LimbData`, `DNSConfigType`, `ImpactPayload`, `ReflexState`, `ReflexCallbacks`).
3. Create `src/shared/DNSConfig.luau` with tuning parameters (`ImpactThreshold`, `PassiveTension`, `RecoveryRate`, `BalanceRadius`, `DebugVisuals`, and physical defaults).
4. Create `src/character/MuscleController.luau` implementing `--!strict` and `--!native`, `AnimationConstraint` scanning, Hybrid Kinematic Sleeping (`IsKinematic`), `BasePart.Touched` nociceptor impulse calculation, exponential torque recovery in `RunService.PreSimulation`, and debug color visualization.
5. Create `src/character/ReflexController.luau` implementing `--!strict` and `--!native`, Center of Mass vs. foot support polygon midpoint evaluation in `RunService.PreSimulation`, and stumble/protective brace reflex hooks.
6. Create `src/character/DNSClient.client.luau` as a thin lifecycle entry-point initializing and cleaning up `MuscleController` and `ReflexController`.
7. Create `src/server/ImpulseTester.server.luau` to periodically spawn high-density spheres and launch them at random R15 limbs using `ApplyImpulse`.
8. Verify Rojo project build (`rojo build`) to ensure project structure and Luau files compile cleanly into a `.rbxl` / `.rbxm` artifact.

### Files to Touch
- `default.project.json`
- `src/shared/Types.luau`
- `src/shared/DNSConfig.luau`
- `src/character/MuscleController.luau`
- `src/character/ReflexController.luau`
- `src/character/DNSClient.client.luau`
- `src/server/ImpulseTester.server.luau`
