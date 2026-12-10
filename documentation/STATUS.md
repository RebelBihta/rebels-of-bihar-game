# Project status

## Phase 3.1 — Rigged soldier model integrated

- The licensed Infantry Soldier GLB is committed at `assets/characters/infantry_soldier.glb` on `feature/realistic-human-visuals`.
- GLB metadata verified: 17 humanoid joints, 13 mesh primitives, and `Idle`, `Walk`, `Run` animation clips.
- The player controller loads the rigged GLB when available and retains the procedural fallback for import/load failures.
- The controller discovers the imported AnimationPlayer and switches between Idle, Walk and Run based on movement.
- Smoke tests now validate the GLB resource, rig loading, animation discovery and all three imported clips.
- Attribution is recorded in `documentation/ASSET_CREDITS.md`; the asset is CC BY 4.0.

## Remaining before production-ready character release
- Calibrate a right-hand weapon socket and believable grip.
- Add/retarget aim, fire, reload, crouch, jump/fall and landing animations.
- Verify material import, LOD/texture budgets and Android frame pacing on a physical device.
- Run the Godot 4.3 GitHub Actions validation and inspect its result before merging to `main`.

The current integration is a real skinned human soldier with three animations, not a finished full-combat animation set. Do not claim photorealistic final quality until the remaining integration and device QA gates pass.

## Full-game development pass — active

- Dedicated branch: `feature/full-game-world-weapons-characters`.

- Map: added procedural Bihar-inspired floodplain fields, two rural compounds, a logistics depot, roadside checkpoint, cover lanes and location signage.

- Weapons: added five new profiles (SMG, assault rifle, DMR, precision rifle, LMG) alongside carbine, shotgun and pistol. Main-slot weapon pickups replace only the selected main slot; exactly two main slots plus pistol remain.

- Cosmetics: added five locally saved outfit colorway presets and an in-game outfit cycle button. These are tint presets, not separate wearable mesh parts.

- Loot: placed alternate weapon pickups across the expanded map.

- Automated smoke coverage now includes weapon catalogue, main-slot replacement, outfit switching and map expansion hooks.


## Still required for full production quality

- Distinct original Blender weapon meshes, PBR material/texture sets, optics/attachments, weapon hand socket, ADS/aim/fire/reload animations and weapon audio.

- Modular sculpted terrain, detailed buildings/interiors, bridges, roads, foliage, environmental props, optimized collision and LODs.

- Modular character customization with separate helmets, vests, backpacks, gloves, boots and skin parts; current presets only tint the rigged model.

- Complete loot tables, attachment inventory, drop/swap UI, match flow, plane/drop sequence, elimination/spectating and final winner screen.

- Original/licensed sound effects, ambience, footsteps, weapon audio, music and audio bus setup.

- Online Ranked Solo/Duo/Squad remains disabled until a genuinely free, secure, server-authoritative backend is proven. No fake opponents or matchmaking.


- Weapon attachments: red-dot / 4x optics, vertical grip, muzzle brake, suppressor and extended magazine; pickups apply per-weapon handling modifiers and ADS zoom.
- Ballistics: weapon-specific range falloff and headshot hit zones on stationary practice targets.
