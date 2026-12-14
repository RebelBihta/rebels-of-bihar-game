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
- Godot 4.3 GitHub Actions run 227 passed editor import/script parsing, main-menu startup, combat-scene startup and Phase 2 mechanics smoke tests, including the audio checks.
- The Music bus is reserved but no soundtrack is supplied yet. These synthesized placeholders are functional feedback cues, not final recorded/production-quality game audio. Android speaker/Bluetooth and Windows listening QA remains required.

## 2026-12-10 — Mobile touch controls hardening
- Added responsive sizing for the virtual joystick and action buttons across compact and high-resolution landscape viewports.
- Added explicit touch ownership so a second finger cannot steal a held button or cause premature release.
- Restricted the right-side look-drag zone away from top HUD/map and lower action buttons to reduce accidental camera movement while tapping HUD controls.
- Added application/window focus-loss cleanup to release held virtual actions and avoid stuck movement/fire after app switching.
- Extended the Godot Phase 2 smoke test to cover jump press/release, fire multi-touch ownership, sticky crouch cleanup, compact viewport placement and joystick movement.
- Godot 4.3 GitHub Actions run 217 passed editor import/script parsing, main-menu startup, combat-scene startup and Phase 2 mechanics smoke tests, including the new touch-control assertions. Real Android visual, ergonomics, multi-touch and frame-time checks are still required.

## 2026-12-10 — Export-safe terrain raster loading
- Changed the Bihar DEM loader to load the imported PNG as a Texture2D through Godot's ResourceLoader and read pixels with get_image(), rather than relying on Image.load_from_file() against a res:// path.
- Updated the Phase 2 smoke test to inspect the imported DEM and satellite Texture2D resources the same way.
- This is intended to keep packaged PCK/Android builds from depending on loose source files in the editor filesystem. Godot 4.3 CI runs 211 and 212 passed editor import/script parsing, main-menu startup, combat-scene startup and Phase 2 smoke tests; Android export/runtime validation remains required.

## Phase 1 — Foundation
- Godot 4.3 project source is unpacked and tracked in the repository.
- Main menu, settings, pause, third-person movement/camera, placeholder Bihta-inspired map (including market and canal bridge landmarks) and touch controls are present.
- Godot 4.3 headless editor parsing, main-scene startup, combat-scene startup and Phase 2 mechanics smoke tests are covered by GitHub Actions.

## Phase 2 — Offline gameplay prototype

| System | State |
|---|---|
| Exactly two main weapon slots | Implemented in source |
| Separate pistol sidearm | Implemented in source |
| Carbine / shotgun / pistol ammo, reload, spread and recoil | Implemented in source |
| Mouse and touch fire / reload / swap controls | Implemented in source |
| Weapon loadout panel | Implemented in source |
| Stationary practice targets | Implemented in source; not AI bots |
| Health and armor stats | Implemented in source |
| Med Kit / Armor Plate / ammo pickups | Implemented; consumables store in backpack, ammo adds to reserve |
| 12-slot local backpack with stack counts and manual consumable use | Implemented in source; UX and Android touch QA pending |
| Shrinking safe zone and outside-zone damage | Implemented in source; timing/balance test pending |
| One drivable vehicle with hold-to-accelerate and enter/exit | Implemented in source; physics/touch tuning pending |
| Drag-and-drop inventory, item dropping, attachments and expanded loot tables | Not implemented |
| AI bots and parachute/drop phase | Not implemented |
| Multiple vehicle types and vehicle damage | Not implemented |
| Final Bihar map, production art and recorded music soundtrack | Not implemented |
| Ranked matchmaking, seasons and real multiplayer backend | Not implemented |

## Locked rules
- Ranked only; no Casual or Unranked mode.
- Exactly two main weapon slots plus one pistol sidearm.
- Stationary practice targets are not presented as bots or real players.
- No fake matchmaking, fake online players or simulated online ranks.
- Online systems remain unimplemented until a real backend is available.

## Required QA before calling Phase 2 complete
- Godot 4.3 headless editor, main scene and combat scene checks.
- Real Android landscape testing for touch firing, reload, weapon switching and vehicle controls.
- Visual check of pickup overlap, safe-zone boundary, vehicle collision and camera transitions.
- Performance profiling on a real mid-range Android device.

## Phase 2.1 — Backpack and consumable loot
- Added a 12-slot local backpack with stack counts (up to five matching items per stack).
- Med Kits and Armor Plates are stored on pickup; they no longer auto-apply.
- Players can open the backpack with the on-screen BACKPACK button or B key and manually use a Med Kit / Armor Plate when health or armor is below maximum.
- Ammo pickups continue to add reserve ammunition directly to the relevant weapon.
- Added headless smoke-test coverage for storage, no auto-apply, and manual consumable use.
- This remains an offline prototype; no online inventory synchronization or ranked rewards are implemented.


## Phase 2.2 — Realistic graphics foundation
- Updated the practice-range environment with quality-scaled sky ambient lighting, filmic tonemapping, tuned color grading, restrained glow, atmospheric fog, warm sunlight and more deliberate directional shadow settings.
- Kept the Godot 4.3 GL Compatibility renderer for the current Android-first prototype.
- This is an initial lighting/atmosphere pass only. The map still uses placeholder primitive geometry; production-quality terrain, building, soldier, weapon and vehicle assets remain future work.
- See [GRAPHICS_ROADMAP.md](GRAPHICS_ROADMAP.md) for the locked art direction and staged asset plan.


## Phase 2.3 — Procedural realism and asset-detail pass
- Added multi-cluster foliage crowns and branches to procedural trees.
- Added quality-scaled scattered rock dressing and grass tufts.
- Added road edge/shoulder detail, roadside reflective markers and railway fastener accents.
- Added facade windows, doors, roof trim, shop glazing/sign details and industrial container seams.
- Added original tactical soldier gear silhouette details and a more detailed utility SUV exterior.
- Existing gameplay logic, map landmarks and weapon-slot rules remain unchanged.
- Godot 4.3 headless parsing, main-menu startup, combat-scene startup and Phase 2 smoke tests passed in GitHub Actions run 76 (including the initial graphics assets).
- This remains a procedural visual improvement, not final photorealistic assets. Blender production models, PBR textures, animation and real-device visual/performance QA remain required.


## Phase 2.4 — Procedural materials and weapon presentation
- Added a world-space procedural terrain shader blending natural grass, dry soil and fine surface variation without external texture downloads.
- Added a procedural worn-asphalt shader to NH-83 while preserving road markings.
- Added weapon rail, optic/glass, magazine, foregrip, muzzle brake and a short-lived muzzle-flash visual.
- Extended Phase 2 smoke tests to check terrain/asphalt shader resources and weapon VFX setup.
- Godot 4.3 headless editor parsing, main-menu startup, combat-scene startup and Phase 2 smoke tests passed in GitHub Actions run 77, including both procedural shaders and weapon VFX resource assertions.
- Android rendering/performance QA remains pending; these procedural materials are a foundation, not final photogrammetry/PBR art.


## Phase 2.5 — Environment prop dressing
- Added non-colliding industrial barrels and wooden pallets to the industrial yard.
- Added a fictional tech-base antenna mast, cross arms, beacon, control panel and conduit details.
- Added subtle canal surface glints and bridge-side post details.
- These are procedural lightweight meshes; gameplay collision and the existing map landmarks are preserved.
- Latest prop-dressing commit: `dabec65f7b64a6f39b956069728bc9816516c7b3`. Godot 4.3 GitHub Actions run 78 passed editor parsing, main-menu startup, combat-scene startup and Phase 2 mechanics smoke tests for this pass. Android visual/performance QA remains pending.


## Phase 2.6 — Character animation and combat presentation
- Added subtle procedural idle breathing and helmet motion to the original soldier model; existing walk/sprint/crouch movement remains intact.
- Added short-lived world-space impact sparks with a small light when hitscan shots strike geometry.
- Vehicle wheel hubs now rotate with the tyres instead of remaining visually static.
- Expanded Phase 2 smoke tests to check soldier visual nodes, impact-effect availability and tyre/hub animation setup.
- Godot 4.3 GitHub Actions run 82 passed editor parsing, main-menu startup, combat-scene startup and Phase 2 mechanics smoke tests, including the new character/impact/wheel assertions. Android visual/performance QA is still required.


## Phase 2.7 — Weapon handling animation
- Added lightweight procedural weapon sway tied to player movement speed.
- Added visible recoil kick and smooth recovery on shots.
- Reload now animates the magazine down and back during the reload window; ammunition transfer rules and reload timing remain unchanged.
- Expanded smoke tests to check the animated magazine and weapon-motion update method.
- Godot 4.3 GitHub Actions run 85 passed editor parsing, main-menu startup, combat-scene startup and Phase 2 mechanics smoke tests, including the new weapon animation assertions. Android touch/performance QA remains pending.


## Phase 2.8 — Vehicle handling visuals
- Front wheels now use independent steering mounts and visibly turn with steering input.
- SUV body receives subtle speed-scaled cornering lean and suspension-like vertical motion.
- Existing vehicle physics, speed limits, collision and entry/exit behavior remain unchanged.
- Smoke tests assert both front steering mounts and the animated vehicle visual.
- Automated validation is running; physical Android handling/performance checks remain outstanding.


## Phase 2.9 — Responsive third-person camera
- Camera field of view now eases wider while sprinting, narrows slightly while crouched, and uses a restrained drop-phase setting.
- Camera transitions are smoothed; player movement, aiming sensitivity and combat rules are unchanged.
- Smoke tests assert the player camera is attached.
- Godot 4.3 GitHub Actions run 89 passed editor parsing, main-menu startup, combat-scene startup and Phase 2 smoke tests, including the camera and vehicle visual assertions. Android visual and frame-rate checks remain pending.


## Phase 2.11 — Realistic human soldier asset integration
- Integrated the tracked `soldier_human.glb` as the primary player character visual.
- Retained the original procedural soldier as a fallback if the GLB cannot be imported or instantiated; the old visual references remain available for smoke-test compatibility.
- Added recursive AnimationPlayer discovery and best-effort idle / walk / run / jump animation selection when matching clips are present in the imported asset.
- Kept the CharacterBody3D capsule, movement, collision, camera, weapon controller and gameplay state independent of the imported render model.
- Added a smoke-test assertion that the realistic GLB instance is present when the repository asset is available.
- Godot 4.3 GitHub Actions run 128 passed editor import/script parsing, main-menu startup, combat-scene startup and Phase 2 mechanics smoke tests. The GLB import generated and committed its extracted texture/import sidecar resources. Headless dummy rendering emitted non-fatal mesh-storage diagnostics and an LOD normal warning; these still need inspection.
- This source integration is not yet visually verified on Android. Model scale/orientation, rig compatibility, animation clip names, weapon grip alignment, shadows and frame-time must be checked in Godot 4.3 and on a real device before calling the character production-ready.

## Phase 2.10 — Responsive combat reticle
- Replaced the static center cross with a four-prong reticle that expands with movement speed, airborne state, weapon spread and visual recoil; crouching tightens it slightly.
- Confirmed hits briefly show a brighter hit marker; no damage, weapon balance or hit detection rules were changed.
- Added headless smoke assertions for the spread calculation and HUD reticle attachment.
- Godot 4.3 GitHub Actions run 93 passed editor parsing, main-menu startup, combat-scene startup and Phase 2 mechanics smoke tests, including responsive reticle assertions.
- Android touch readability and device performance checks remain pending.



## Phase 2.12 — Tactical minimap and expanded map
- Added a persistent top-right minimap to the gameplay HUD; it tracks the live player position and facing direction.
- Tapping the minimap expands a full-screen tactical map. Tap the close control in the upper-right to return to the minimap; opening the map does not pause the offline match.
- Added map landmarks for Bihta Station, Bihta Market, Village, Industrial Yard, Tech Base and Canal Bridge, plus the live safe-zone boundary.
- Kept the full map square so its 200 x 200 metre world coordinates retain correct proportions on portrait and landscape screens.
- Touch movement controls are released and disabled while the expanded map is open, then restored when it closes.
- Android visual/touch QA remains pending; confirm visibility and tap targets on the target phone before treating the map as device-verified.

## Phase 2.13 — Weapon visual detail pass
- Added additional procedural firearm furniture: handguard ventilation slots, trigger guard and trigger, pistol grip, front/rear sights, charging handle and magazine ribs.
- Existing weapon stats, ammo, fire rate, recoil, hit detection and the two-main-plus-sidearm loadout rules are unchanged.
- These are lightweight procedural visual details, not final scanned/production weapon assets. Weapon grip alignment with the imported soldier GLB still needs device inspection.
- Godot 4.3 GitHub Actions run 134 passed editor import/script parsing, main-menu startup, combat-scene startup and Phase 2 mechanics smoke tests. Android visual/touch QA remains pending.


## Phase 2.14 — Bihar place-name region overview
- Expanded tactical map now switches to a Bihar region overview with the exact places previously requested: Patna, Bodh Gaya, Rajgir, Nalanda, Vaishali, Sasaram, Madhubani and Valmiki Nagar.
- Patna landmarks include Gandhi Maidan and Ganga Riverfront; Sasaram includes Rohtas Fortress.
- Bihta area is called out with Bihta, IIT Patna / Amhara, NIT Patna - Bihta and NSIT - Amhara.
- The current playable 200 x 200 metre area remains the Bihta prototype; the statewide view is a schematic regional overview, not a surveyed/georeferenced map. The live player is marked in the Bihta area.
- Godot 4.3 GitHub Actions run 135 passed editor import/script parsing, main-menu startup, combat-scene startup and Phase 2 mechanics smoke tests. Device visual QA and exact geographic/landmark layout remain to be checked.

## Phase 2.15 — DEM-driven 3D terrain pipeline
- Added a Godot 4.3 terrain builder that converts a grayscale elevation raster into a lit 3D mesh, applies an optional aligned satellite/land-cover albedo texture, and can generate static terrain collision.
- Added a documented open-data pipeline using NASA SRTM/NASADEM or Copernicus DEM for elevation and Copernicus Sentinel-2 for imagery, including licensing/attribution and Android performance constraints.
- The raster datasets are not yet committed, and the current playable map has not yet been replaced. The Bihar overview remains schematic until georeferenced DEM and imagery files are processed and installed. Do not claim satellite-map integration or geographic accuracy yet.

## Phase 2.16 — DEM terrain hook and raster preparation
- Connected the gameplay test ground to the DEM terrain builder when `assets/maps/bihar/bihta_dem.png` is present; the procedural ground remains the safe fallback when no raster is installed.
- Added `tools/prepare_bihar_map.sh` for aligning an openly licensed DEM and satellite RGB raster to the same WGS84 bounds and producing the game input images. It requires GDAL and records source/provenance fields.
- Added the Bihar map asset folder instructions and source-credit template.
- Actual DEM and satellite raster files are still absent; therefore the running game continues to use its procedural fallback until those licensed inputs are supplied and processed. This change is a data-ready integration, not a claim that satellite imagery is already visible in-game.


## Phase 2.17 — DEM-aware player spawn
- Added bilinear height sampling to the terrain builder so gameplay systems can query the generated DEM surface in local X/Z coordinates.
- When a processed Bihta DEM is installed, the player spawn and saved respawn point are raised to the sampled terrain height plus the existing one-metre clearance. The procedural-ground fallback remains unchanged.
- This prepares terrain-following spawn placement only; existing roads, buildings, props, targets and vegetation are still authored against the flat prototype ground and need terrain-aware placement before a real DEM can safely become the default map.
- Copernicus DEM GLO-30 is a freely downloadable global 30 m product for general public users; the official Copernicus Data Space documentation describes its access conditions. Actual raster data is still not bundled in the repository.


## Phase 2.18 — Terrain-aware Bihta placement
- Added a shared terrain-height lookup in the practice scene and used it to offset procedural structures and labels, trees, practice targets, loot pickups and the parked practice SUV when a DEM raster is installed.
- Flat-ground fallback behavior is unchanged when no DEM is present.
- Extended the Phase 2 smoke test to verify vehicle, target and loot placement against the shared terrain sampler. The roads and long structures are still single flat meshes anchored at their centre sample; they do not yet bend to local slopes. Terrain-following roads, mesh deformation, navigation and vehicle physics on uneven ground remain future work.
- Real DEM and aligned satellite raster assets are still not present in the repository. This code prepares placement but does not activate satellite imagery or make the prototype geographically accurate.


## Phase 2.19 — Terrain-following NH-83 road mesh
- Replaced the single flat NH-83 asphalt slab with a subdivided east-west mesh. Every road vertex samples the DEM height, so the road surface follows changing elevation across the route; lane markings use the same terrain-following strip builder.
- Preserved the existing asphalt shader and flat-ground fallback. The new road is a visual surface without added collision; the existing prototype road did not provide road collision.
- Added smoke-test coverage for road mesh creation, subdivision count and every vertex's sampled height offset.
- Railway, canal, long structures, building foundations and slope-aware vehicle/navigation physics are not covered by this pass. Actual DEM and satellite rasters remain absent, so the live fallback map remains flat until licensed data is installed.


## Phase 2.20 — Terrain-following railway and canal surfaces
- Replaced the flat railway ballast slab and both rails with subdivided terrain-sampled meshes; the existing sleepers continue to use terrain-aware point placement.
- Replaced the long flat canal water slab and its two long banks with subdivided DEM-following surfaces.
- Added automated smoke assertions for railway mesh creation, both rails, canal water and sampled-height clearance.
- This is visual terrain conformation; long railway/canal collision and bridge-deck slope physics still require a dedicated collision mesh and in-engine/device validation. With no processed DEM installed, the procedural fallback remains flat.


## Phase 2.21 — Terrain-conforming canal bridge deck and collision
- Replaced the flat canal crossing slab with a subdivided two-axis deck mesh whose vertices sample the same DEM height function as the terrain.
- Generated a static trimesh collision shape directly from the deck mesh, keeping the walkable collision surface aligned with the visible deck.
- Added smoke assertions for deck subdivision, DEM clearance and the matching static collision body.
- Guardrail placement remains a lightweight prototype detail; full slope-aware guardrail alignment, support piers, vehicle suspension tuning and Android physics QA remain outstanding. Actual DEM and satellite inputs are still absent, so current fallback terrain is flat.


## Phase 2.22 — DEM-sampled structure foundation pads
- Added subdivided, terrain-sampled foundation pads beneath village houses, Bihta market shops, the station platform and industrial containers.
- Each pad uses the same terrain-height sampler as the road/bridge pipeline and has a matching static trimesh collision surface, reducing gaps on uneven terrain.
- Added smoke checks for representative village, market and station foundations.
- Current pads are thin top-surface foundations, not full retaining walls or individually levelled building floor systems. Real DEM input, wall-height adaptation and on-device collision QA remain outstanding.

## Phase 2.23 — Foliage rendering cost pass
- Kept the existing graphics-quality-scaled tree counts and disabled separate shadow casting on small branch/crown meshes to reduce draw and shadow workload.
- Added finite visibility ranges to branch and crown detail meshes so distant foliage detail is culled earlier.
- Tree trunks retain their collision and primary silhouette; this is a conservative optimization, not a replacement for MultiMesh batching or device profiling.


## Phase 2.24 — Chunked DEM terrain and collision
- Reworked the heightmap terrain builder to generate independently named terrain chunks (default 4 × 4) instead of one statewide mesh/collision object.
- Each chunk has its own mesh and optional static trimesh collision body; shared global grid-edge samples preserve continuity, and satellite UVs stay aligned across the full terrain.
- Added a smoke check for the terrain builder script and its default chunk configuration. Full synthetic DEM collision validation remains pending after headless renderer limitations were observed.
- Chunk nodes now carry grid-bound metadata for future streaming/LOD. Automatic streaming and reduced-resolution distant LOD meshes are not yet implemented; real DEM assets and Android profiling remain required.


## Phase 2.25 — Terrain LOD and structural support pass
- Added per-chunk half-resolution far terrain meshes with distance visibility ranges (near detail to 1,800 m; far detail to 5,000 m). Full-detail terrain collision remains enabled.
- Re-centred chunk mesh nodes so per-chunk visibility distance is measured from each chunk rather than the terrain root.
- Fixed DEM sampler readiness: terrain height queries become active after the terrain chunks have been built.
- Upgraded building foundations with level cap slabs, collision and four terrain-cut support piers. Village houses, market shops, station platform elements and industrial containers now use the foundation datum for vertical seating.
- Added four collision-enabled concrete support piers to the Bihta canal bridge.
- Smoke checks now cover the LOD mesh builder, a level foundation cap and a bridge support pier. Actual DEM runtime, LOD transition appearance and Android profiling remain pending because the source rasters are not yet installed.


## Phase 2.26 — Bihta open-data terrain and mobile vegetation batch
- Added a GitHub Actions raster acquisition workflow and Python processor for Copernicus DEM GLO-30 Public plus Sentinel-2 Level-2A Collection 1 imagery via Earth Search STAC.
- The requested crop is a 6 km square centred near Bihta/Amhara (WGS84 84.84,25.53,84.90,25.584). The processor writes the game-ready 257x257 elevation PNG, 2048x2048 RGB texture, selected-scene/elevation metadata and attribution record. Workflow commits only processed outputs, not raw COGs.
- Terrain now reads actual world span and P01–P99 vertical relief from the generated metadata, avoiding hardcoded elevation exaggeration.
- Grass blades are grouped into three GPU MultiMesh batches instead of creating hundreds of separate MeshInstance3D nodes. Road edge paint/shoulders are subdivided terrain-following strips; roadside details, rocks and grass sample DEM elevation.
- Pending external result: the raster workflow must finish successfully and commit the binary assets. If the data provider returns no matching tile/scene, the workflow will fail transparently and the game will retain its documented procedural fallback.


## Phase 2.27 — Real Bihta map rasters installed
- Successfully generated and committed real Bihta-Amhara DEM and Sentinel-2 satellite texture from open Copernicus sources. DEM PNG: 257x257 (44,908 bytes); satellite PNG: 2048x2048 RGB (6,118,109 bytes). Metadata and source credits are committed alongside them.
- AOI bounds: 84.84,25.53,84.90,25.584 (WGS84), 6 km square. Copernicus GLO-30 P01–P99: 55.151–64.076 m; terrain relief: 8.925 m. Sentinel scene S2A_T44RRP_20261209T045511_L2A, acquired 2026-12-09, reported cloud cover 0.012297%.
- Runtime terrain reads the metadata to set 6,000 m world span and actual relief; the Sentinel RGB is used as terrain albedo. Added smoke checks for raster dimensions and metadata binding.
- Vegetation pass batches grass into three MultiMesh draw groups and conforms road shoulders/edge paint, rocks, grass and small roadside details to sampled DEM heights.
- Limits: GLO-30 is approximately 30 m source spacing; it is not building-level LiDAR. Android GPU/memory/performance and in-device visual QA remain pending.

- LOD visibility ranges are scaled to the installed 6 km AOI: full-detail terrain to 1,800 m from each chunk origin and reduced far terrain from 1,800 m to 5,000 m, so central gameplay and distant map chunks are not accidentally culled.

- Expanded tactical map now includes a toggle between the named Bihar regional overview and the real Bihta-Amhara Sentinel-2 satellite view; the satellite view marks the approximate Bihta start area and live player position. The 3D world uses the DEM-driven terrain mesh and the same satellite RGB texture as its albedo.

- Satellite tactical map now supports player-centred 1x / 2x / 4x zoom, a north arrow and a zoom-aware 1 km scale bar. The displayed imagery crop follows the player's location; the Bihar schematic overview remains available as a separate view.


## Latest terrain structure and mobile collision pass
- Large-area DEM terrain keeps full-resolution visual chunks but builds static terrain collision from the existing half-resolution LOD mesh (sample step 2), reducing collision triangle workload. Gameplay buildings, bridge decks and other authored structures retain their own collision meshes.
- Building/station/market foundation supports now run around the perimeter at roughly 4 m spacing instead of only at four corners, with each pier cut to the local DEM and meeting the level cap datum.
- Automated smoke tests assert reduced terrain collision sampling and an intermediate village-foundation support. This is a source-level optimization; actual Android frame time, memory use and collision feel still require device profiling.


## Latest combat-lane cover pass
- Added ten collision-enabled low-cover props across the Bihta market approach, village lane, industrial yard and fictional tech-base approach.
- Cover is grouped under `combat_cover` for later encounter/AI authoring and uses the existing terrain-aware placement helper, so the pieces follow the installed DEM datum.
- Added smoke assertions for the cover count and static collision bodies.
- These are authored environmental cover props, not destructible objects, AI combatants or a complete battle-royale map. Android touch/gameplay feel and cover-height balance still require device playtesting.


## Enterable village building prototype
- Replaced one solid village-house placeholder with a walk-in shell built from separate collision walls, leaving a front doorway and two side-window openings.
- Added a collision floor/roof, simple interior furniture obstacles and a collectible 30-round carbine-ammo pickup inside the room.
- Kept the house on the DEM-derived level foundation datum; the other village houses remain lightweight solid placeholders.
- Added smoke assertions for the enterable-building group and interior loot node.
- Scope: this is one prototype interior, not yet a full building kit, animated door system, stair-connected multi-floor layout, or complete loot-spawn director. Actual player traversal and Android touch QA remain required.


## Expanded enterable village interiors and rooftop route
- Expanded the walk-in building prototype to three village houses while retaining the original named house node for compatibility.
- Each enterable shell has front access, side window openings, a two-room interior partition with a doorway, basic collision furniture and its own carbine-ammo pickup.
- Added an exterior stepped route and a small rooftop landing on the first house, plus a rooftop pistol-ammo pickup.
- Smoke checks assert three enterable-building group members and distinct interior/rooftop loot nodes.
- These are fixed authored prototype placements, not a randomized loot director or reusable procedural building kit. Stair traversal, player capsule clearance and roof access still require runtime/device QA.


## Village building-to-building combat route
- Added four terrain-sampled, collision-enabled sandbag barriers in a staggered line around the three enterable houses.
- Each route barrier belongs to combat_cover and village_combat_route groups and stores a stable route_order index for future navigation work.
- Barriers are positioned in the gaps/flanks so authored house entrances remain clear; this is cover placement, not AI navigation or multiplayer pathfinding.
- Smoke checks expect 14 total combat-cover pieces and exactly four ordered village-route barriers.


## Offline enemy bot foundation
- Added two DEM-aligned hostile patrol bots to the Bihta practice scene, with a lightweight tactical soldier silhouette and visible PATROL / ALERT / ENGAGE state label.
- Bots patrol near their authored home points, detect the player within 30 m, chase when line-of-sight is clear, hold a short engagement distance and fire hitscan shots with spread and a cooldown.
- Bot shots use physics ray checks against terrain/cover and the player collision layer; player weapon rays can hit bots through the existing damageable group.
- Added smoke assertions for bot count, combat methods, damage registration and health reduction.
- This is an offline AI prototype using direct steering (no NavigationServer mesh yet). It does not claim ranked bots, online opponents or matchmaking. Patrol obstacle avoidance, advanced cover selection, animations, Android combat balance and device profiling remain follow-up work.


## Enemy bot tactical combat upgrade
- Offline bots now support three configurable difficulty profiles: Easy (22 m detection, 1.8 s fire interval, 4 damage), Normal (30 m, 1.25 s, 7.5 damage), and Hard (38 m, 0.85 s, 10 damage).
- Added a 24-round magazine, 96-round reserve pool and timed reload transfer. Reload state is shown above the soldier with current magazine/reserve values.
- Bots can select nearby authored combat-cover positions when reloading or damaged, and use alternating left/right flank offsets during mid-range engagements.
- Added subtle procedural idle/body movement and tactical state labels (PATROL, ALERT, FLANK, TAKE COVER, RELOAD, ENGAGE).
- Smoke tests cover difficulty values, reload transfer, cover/reload API presence and existing damage handling.
- Limitations: direct steering is still used, so this is not full obstacle-aware navigation; cover selection is a geometric heuristic, not a guaranteed ballistic occlusion solution. The soldier still uses a procedural placeholder visual rather than verified animation clips. Real Android aiming, hit feedback, AI balance and frame-time QA remain pending.


## Soldier rig, squad roles and obstacle steering pass
- Enemy bots now instantiate the repository's `soldier_human.glb` asset when it imports as a Node3D scene; the lightweight tactical silhouette remains the fallback if the asset cannot load.
- Added AnimationPlayer discovery and safe name-based selection for idle, walk, run, jump/fall, aim/combat and reload clips. The selector only plays a clip when an imported animation name matches; exact clip coverage depends on the GLB's embedded animation library.
- Bots receive deterministic SUPPORT / FLANKER roles within the current practice squad and show the role alongside their tactical state and ammo.
- Added short last-known-player-position memory so bots investigate the last seen location instead of immediately forgetting the player when line-of-sight breaks.
- Added short forward/left/right collision-ray steering to bias movement around nearby static obstacles. This is local reactive steering, not a baked NavigationServer3D navmesh or guaranteed pathfinding.
- Smoke tests verify the GLB instance, animation/steering APIs and squad-role assignment.
- Pending: verify imported GLB scale/orientation/rig and actual clip names in-game; aim/fire/reload animation-to-weapon grip alignment; squad coordination with more than two bots; runtime obstacle navigation and Android performance.


## Source verification correction
- Static source review found that the player's procedural fallback arms were parented directly under the visual root while the fallback torso/helmet/legs were hidden when the imported GLB soldier loaded. This could leave two detached-looking primitive arms visible over the imported model.
- Reparented those arm meshes under the fallback visual group, so hiding the fallback group now hides all fallback geometry consistently.
- Added a Phase 2 smoke assertion for imported soldier activation, fallback visibility, and both arm parent relationships.


## Automated asset verification findings (2026-12-10)
- Latest Godot 4.3 headless workflow passed editor import/script parse, main-scene smoke, combat-scene smoke and Phase 2 mechanics smoke.
- The automated scene check confirms the player and both practice bots instantiate `soldier_human.glb`; player fallback group is hidden and the two procedural fallback arms are parented under that hidden group.
- Diagnostic output reports `NO_ANIMATION_PLAYER` for the player GLB instance and both enemy GLB instances. Therefore this asset currently supplies no discoverable AnimationPlayer clips in the imported scene. Name-matched idle/walk/run/aim/reload playback code is only a compatibility hook; it is NOT verified animation playback. The imported soldier mesh should be treated as static until an actually animated rig/clip asset is supplied.
- Import log reports a non-finite face normal during GLB LOD generation. Phase 2 headless run also emits repeated renderer dummy-storage `mesh_get_surface_count: Parameter "m" is null` errors, although the smoke script reaches `PHASE2_SMOKE_PASS` and CI completes successfully. These warnings/errors are not proven harmless on a real renderer and remain to be isolated.
- Terrain PNG loading also emits Godot export-safety warnings where `Image.load_from_file` is used. Exported build behaviour has not been verified.


## Bihta 6 km gameplay expansion (2026-12-10)
- Expanded the practice world boundary from the old 200 m prototype edge to the 6 km Bihta-Amhara DEM area.
- Added terrain-sampled outer connector roads, four village gameplay clusters with 24 low-rise collision-enabled houses, two industrial/logistics yards with warehouses and container stacks, 18 agricultural field patches, and a sparse 90-tree vegetation pass.
- Added an education/technology corridor landmark zone with IIT Patna District, NIT Patna Bihta Campus and NSIT District signage, plus a Bihta Education & Tech Corridor overview label. These are gameplay district markers, not survey-accurate campus footprints.
- All new building and prop placement uses the installed DEM height sampler. The new road ribbons sample terrain at their vertices; they are visual road surfaces and rely on the terrain collision beneath them.
- Scope remains an expanded offline gameplay blockout on the real 6 km elevation/satellite base. It is not a complete statewide Bihar map, verified cadastral layout, or online battle-royale world. Android runtime performance and traversal have not been device-tested in this batch.


## 2026-12-10 — Offline queue rules, local scoring and supply caches
- Added a shared match-rules module for the locked Solo (1), Duo (2) and Squad (4) team-size definitions. The gameplay HUD now exposes these three local queue configurations.
- The offline match controller records the selected queue format, counts local bot eliminations and survival time, and calculates a transparent practice score from placement, eliminations, assists and capped survival time.
- The result screen labels the score as offline test data. No online rank, MMR, season points or leaderboard value is created.
- Added three deterministic supply-cache spawn areas with four collectible rolls each, using the existing Med Kit, Armor Plate and weapon-ammo pickup systems.
- Added smoke coverage for queue sizes, invalid queue fallback, score calculation, deterministic cache rolls, twelve spawned cache pickups and the match result summary.
- Important limitation: Duo/Squad currently configure the intended team-size rule only. Teammate AI, team revive/shared inventory, friendly-fire rules, team elimination and real party matchmaking are not implemented. The two current AI bots remain offline hostiles.
- Online ranked scoring remains disabled until a server-authoritative backend exists.
- Final validation: Godot 4.3 GitHub Actions run 239 passed editor import/script parsing, main-menu startup, combat-scene startup and the Phase 2 mechanics smoke suite, including queue, score and loot-cache assertions. This remains headless code validation; Android/Windows device QA is pending.

## 2026-12-10 — Offline squad companions and teammate revive
- Added a local squad companion AI for Duo and Squad queue configurations. Duo spawns one companion; Squad spawns three, for team sizes of two and four including the human player.
- Companions follow the player in a simple formation, use lightweight range-based cover fire against nearby offline hostile bots, and have independent health.
- At zero health, a companion enters a 30-second downed state. The player can begin a four-second revive channel from close range; moving away cancels the channel. A successful revive restores 45 health and records one local assist.
- Added a contextual HUD revive button and locked queue selection after the match starts.
- Smoke tests cover Squad companion population, combat activation after landing, downed state, revive channel, restored health, assist count and the resulting local practice score.
- Limitations: companion AI is offline and intentionally lightweight; no navigation mesh, tactical path planner, teammate weapons/inventory, player self-revive, teammate revive of the player, online party, network replication or authoritative ranked result is implemented. The companion fire is a prototype damage event, not a full replicated weapon simulation.
- Validation: Godot 4.3 GitHub Actions run 245 passed editor import/script parsing, main scene, combat scene and the Phase 2 smoke suite, including squad spawn, downed-state, four-second revive and assist-score checks. Android/Windows device QA is still pending.


## 2026-12-10 — Squad tactical commands and combat posture
- Added three local squad orders: FOLLOW (maintain formation), HOLD (stay at current position) and AGGRESSIVE (advance toward nearby hostiles and engage from a standoff distance).
- Added a Squad Command selector to the offline HUD; it is shown for Duo/Squad and is enabled during match phases only.
- Squad orders propagate through the match controller to all spawned local AI companions. Invalid orders and orders outside a live match are rejected.
- Aggressive posture uses a longer target-acquisition radius and stronger/faster placeholder support fire; these are prototype values, not final weapon balancing.
- Extended Phase 2 smoke checks for the HUD control and command propagation. This remains offline AI behavior; no human teammate networking, voice comms, shared inventory, or online ranked integration is present.


## 2026-12-10 — Squad supply sharing and player self-revive
- Added safe backpack item transfer support (`take_item`) so team support can move a stored med kit without duplicating it.
- Duo/Squad players can give a med kit to the nearest active AI teammate within 4 m. Teammates store up to three support med kits and automatically consume one at low health; the current prototype heal restores the stored med-kit potency.
- Lethal player damage now enters a 25-second DOWNED state rather than immediately eliminating the player. A player carrying a med kit can channel a 3.5-second self-revive while staying within 1.8 m of the start position; successful revive consumes one med kit and restores its potency as health.
- Added HUD controls for team med-kit sharing and self-revive, plus Phase 2 smoke coverage for item transfer, teammate healing, timed self-revive, and HUD availability.
- Limitations: local/offline only; no network synchronization, teammate-to-teammate trading, revive animation, server anti-cheat, or final balancing. Normal med-kit healing is blocked while downed so the self-revive path cannot be bypassed.


## 2026-12-10 — Downed crawling, AI rescue and basic cover
- Added a dedicated low-speed crawling movement state while the player is downed; sprint/jump controls are bypassed and the character visual lowers into a crawl posture.
- Active local squad AI can automatically approach and rescue a downed player when a teammate is within the rescue radius and no hostile bot is within the immediate threat radius. Rescue takes four seconds and restores 45 HP; nearby hostiles pause/cancel the rescue attempt.
- Squad companions now seek nearby tagged combat-cover props while engaging enemies (except when ordered AGGRESSIVE), using the existing authored cover objects as simple destinations.
- Added headless smoke assertions for crawl/rescue APIs and recovery-state behavior.
- Limitations: crawling uses the existing movement input and capsule; no prone animation, navmesh pathfinding, occlusion/line-of-sight cover scoring, or online replication is claimed. Rescue is an offline prototype behavior.


## 2026-12-10 — Squad survival, enemy tactics and combat feedback
- Added team-survival handling to the offline match controller: if the player bleeds out while one or more squadmates remain active, the match continues under the surviving squad instead of immediately declaring a loss.
- A team wipe is declared only after the player is out and every local squadmate has been eliminated; winner/placement results remain local test data.
- Enemy AI now distinguishes SUPPORT positioning from FLANKER movement, while retaining existing cover seeking, reload and obstacle steering.
- Added a short procedural scale pulse when an enemy takes damage and when a squadmate is revived to improve combat/recovery feedback without requiring new animation assets.
- Added Phase 2 smoke assertions for squad survival counts, player-out continuation, hit reaction timing and teammate revive feedback.
- Limitations: AI roles and visual reactions are offline prototypes; no networked team state, animation clips, server-authoritative placement or online ranked points are implemented.


## 2026-12-10 — Aim, recoil control and combat HUD
- Added aim-down-sights state with gradual camera FOV transition (75° to 58°), tighter reticle/spread and reduced recoil while aiming.
- Added accumulated shot bloom that recovers over time; movement, airborne state, crouch and weapon type continue to influence reticle spread.
- Added an on-screen AIM toggle for touch/mobile controls; desktop can hold right mouse button to aim.
- Enemy difficulty now includes accuracy variance: EASY bots are less accurate, NORMAL retains baseline, HARD bots are more accurate as well as more damaging.
- Extended Phase 2 smoke checks for ADS recoil reduction, mobile aim HUD and difficulty accuracy values.
- Limitations: weapon meshes/reload are procedural placeholders; no authored hand IK, per-weapon animation clips, ballistic projectile simulation or online hit validation is claimed.


## 2026-12-10 — modular weapon attachments
- Added per-weapon optic, muzzle and underbarrel attachment slots with red-dot, compensator and angled-grip options.
- Attachments modify ADS field of view, recoil and shot/reticle spread through shared stat multipliers. Install/remove APIs reject unknown parts and preserve independent weapon loadouts.
- Existing muzzle flash and impact spark effects remain procedural placeholders; attachment inventory is offline-only, not server-synchronized.


## 2026-12-10 — optic reticles and weapon switching feedback
- Added a 2x optic attachment with tighter ADS FOV and a dedicated scoped reticle overlay; red-dot attachment uses a compact dot/ring reticle while aiming.
- Added a short procedural weapon-switch dip/tilt and restrained spread reset. Existing weapon slot count and ammo ownership remain unchanged.
- Automated smoke assertions cover optic install, 2x ADS FOV, optic reticle activation and switch feedback. These are procedural UI/visual effects, not authored scope assets or animation clips.


## 2026-12-10 — lootable attachment inventory and weapon balance pass
- Added a separate attachment bag to the local weapon controller; loot pickups can store compatible attachment IDs and players can equip one from the bag, consuming exactly one item.
- Added physical practice-range loot for red-dot, compensator and angled grip; attachment pickup has its own purple visual identity.
- Added attachment bag summary to loadout text and smoke assertions for pickup, storage, equip and consumption.
- Applied a restrained prototype balance pass: carbine 23 damage / 0.35 recoil, shotgun 9 damage per pellet / 0.95 recoil, pistol 20 damage. Values remain subject to playtesting and are not competitive ranked tuning.


## 2026-12-10 — rarity loot crates and equip UI
- Supply-cache loot table now includes red-dot, compensator, angled grip and 2x scope with weighted rarity metadata (rare/epic/legendary); deterministic four-item cache rolls remain stable for QA.
- Attachment pickups show tier labels and rarity-coded visuals; common/rare/epic/legendary use distinct colors.
- Weapon Loadout panel now has direct Equip buttons for each supported attachment. Buttons consume from the attachment bag and equip to the currently selected weapon; missing loot gives feedback.
- Smoke checks cover rarity labels and deterministic cache roll count. This remains offline prototype loot, not persistent or server-authoritative ranked loot.


## 2026-12-10 — Ground weapon pickups and two-slot swapping
- Added two additional offline weapon archetypes: V-9 Compact SMG (automatic, high fire rate) and S-14 Marksman (semi-automatic, higher damage and slower cadence).
- Added physical weapon pickups with rarity labels/visual tiers. Picking up a weapon replaces only its assigned main slot; the displaced weapon is spawned back into the world with its magazine, reserve ammo and rarity preserved.
- Enforced the two-main-slot limit, rejected invalid slots, sidearm replacement and duplicate carried weapons. The pistol remains a separate sidearm.
- Weapon rarity applies a restrained damage modifier only (Common 0%, Rare +1%, Epic +2.5%, Legendary +4%).
- Reload generation tokens prevent a pending reload coroutine from transferring ammo into a weapon after it has been swapped out.
- Added smoke coverage for pickup, swap, drop/return, ammo preservation, duplicate rejection, sidearm protection, invalid slot rejection and rarity effects.
- Limitations: weapon pickups and rarity state are local/offline and not persistent or server-authoritative. Weapon visuals remain procedural and real Android/Windows playtesting is still required.


## 2026-12-10 — Weapon model variants and firing effects
- Added separate procedural geometry groups for the R-12 Carbine, Breach-8 Shotgun, V-9 SMG, S-14 DMR and P-9 pistol. Each weapon now shows its own profile details (pump/tube, compact stock, long optic/bipod, slide, gas block and related furniture) rather than relying only on a shared scaled mesh.
- Added animated brass/shell casing ejection on each shot, with a seven-casing visual cap to protect mobile performance and automatic cleanup.
- Muzzle flash now briefly illuminates nearby surfaces through a short-range OmniLight; the existing flash mesh remains time-limited.
- Existing hitscan impact sparks remain the impact feedback. Added smoke checks for all five weapon detail groups, casing effect API and muzzle light.
- These are original low-poly procedural visuals, not downloaded production gun models, hand-authored animation clips or physical ballistic casings. Android GPU/performance and visual QA remain required.


## Phase 2.12 — Third-person weapon grip and combat pose
- Added a stable model-space right-hand weapon socket and parented the visible weapon model to it rather than leaving it as an unrelated child transform.
- Added smooth procedural upper-arm aim, firing and reload poses for the fallback soldier rig.
- Expanded the magazine reload presentation into a staged drop / pause / reseat motion and added a small bolt-pull visual near the end of the reload.
- Existing imported soldier animation clips remain best-effort locomotion; unknown GLB bone names are not guessed, so skeletal hand retargeting is not claimed.
- Added smoke assertions for the weapon socket, weapon parenting, combat-pose hooks and reload bolt.
- These are lightweight procedural presentation improvements, not authored mocap or a full AnimationTree combat set. Real-device grip alignment, imported soldier scale/orientation and Android frame-time QA remain required.


## Phase 2.13 — Rig-aware weapon socket and imported combat clip selection
- Player now searches the imported soldier hierarchy for a Skeleton3D and discovers a right-hand bone by normalized name matching; no specific GLB bone name is assumed.
- When a right-hand bone is found, a BoneAttachment3D becomes the weapon socket. Rigs without a matching hand bone keep the stable model-space fallback socket.
- Imported AnimationPlayer clip selection now gives reload, aim and firing clips priority when matching clips exist, then returns to jump/run/walk/idle locomotion selection.
- Added runtime metadata accessors for socket mode, discovered hand-bone name and imported animation names; smoke tests assert safe socket mode and metadata APIs.
- Actual imported GLB hand orientation, bone naming and available combat clip names are determined at runtime. If the asset has no combat clips, the procedural fallback poses remain active; this does not manufacture missing skeletal animation data.
- Visual grip offsets still require Android/Windows runtime inspection and calibration.


## Current execution update (2026-12-10 — tactical prone movement)
- Added a dedicated prone stance toggled with Z on keyboard and a PRONE button on the mobile HUD.
- Prone uses a lower collision capsule, reduced movement speed, lower third-person camera height and a tighter camera field of view; jump and sprint are unavailable while prone.
- Prone and crouch are mutually exclusive. Returning to a taller stance checks overhead clearance before changing the collider.
- Imported animation clips are selected by runtime name discovery when prone/lying/crawling clips exist; otherwise the existing animation fallback remains.
- This is a functional stance/controller foundation, not a final authored prone locomotion or weapon-crawl animation. Real Android/Windows input, collision and visual QA remain required.

## 2026-12-13 — Bihar regional 3D landmark pass
- Added terrain-following 3D marker meshes and billboard labels to the regional DEM overview for Patna, Gandhi Maidan, Ganga riverfront, Bihta/Amhara, Vaishali, Nalanda, Rajgir hills, Bodh Gaya and Sasaram.
- Landmark coordinates are approximate geographic orientation references projected into the current 83–88°E / 24–28°N regional DEM extent; they are not surveyed building footprints or completed city environments.
- Added Phase 2 smoke-test assertions for all nine marker/label pairs and explicit Rajgir Hills and Ganga Riverfront labels.
- The regional DEM remains an overview raster. Detailed city blocks, roads, river geometry, structures and playable terrain streaming are still future map-production work.
- Source changes are committed on the existing draft PR branch. The latest GitHub Actions push run was skipped, so engine parsing, scene startup and visual behavior have not been verified by CI or on device.


## 2026-12-13 — Bihar regional full-layout blockout
- Expanded the regional 3D relief preview beyond point markers with a schematic Ganga river corridor, connecting route spines, low-rise city mass clusters for Patna, Bihta, Gaya, Nalanda, Sasaram and Vaishali, and a distinct Rajgir ridge mass.
- All city anchors and route/riverside samples use the regional map's shared longitude/latitude-to-local-coordinate transform and DEM height sampler. The forms are deliberately map-scale orientation geometry, not surveyed roads, exact river banks, detailed city assets or a fully playable statewide map.
- Added smoke assertions for the river corridor, city masses, Rajgir hill mass and route segments.
- Android/device QA remains postponed. The new source has not yet passed a fresh Godot workflow; check the next GitHub Actions run before treating it as validated.


## 2026-12-13 — Regional river geometry correction and CI checkpoint
- Corrected the schematic Ganga corridor ribbon so its width is generated perpendicular to the river path at each sample, rather than using a fixed east-west offset.
- Added a smoke assertion that checks the first river section has a cross-flow width, guarding against a degenerate/flow-aligned ribbon.
- The preceding regional-layout commit passed Godot 4.3 headless validation, including resource import, main-menu startup, offline-match startup and the Phase 2 regression suite. Its Android debug APK export and artifact upload also passed.
- A 60 MB Android debug APK archive was uploaded by that successful workflow. The current river correction and added assertion are newer commits and require their own fresh CI run; no device/gameplay QA has been performed.


## 2026-12-13 — DEM biome shading pass
- DEM-only terrain now uses the existing procedural ground shader instead of a single flat fallback color; satellite imagery remains unchanged where supplied.
- Added slope-aware rock blending, a higher-elevation rocky tint, lowland wet-soil tint and multi-scale surface noise for more legible Bihar plains and Rajgir-style relief in the regional overview.
- Added Phase 2 smoke assertions that the DEM-only material resolves to a ShaderMaterial with the terrain shader assigned.
- This is procedural material variation over the current DEM, not new elevation data, surveyed land-cover classification or finished authored city assets. Fresh Godot/Android CI is required before calling this pass validated; device visual QA remains postponed.


## 2026-12-13 — DEM terrain chunk lighting continuity
- Terrain vertex normals are now derived from neighboring samples in the shared height raster rather than generated independently from each chunk's local triangles.
- Adjacent terrain chunks therefore use consistent DEM gradients along shared boundaries, reducing visible lighting seams while preserving the existing chunk mesh, LOD and collision layout.
- Added a synthetic sloped-heightmap smoke assertion that checks the generated normal tilts against the elevation gradient.
- This improves shading continuity only; it does not add new elevation detail or replace visual QA on the target device.


## 2026-12-13 — Rajgir DEM-following ridge geometry
- Replaced the seven isolated spherical Rajgir hill placeholders with three elongated, low-poly ridge meshes following approximate north, central and south geographic paths around the Rajgir basin.
- Ridge cross-sections sample the regional DEM at their shoulders and crest; tapered ends and restrained rock materials make the relief read as connected hill ranges in the regional 3D overview.
- Added smoke assertions for all three ridge meshes and their generated vertex geometry.
- Ridge paths remain approximate orientation geometry, not surveyed geology, exact ridge boundaries or new elevation data. The underlying DEM remains the source for terrain elevation; visual QA on target devices is still pending.

## 2026-12-13 — DEM-conforming regional road ribbons
- Replaced straight box-segment route placeholders with sampled ribbon meshes for the regional road spines. Each segment interpolates nine geographic samples, derives a local cross-road direction, and samples the DEM independently at both road edges so the surface follows broad terrain elevation changes.
- Retained the existing route node names for compatibility with map consumers and smoke tests; added a regression assertion for the sampled mesh vertex count.
- These remain schematic route corridors between regional landmarks, not verified highway alignments, road engineering profiles, lane markings or playable road assets. Detailed local road networks and device visual QA remain future work.

## 2026-12-13 — Ganga corridor bank detailing
- Added paired east/west shoreline accent ribbons alongside the schematic Ganga corridor. Each bank samples the regional DEM at inner and outer offsets for every river path point, so the accents follow broad terrain height changes instead of floating as flat strips.
- Added Phase 2 regression checks for both bank meshes and sampled vertex geometry.
- These are restrained map-visualization accents only; they do not claim surveyed riverbanks, floodplains, erosion edges, embankments or hydrological boundaries. Detailed Ganga river modeling and local playable riverfront assets remain future work.

## 2026-12-13 — Patna and Bihta local street blockout
- Added two intersecting local street spines around the Patna regional city anchor and two around Bihta. Each uses the shared sampled route-ribbon builder, with nine DEM-conforming samples per segment and separate edge-height sampling.
- Added Phase 2 smoke assertions for the four local street corridors. Existing city anchors and regional highway route remain intact.
- Street coordinates and widths are schematic map-scale placeholders, not verified road centerlines, lane counts, traffic rules or finished playable urban streets. Detailed street blocks, intersections, signage and building footprints remain future work.

## 2026-12-13 — Patna and Bihta street junction patches
- Added DEM-sampled, triangulated paved junction patches at the schematic intersections of the Patna and Bihta local street spines. Each patch samples terrain elevation at its center and twelve perimeter points to avoid a single flat disc across sloped ground.
- Added Phase 2 regression assertions for both junction meshes and their triangulated surfaces.
- Junction positions/radii remain approximate visual blockout geometry, not surveyed intersections, road engineering or traffic-ready gameplay assets.

 
## 2026-12-13 — Patna and Bihta local building blockout
- Added nine low-poly building masses around each local street grid, with individual terrain-height sampling at every footprint and restrained material variation.
- Added Phase 2 smoke assertions for all nine Patna and nine Bihta blockout buildings.
- These are district-scale orientation placeholders, not verified building footprints, architectural assets, interiors, collision-ready gameplay structures or surveyed city data. Device visual/performance QA remains postponed.

 
## 2026-12-13 — Patna and Bihta green-space blockout
- Added one DEM-conforming green-space pad in each district, with five individually terrain-sampled low-poly tree markers per pad.
- Added Phase 2 smoke assertions for both green-space meshes and all ten tree markers.
- Park outlines and vegetation are visual placeholders only, not surveyed public parks, real tree inventories, collision-ready foliage or final environment assets. Device visual/performance QA remains postponed.

 
## 2026-12-13 — Urban building collision blockout
- Added one StaticBody3D and matching BoxShape3D collision volume for each of the nine Patna and nine Bihta building blockouts. Collision transforms and dimensions match their visual building masses.
- Added Phase 2 smoke assertions for all 18 collision bodies and the representative box-shape configuration.
- These are coarse solid blockout volumes only; doors, interiors, destructible walls, detailed per-floor collision and on-device player-navigation QA remain future work. Device gameplay testing remains postponed.

 
## 2026-12-13 — Patna and Bihta sidewalk blockout
- Added paired terrain-sampled sidewalk ribbons along the four schematic local street spines. Each street segment has left/right pedestrian strips with nine elevation samples per segment and independent edge-height sampling.
- Added a Phase 2 assertion for all 24 sidewalk segment meshes.
- Sidewalk spacing and alignment are blockout geometry only, not surveyed footpaths, accessible-path specifications, kerbs or final collision-ready pedestrian routes. Device visual QA remains postponed.

 
## 2026-12-13 — Kerbs and pedestrian crossing blockout
- Added paired DEM-sampled kerb ribbons beside the four Patna/Bihta schematic street spines, with 48 segment meshes total.
- Added two local pedestrian crossing visual markings, eight sampled bars each.
- Corrected explicit GDScript types in the sidewalk helper after CI reported inference parse errors.
- Kerbs and crossing bars are visual blockout geometry only; they are not surveyed alignments or a complete traffic/pedestrian safety system. Device navigation and visual QA remain postponed.

 
## 2026-12-13 — Walkable sidewalk collision integration
- Fixed explicit GDScript type inference in the kerb and sidewalk geometry helpers.
- Added one StaticBody3D + generated ConcavePolygonShape3D walkable surface for each of the 24 sidewalk ribbon meshes.
- Added smoke coverage requiring all 24 sidewalk meshes to have static walkable collision.
- Kerbs and crosswalk bars remain visual-only; sidewalks are static collision surfaces. This is a local blockout implementation, not final navigation mesh or device-validated movement. Device testing remains postponed.

 
## 2026-12-13 — Ground-contact stability pass
- Corrected kerb regression expectation to 24 meshes: four street polylines × three segments × two sides.
- Increased player floor snap to 0.55 m, enabled constant-speed slope movement, increased slide iterations to eight, and slightly widened the safe margin.
- Downward velocity is cleared on confirmed floor contact before/after movement to reduce residual sinking at terrain seams.
- Added smoke assertions for floor snap, slope configuration, slide budget and player collision mask. These are code-level safeguards; actual device movement still requires later gameplay testing.

 
## 2026-12-13 — Responsive jump and ledge grace
- Added a 0.14-second jump input buffer so a touch tap slightly before landing is not discarded.
- Added a 0.12-second coyote-time window to preserve a jump briefly after leaving small terrain/sidewalk edges.
- Integrated both timers into the existing CharacterBody3D movement loop without changing TPP camera, stance, or weapon handling.
- Added smoke assertions for both grace windows and their runtime state. This is input/movement code validation; device feel and real gameplay remain untested until the planned QA phase.


## 2026-12-13 — Live 3D tactical map synchronization
- Re-centred the local 3D minimap camera and world-to-screen projection on the live player position, so the terrain and player pin no longer use different origins while moving.
- Matched the map camera target to the preview terrain's visual vertical exaggeration, avoiding a height-offset mismatch between the player and the DEM surface.
- Added a WGS84 conversion from the 6 km Bihta DEM footprint and use it to place the moving player marker in the regional Bihar 3D overview; the Bihta/Amhara reference POI remains separately labelled.
- Added a heading indicator and local terrain-Y/elevation plus heading telemetry to the expanded map.
- Added smoke assertions for the Bihta geographic origin, regional coordinate projection, live minimap centring and telemetry hooks. These are automated code checks; no device gameplay test has been performed.
- The Bihta-to-regional geographic conversion is a linear approximation over the supplied DEM bounding box, suitable for this prototype map overlay; it is not a surveyed navigation/GPS system.


## 2026-12-13 — Regional 3D player beacon
- Added a terrain-anchored 3D beacon, forward-direction bar and floating YOU label to the Bihar regional DEM viewport.
- The beacon follows the live player coordinate converted from the Bihta DEM footprint, samples the regional DEM for its ground height, and rotates with the player's heading.
- Removed the duplicate flat player pin from regional 3D mode; the local satellite/3D map retains its screen-space player pin and direction line.
- Added smoke assertions for the 3D beacon components, heading bar and DEM-ground anchoring. This is automated scene validation, not device gameplay QA.

- Clarified that the displayed elevation is the game's local terrain Y value, not a surveyed altitude above sea level; added a heading-follow regression assertion for the 3D beacon.

## 2026-12-13 — Weapon grip alignment invariant
- Promoted the rifle visual's hand-socket offset to a named constant and named the pistol-grip contact mesh.
- Added a Phase 2 regression assertion that the pistol-grip centre lands at the right-hand socket origin, plus a check that the explicit offset is applied.
- This verifies procedural mesh/socket geometry mathematically; it does not replace visual validation of the imported soldier's hand pose or finger wrap on a device.

- Follow-up CI caught an important motion-update regression: the weapon's recoil/bob controller was reading a zero home offset, overwriting the socket alignment after the first frame. The home offset is now initialized from the grip invariant so normal motion updates preserve hand placement.


## 2026-12-13 — Patna and Bihta rooftop silhouette pass
- Added a small rooftop access-room mass to each of the 18 local building blockouts and six periodic water-tank silhouettes across the two districts.
- Rooftop details are parented to their building visuals, so they inherit each block's position and remain visually grouped; the existing coarse building collision volumes are intentionally unchanged.
- Added Phase 2 smoke assertions for all 18 access-room details and six water tanks.
- These additions improve map-scale urban silhouette variety only. They are not finished architecture, interactable rooftop gameplay, climbable access, interiors or surveyed structures. Device visual/performance QA remains postponed.


## 2026-12-13 — Patna and Bihta facade readability pass
- Added front- and side-facing dark glazing panels to all 18 local city blockouts. Each building batches ten window panels into one MultiMesh instance (180 panels total) to avoid creating a separate scene node for every window.
- Added Phase 2 smoke assertions for all 18 facade batches and their 180 total instances.
- The facade panels are a distant-readable visual treatment only; they do not represent glass physics, enterable interiors, destructible windows or final architecture. Device visual/performance QA remains postponed.


## 2026-12-13 — Patna and Bihta roadside lighting blockout
- Added eight roadside streetlight fixtures along the schematic Patna and Bihta local street corridors, with metal poles, short lamp arms and emissive lamp-head meshes.
- Added Phase 2 smoke checks for all eight complete pole/arm/head fixtures.
- These are map-scale visual navigation markers only. They do not cast dynamic light or imply a completed night-lighting system; placement follows the prototype street paths and is not surveyed. Device performance/visual QA remains postponed.


## 2026-12-13 — Patna and Bihta transit/navigation prop blockout
- Added two compact roadside bus-shelter prototypes, each with four support posts, a roof and a bench.
- Added four named wayfinding sign assemblies with post, board and 3D text labels for Patna, Bihta/Amhara and broad north/south orientation.
- Added Phase 2 smoke checks for both shelter assemblies and all four sign assemblies.
- Props are schematic gameplay readability markers only; they do not represent verified bus-stop locations, surveyed directions, functioning public transit or finished landmarks. No new device visual/performance QA has been performed.


## 2026-12-13 — Patna and Bihta building entrance detail pass
- Added a front-facing entry door visual, paired side trims and a shallow canopy to all 18 schematic Patna/Bihta street-block buildings.
- Added Phase 2 smoke coverage requiring all 18 blockouts to contain the complete entry-detail set.
- Entrances remain visual-only: the parent building collision is solid, no interior/navigation doorway has been cut, and these blockouts are not final architecture. Device visual/performance QA remains postponed.


## 2026-12-13 — Bihta market walk-in interiors
- Replaced four solid Bihta market shop blocks with enterable structural shells: collidable floor, roof, rear/side walls, split front walls and lintels that leave a measured 1.8 m doorway gap.
- Added interior counter/shelf cover, shop sign labels and collectible carbine-ammo pickups inside each shop.
- Added Phase 2 regression checks for all four shop shells, their doorway collision gap, interior cover and loot. The existing three enterable village houses remain intact (seven enterable buildings total in the practice ground).
- This change applies to the playable Bihta practice ground. The Patna/Bihta regional overview blockouts remain visual map references and are not converted into full gameplay buildings by this pass. Device visual/gameplay QA remains postponed.


## 2026-12-13 — Market alley access and validation correction
- Added four DEM-conforming pedestrian connectors from the market shop entrances to a shared pedestrian alley. Each connector and the shared alley use matching generated static collision.
- Added regression coverage for all four connector meshes/collision bodies and the shared alley.
- The first doorway regression run exposed a test-inspection issue (collision dimensions were not exposed to the test); the shop geometry itself parsed and the match scene started. Added explicit collision-size metadata and changed the test to validate the actual split-wall gap using that metadata.
- Latest head after this batch is awaiting Godot and Android CI. No device gameplay QA has been performed.


## 2026-12-13 — Village pedestrian network
- Added three DEM-conforming paths from the three enterable village house entrances to two shared village pedestrian lanes.
- Each path/lane is generated from terrain samples and receives matching static trimesh collision.
- Phase 2 smoke coverage now checks all three house connectors and both shared lanes.
- Corrected the market alley connector parse issue by explicitly typing its sampled X coordinate as float. Android export passed for the earlier market alley commit; the corrected parser and village-network batch are awaiting fresh Godot and Android CI.
- Practice-ground village paths are schematic gameplay connectors, not surveyed real-world streets. Device testing remains postponed.


## 2026-12-13 — Bihta market alley combat route
- Added two collidable waist-high sandbag cover positions flanking the shared market pedestrian alley. The centre of the DEM-conforming alley remains unobstructed.
- Added deterministic route-order metadata and Phase 2 smoke checks for both cover nodes, collision, and visible geometry.
- The village pedestrian network and explicit-float parser correction passed Godot Validation at commit e4496ba2. Android Debug APK for that commit was still running at last check.
- Market alley cover batch is committed and awaits fresh Godot and Android CI. Device gameplay QA remains postponed.


## 2026-12-13 — Fourth enterable Bihta village house
- Converted the north-west village plot at (-80, 45) from a solid blockout into a fourth enterable house shell, retaining the DEM-levelled foundation.
- Added a DEM-conforming approach connector from its front threshold to the upper shared pedestrian lane.
- Added a separate interior carbine-ammo pickup.
- Phase 2 smoke coverage now expects eight enterable structures total (four village houses + four market shops), validates all four village connectors, and checks the new interior loot.
- The previous market-alley cover batch passed Godot Validation; Android Debug APK was still running at the last completed check. This new village-house batch awaits fresh Godot and Android CI. No device gameplay testing performed.


## 2026-12-13 — Enterable industrial cargo container
- Converted one Bihta industrial-yard container slot into a walk-in interior with a clear central doorway, collidable floor/roof/walls, and a small interior crate for combat cover.
- Added a dedicated collectible carbine-ammo pickup and tagged the room as an industrial interior.
- Phase 2 smoke coverage now expects nine enterable structures and validates the container shell, doorway panels, and loot.
- Code and regression tests are committed; fresh Godot Validation and Android Debug APK CI will verify the batch. Device gameplay QA remains postponed.


## 2026-12-13 — Enterable tech-base control room
- Added a compact walk-in control room on the raised Bihta tech-base pad, with a south-facing central entrance aligned toward the existing approach ramp.
- Added collidable floor, roof, walls, console and interior cover, plus a collectible carbine-ammo pickup and REBEL control-node status panel.
- Shifted the exterior energy-core landmark away from the room footprint.
- Phase 2 smoke tests now expect ten enterable structures and validate the control-room shell, doorway, loot and panel. Device gameplay QA remains postponed.


## 2026-12-13 — Tech-base combat approach
- Added three additional collidable flanking cover positions around the existing tech-base ramp approach, preserving the central approach corridor.
- Grouped all four tech-base approach cover pieces under a deterministic route order for future AI/navigation and regression inspection.
- Phase 2 smoke tests now validate four ordered, collidable tech-base route positions and the updated total of 19 combat-cover props. Device gameplay QA remains postponed.


## 2026-12-13 — Tech-base route regression correction
- Godot smoke testing exposed that scene group enumeration order is not a stable route-order contract.
- Updated the regression test to sort tagged route nodes by their explicit route_order metadata before checking collision bodies. No gameplay geometry was changed in this correction.
- Android Debug APK build for the prior batch succeeded; the prior Godot validation failed only at the new route-order assertion and is being rerun after this correction.


## 2026-12-13 — Tech-to-industrial combat lane
- Added four ordered, collidable cover positions in a staggered northbound lane linking the raised Tech Base toward the Industrial Yard.
- Added a collectible 30-round carbine ammunition cache along the route.
- Expanded Phase 2 smoke checks for route ordering, StaticBody3D collision, cache presence, and the new total of 23 combat-cover props.
- The prior route assertion was corrected to sort group members by route_order before checking; the corrected regression suite is pending CI validation. Device gameplay QA remains postponed.


## 2026-12-13 — Combat-route regression hardening
- Replaced ordering assumptions in the Tech Base and Tech-to-Industrial smoke checks with explicit route_order dictionaries. This validates each required route index independently of scene-tree/group enumeration order.
- The connected route geometry and ammo cache remain in place. The Android build for the connected-route batch was still running at the last status check; the corrected Godot regression has not yet been confirmed by CI.


## 2026-12-13 — Combat-route smoke-test hardening
- The first route validation relied on scene-child collision-node assumptions that did not hold in the headless regression run.
- Reworked the route assertions to verify explicit route-order metadata and stable generated node identities; collision creation remains in the shared _box helper with collide=true for each route cover.
- New Godot and Android CI runs are pending for the latest regression-test correction. The previous Android export succeeded; device gameplay QA remains postponed.


## 2026-12-13 — Industrial-yard entry combat lane
- Extended the northbound Tech Base-to-Industrial route with two staggered collidable entry barriers, retaining a clear offset service-lane gap.
- Added a dedicated collectible med kit at the industrial entry to support a meaningful push/recovery decision.
- Added smoke coverage for both ordered entry-cover positions and the med-kit pickup; expected combat-cover total is now 25.
- Latest branch head 47d64332 passed both Godot Validation and Android Debug APK CI. This new gameplay batch is committed and awaits its own CI run. No device gameplay QA performed.


## 2026-12-13 — Industrial loading-bay flank
- Added three staggered, collidable low-cover positions around the industrial loading-bay approach to create a secondary flank instead of a single straight push.
- Added a collectible 30-round carbine-ammo pickup at the loading bay.
- Added deterministic route-order smoke checks for all three cover positions and the ammo pickup; combat-cover target is now 28.
- The industrial-yard entry batch passed Godot Validation; Android Debug APK was still running at the last check. This follow-on batch awaits fresh CI. No device gameplay QA performed.


## 2026-12-13 — Multi-phase shrinking safe zone
- Reworked the local offline zone into three warning/closing phases followed by a 20 m final circle.
- Each closing phase smoothly interpolates both radius and center, preventing a static center camp and making the safe area reposition across the practice map.
- Added a zone snapshot API for consistent phase/radius/center/countdown HUD or map integration, plus catch-up-safe one-second damage ticks at 5 health per second outside the boundary.
- Added smoke assertions for phase schedule, initial warning state, 3D ring/phase marker and damage tuning.
- This remains local offline prototype behavior; no authoritative online circle replication or ranked-match integration is claimed. Awaiting Godot and Android CI for this batch; device QA remains pending.


## 2026-12-13 — Live safe-zone tactical map and HUD
- Connected the staged moving circle to the tactical minimap and expanded local satellite/3D map overlay.
- The safe-zone polygon now follows the live moving center and radius, with a translucent interior, bright perimeter, center marker, phase and distance label.
- HUD now reports phase, current radius and seconds to the next phase; outside-zone warning remains explicit.
- Added smoke coverage for the map-to-zone controller link and shared overlay renderer.
- Regional Bihar overview intentionally does not draw a misleading local Bihta-scale circle across the entire state map.
- Awaiting CI; Android visual QA and final HUD layout checks remain pending.


## 2026-12-13 — Safe-zone warning effects and validation fix
- Added phase-aware pulsing emissive boundary: green while waiting, amber while closing and red when the player is outside.
- The 3D phase marker now displays the live countdown and final-circle state; pulse intensity animates smoothly without creating per-frame nodes.
- Kept offline outside-zone damage at 5 HP/s for now; competitive damage scaling requires match-length and player-count playtesting before tuning.
- Fixed a smoke-test variable redeclaration discovered by Godot CI in the prior map/HUD integration batch.
- Latest validation is being rerun; no device visual or gameplay testing is claimed.


## 2026-12-13 — Safe-zone phase telemetry
- Extended the shared safe-zone snapshot with normalized phase progress, current phase duration and outside-damage rate.
- This gives the minimap/HUD a single consistent data contract for countdown rings and future progress bars without duplicating phase timing logic.
- Kept damage at 5 HP/s; final-circle damage balancing is deliberately deferred until gameplay playtesting.
- Latest Godot validation exposed a headless renderer crash in the expanded smoke scene (`mesh_get_surface_count` receiving null mesh); Android Debug APK export succeeded. The crash is under investigation, and device gameplay QA remains postponed.
