# Development status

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
| Final Bihar map, final art, animations and audio | Not implemented |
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


## Phase 2.10 — Responsive combat reticle
- Replaced the static center cross with a four-prong reticle that expands with movement speed, airborne state, weapon spread and visual recoil; crouching tightens it slightly.
- Confirmed hits briefly show a brighter hit marker; no damage, weapon balance or hit detection rules were changed.
- Added headless smoke assertions for the spread calculation and HUD reticle attachment.
- Godot 4.3 GitHub Actions run 93 passed editor parsing, main-menu startup, combat-scene startup and Phase 2 mechanics smoke tests, including responsive reticle assertions.
- Android touch readability and device performance checks remain pending.


## Phase 2.11 — Android BGMI-style HUD and gyro controls
- Expanded the touch HUD with dedicated Aim, Fire, Jump, Crouch, Sprint, Reload, weapon-swap, two main-slot buttons and a separate pistol-sidearm button; all actions feed the existing InputMap/weapon system. Camera drag and gyro look are connected to the player camera through `look_delta`.
- Aim now tightens weapon spread and smoothly zooms the third-person camera; weapon damage and ammunition rules are unchanged.
- Added an on-device HUD editor: tap the top-left HUD strip to toggle edit mode, drag buttons/joystick to reposition, use the adjacent top-strip zones for size down/up and reset. Layout offsets and button sizes persist in `user://mobile_hud.cfg`.
- Added optional Android gyroscope camera input and a Gyroscope Aim toggle in Settings. Gyro defaults OFF and has a saved sensitivity setting.
- Added the `aim` input action while preserving PC keyboard/mouse controls and existing pause/settings flow.
- This is source implementation only. Godot parser/scene tests and physical Android touch, sensor, landscape-layout and FPS validation must pass before calling it device-tested; no APK has been built in this change.

- Added a dedicated PISTOL touch button mapped to the existing `weapon_pistol` action, completing direct touchscreen access to both main slots and the sidearm.


## Phase 2.12 — Automated Godot validation foundation
- Added `.github/workflows/godot-validation.yml`, triggered for pull requests targeting `main`, pushes to `main` and `feature/**`, and manual dispatch.
- CI installs Godot 4.3 and runs headless resource import/script parsing, main-menu startup, combat-scene startup and the existing Phase 2 regression smoke suite.
- CI is a source-validation gate only; it does not claim Android export, physical-device testing, or measured FPS results.
- Android performance work remains measurement-led: profile Low/Medium/High graphics on physical devices, check thermal stability and frame pacing, then tune foliage/prop counts, shadow distance, glow/fog and draw calls without reducing gameplay visibility.
- Latest CI workflow commit: `a9f54593b9b9019a2c83db6e67ceee0cff88046f`. Workflow run has not yet appeared in the Actions API at documentation time.


## Phase 2.13 — Android debug APK automation
- Verified the in-game touch HUD is instantiated by the gameplay scene and its `look_delta` signal is connected to `player.apply_look_pixels`; both touch-drag and optional gyro input reach the camera-look path.
- Verified the dedicated pistol, two main-slot and weapon-cycle actions are registered by `GameSettings` and consumed by the weapon system.
- Added a separate GitHub Actions Android debug-export workflow using the Godot 4.3 Android CI image and the existing `Android Debug` export preset. It is configured to upload the generated debug APK as a workflow artifact.
- Android debug APK export completed successfully in GitHub Actions run `48468123633` on commit `b42bec843be3ece29c5cecd2d30ba6e8a2280064`. The generated `build/android/RebelsOfBihar-debug.apk` was signed with the standard Android debug keystore; `apksigner verify` passed (v1, v2 and v3 signatures). The uploaded artifact is `RebelsOfBihar-Android-debug` (24,129,712 bytes; artifact ID `16363857611`; expires 2026-12-24). Download: [GitHub Actions artifact](https://github.com/RebelBihta/rebels-of-bihar-game/actions/runs/48468123633/artifacts/16363857611).
- Build/export success does not mean the game has been tested on a physical phone. Installation, Android touch/gyro/landscape QA, performance profiling, gameplay balancing and a separately configured release-signing key remain pending.
- The existing Godot validation workflow completed successfully on run `48467370823` (headless parsing, main-menu startup, combat-scene startup and Phase 2 regression tests).
