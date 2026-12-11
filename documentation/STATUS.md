# Development status

## 2026-12-10 — Offline match flow, aircraft drop and winner screen
- Added an explicit offline match lifecycle: WAITING → COUNTDOWN → AIRDROP → ACTIVE → WON/LOST.
- Added a procedural transport aircraft that crosses the local Bihta test area during the drop phase; the player freefalls and can deploy the existing parachute.
- Added a landing event from the player controller so the combat phase begins only after touchdown.
- The match controller tracks the existing offline enemy bots; eliminating all tracked hostiles after landing declares a local champion, while player elimination declares a loss.
- Added a START MATCH HUD control, phase/status text and a reusable CHAMPION/ELIMINATED result overlay with retry.
- This remains a local offline prototype using the existing two bots. It is not a 100-player lobby, online matchmaking, authoritative server, or ranked result. Actual flight visuals, terrain landing and device QA remain necessary.
- Godot 4.3 GitHub Actions runs 231 and 232 passed editor import/script parsing, main-menu startup, combat-scene startup and Phase 2 smoke tests, including the new match lifecycle and winner checks.

## 2026-12-10 — Procedural audio foundation
- Added named Master, Music, SFX, UI and Ambient buses through the Godot default bus layout.
- Added an AudioManager autoload that generates original short PCM WAV placeholders at runtime; no third-party or copyrighted sound files are bundled.
- Wired movement footsteps, weapon fire, reload, hit impacts, pickups, safe-zone entry warning and Bihta outdoor ambience.
- Added separate persistent Master, SFX/UI and Ambient volume controls in Settings, plus an audio self-test report.
- Added Phase 2 smoke assertions for all five buses, generated sound streams and the looping ambience player.
- Godot 4.3 GitHub Actions run 227 passed the expanded Phase 2 checks.
- The Music bus is reserved but no soundtrack is supplied yet. These synthesized placeholders are functional feedback cues, not final recorded/production-quality game audio. Android speaker/Bluetooth and Windows listening QA remains required.

## 2026-12-10 — Mobile touch controls hardening
- Added responsive sizing for the virtual joystick and action buttons across compact and high-resolution landscape viewports.
- Added explicit touch ownership so a second finger cannot steal a held button or cause premature release.
- Restricted the right-side look-drag zone away from top HUD/map and lower action buttons to reduce accidental camera movement while tapping HUD controls.
- Added application/window focus-loss cleanup to release held virtual actions and avoid stuck movement/fire after app switching.
- Extended the Godot Phase 2 smoke test to cover jump press/release, fire multi-touch ownership, sticky crouch cleanup, compact viewport placement and joystick movement.
- Godot 4.3 GitHub Actions run 217 passed the expanded Phase 2 checks. Real Android visual, ergonomics, multi-touch and frame-time checks are still required.

## 2026-12-10 — Export-safe terrain raster loading
- Changed the Bihar DEM loader to load the imported PNG as a Texture2D through Godot's ResourceLoader and read pixels with get_image(), rather than relying on Image.load_from_file() against a res:// path.
- Updated the Phase 2 smoke test to inspect the imported DEM and satellite Texture2D resources the same way.
- This is intended to keep packaged PCK/Android builds from depending on loose source files in the editor filesystem. Godot 4.3 CI runs 211 and 212 passed; Android export/runtime validation remains required.

## Phase 2 — Offline gameplay prototype
- The source now includes the match lifecycle, two local offline bots, aircraft/drop phase, parachute, winner/defeat screen, audio foundation, loot/backpack, attachments, multiple weapon archetypes, vehicle prototype, squad AI support/revive systems and prone movement.
- These features remain an offline prototype. There is no online ranked matchmaking, authoritative server, persistent competitive ranking, or verified 40-player capacity.
- Real Android and Windows visual, touch, audio, physics and performance QA remain open.

## 2026-12-11 — Prone/crouch regression coverage and CI validation
- Added explicit regression assertions for prone/crouch mutual exclusion, refusing a crouch request while prone, crouch-to-prone transitions, and restoration to standing capsule height.
- Added a dedicated Godot 4.3 GitHub Actions workflow that runs on pull requests and feature-branch source changes. It validates editor import/script parsing, main-menu startup, offline match-scene startup and the Phase 2 gameplay smoke suite.
- Validation passed on both the pull-request event and feature-branch push event: [PR validation run](https://github.com/RebelBihta/rebels-of-bihar-game/actions/runs/48745077010).
- This is automated headless validation only. It does not claim Android/Windows device QA, an installable Android APK, production art/audio, online multiplayer, or release readiness.

## Remaining completion gates
1. Complete real Android landscape testing: movement, camera, fire, reload, weapon swap, inventory, vehicle and parachute touch controls.
2. Fix issues found by device testing; profile frame time, memory, loading and thermal behavior on a mid-range phone.
3. Finish map traversal, cover, interiors, spawn fairness and safe-zone balancing.
4. Improve bot navigation/combat and match pacing while clearly labelling all bots as offline AI.
5. Install the exported debug APK on a physical Android phone; verify launch, landscape orientation, touch controls, gameplay, audio, memory and thermal performance. Configure production signing only after QA.
6. Design ranked-only tiers/scoring and season rules, but keep online rank awards disabled until a server-authoritative backend exists.
7. Evaluate genuinely free backend quotas and terms; implement real Solo/Duo/Squad matchmaking only after server validation and network/load testing.


## 2026-12-11 — Android debug APK export
- Added a repeatable Godot 4.3 Android debug export workflow using Java 17 and Android SDK build tools.
- Android export completed successfully; APK artifact: `RebelsOfBihar-Android-Debug`.
- Build run: https://github.com/RebelBihta/rebels-of-bihar-game/actions/runs/48745567405
- Artifact is a debug/test build, not a signed production release. It has not yet been installed and tested on a physical Android device.
- Automated export confirms packaging only; it does not prove touch ergonomics, gameplay correctness, frame rate, memory use, thermal stability or release readiness.


## 2026-12-11 — Player sinking / DEM elevation recovery fix
- Registered the generated Bihta DEM terrain as a ground-height provider.
- Player fall recovery now compares player Y against the sampled terrain elevation instead of a fixed world-space `-30m` threshold.
- Aircraft drop starts relative to the actual terrain surface (`ground + 110m`), and parachute deployment/failed-drop recovery use terrain-relative height checks.
- Godot validation is running for this change: https://github.com/RebelBihta/rebels-of-bihar-game/actions/runs/48747019050
- Physical Android reproduction is still required to confirm the reported sinking issue is resolved in the installed build.


## 2026-12-11 — 3D-style tactical minimap
- Reworked the compact Bihta HUD minimap into an isometric 3D-style tactical display.
- Added layered terrain tiles, raised landmark/building blocks, elevated road/rail/canal corridors, safe-zone outline, and a directional player marker that reflects player heading and elevation.
- Expanded Bihar overview and satellite-map screens remain separate and unchanged.
- Godot validation for this minimap change: https://github.com/RebelBihta/rebels-of-bihar-game/actions/runs/48747216106 (pending at time of update).
- This is an isometric 2.5D drawing in the HUD, not a live 3D-rendered camera viewport. A true live 3D map viewport can be a later upgrade if device performance allows.


## 2026-12-11 — Firearm hand-grip / armed-idle correction
- Weapon visual is now offset relative to the right-hand socket so the pistol grip is positioned at the palm rather than leaving the receiver origin at the hand.
- Soldier animation selection now prioritizes armed/rifle idle clips before generic idle clips.
- Procedural fallback arms stay in a ready-to-hold pose whenever the weapon system is active, instead of dropping into an unarmed arm-swing idle pose.
- Automated validation triggered for this update; correct hand alignment still needs visual confirmation in the Android build because imported GLB bone orientation and animation clips determine the final pose.


## 2026-12-11 — Bihta map road-network expansion
- Added five additional Bihta/Amhara connector roads linking village sectors, industrial yards, the education/campus corridor and market approach.
- Authored road meshes now interpolate long route segments to roughly 24 m samples and conform both edges to the installed DEM height sampler, reducing terrain gaps along elevation changes.
- Updated terrain pipeline documentation. Roads remain visual-only; terrain collision is still authoritative.
- Godot and Android export validation are triggered for this commit. In-game route placement, vehicle traversal and Android performance still require device QA.


## 2026-12-11 — River, bridges and village-sector map pass
- Added a seasonal river corridor and a secondary drainage channel across the expanded Bihta-Amhara map, following sampled DEM heights.
- Added two raised collision-enabled bridge crossings with guardrails and labels.
- Expanded collision-enabled low-rise village clusters from four to seven sectors.
- Updated the terrain pipeline documentation. These authored watercourses/bridges are gameplay approximations and need visual, traversal and vehicle-clearance QA; they are not survey-verified real-world hydrology or bridge placements.
- Godot validation and Android debug export triggered for this revision; see latest Actions runs.


## 2026-12-11 — Forest, high-ground, interiors and loot expansion
- Added three batched woodland belts (180 instanced trees total) to add concealment and alternate combat routes while limiting draw-call growth.
- Added three DEM-aware ridge meshes with matching collision, creating traversable high-ground positions.
- Reworked the seven-sector outskirts houses into walkable interiors with split front walls and a clear doorway, collision-enabled floor/walls/roof and basic interior props.
- Added deterministic med kit, armor, carbine ammo and red-dot loot pickups inside selected houses, reusing the existing pickup/inventory flow.
- These are authored gameplay locations, not surveyed land-use or topographic claims. Visual, collision, traversal, loot reach and mobile performance QA remain required.
- Godot validation and Android debug export are triggered for this revision; check the latest Actions runs before installing a build.


## 2026-12-11 — Bihta tactical lookout landmark
- Added an elevated lookout POI with four DEM-grounded supports, a collision-enabled deck, guarded edges, low cover and a gradual 20-step stair approach.
- The lookout is an authored gameplay landmark for elevated sightlines and rotation choices, not a surveyed real-world structure.
- Automated Godot validation and Android debug export are triggered by this change. Stair traversal, collision, sightline fairness and mobile performance still require device QA.


## 2026-12-11 — Distributed Bihta combat-cover lanes
- Added three authored cover clusters around the market approach, industrial yard and woodland edge.
- Clusters combine waist-high concrete/sandbag-style barriers and industrial container hard cover, with intentional gaps to preserve multiple traversal routes.
- Added readable in-world POI labels for each combat lane. All props use collision-enabled static geometry and reuse the existing material/box helpers.
- These are gameplay-authored cover layouts, not surveyed real-world tactical structures. Cover height, weapon line-of-sight, bot navigation, player traversal and mobile frame-time still need in-game QA.
- Code commit: e752101f5b91e050a1d2e23ca87fefcfee061dcd. Godot validation and Android debug export must pass on this revision before a new APK is treated as available.


## 2026-12-11 — Two-storey enterable rooftop combat POI
- Added an authored two-storey combat block at the north-west outskirts gameplay sector.
- Includes collision-backed ground floor, walkable upper-floor slab, perimeter walls with stair landing opening, flat rooftop deck, low parapet rails, and two exterior stair flights linking ground-to-upper-floor and upper-floor-to-roof.
- Added in-world labels for the building and rooftop access. The building uses existing terrain-relative box placement so its structures follow the sampled local DEM elevation.
- This is a gameplay-authored building layout, not a surveyed real-world structure. Stair traversal, doorway clearance, collision seams, rooftop edge safety, player camera clearance, and bot navigation remain subject to in-game QA.
- Code commit: daf7115cfc150314b78f5ba71e474ac38b0cf74b. CI validation and Android export are pending for this revision.


## 2026-12-11 — Rooftop firing positions
- Added three low, collision-backed rooftop cover pieces to the two-storey combat block.
- Cover is positioned to create protected firing angles while preserving a central movement route from the rooftop stair landing.
- This is an authored gameplay layout; rooftop traversal, camera clearance, firing lines and cover balance still require physical-device gameplay QA.
- Godot validation and Android debug export are triggered for this revision; use the latest successful Actions run before treating a new APK as available.


## 2026-12-11 — Combat-block windows and interior cover
- Added framed rear and west-side firing-window openings to the ground floor of the two-storey combat block.
- Added three low, collision-backed interior cover pieces while preserving a central movement lane from the front entrance toward the stair-side area.
- Openings are static geometry, not animated/interactable windows or doors.
- Stair clearance, window sightlines, collision seams, and player traversal still require physical Android gameplay QA.

## 2026-12-11 — Upper-floor firing windows and combat cover
- Added framed rear, front and west-side firing-window openings to the second storey of the two-storey combat block; the east-side stair landing opening remains intact.
- Added three low, collision-backed upper-floor cover pieces positioned away from the main stair axis to preserve a central traversal route.
- Geometry is static and gameplay-authored. Window sightlines, cover balance, stair clearance, collision seams and mobile performance still require in-game QA.
- Godot validation and Android debug export are triggered for this revision; check the latest Actions runs before using a new APK.

## 2026-12-11 — Two-storey combat block exterior courtyard
- Added a gameplay-authored exterior courtyard around the two-storey rooftop combat POI.
- Split front-approach cover leaves a clear central path to the entrance; offset sandbag and concrete pieces provide flank-to-flank repositioning options.
- Added west-flank and rear service-side cover while deliberately keeping the east exterior stair lane open.
- Added a small courtyard landmark label. All new cover uses collision-enabled geometry.
- Geometry placement, ground clearance, entrance traversal, stair-lane clearance, combat balance and Android performance remain subject to in-game QA.
