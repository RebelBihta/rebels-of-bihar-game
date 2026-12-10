# REBELS OF BIHAR — BATTLE ROYAL

**Phase 2 offline gameplay prototype** built with Godot 4.3 and GDScript. This is not yet a complete battle royale game.

## Run the project
1. Install the free Godot 4.3 Standard editor.
2. Open Godot and import this folder's `project.godot`.
3. Press F5 and open the offline practice range from the main menu.

## Controls

| Action | Keyboard / mouse | Phone |
|---|---|---|
| Move | WASD / arrows | Left-side virtual stick |
| Look | Mouse | Drag right side |
| Jump | Space | JUMP |
| Sprint | Hold Shift | SPRINT |
| Crouch | Hold C / Ctrl | CROUCH |
| Fire | Hold left mouse (carbine) | FIRE |
| Reload | R | RELOAD |
| Main weapon slot 1 | 1 | SWAP cycles loadout |
| Main weapon slot 2 | 2 | SWAP cycles loadout |
| Pistol sidearm | 3 | SWAP cycles loadout |
| Weapon loadout panel | Tab | WEAPON LOADOUT button |
| Backpack / use stored consumables | B | BACKPACK button, then USE MED KIT / USE ARMOR PLATE |
| Enter / exit vehicle | E | ENTER / EXIT VEHICLE button |
| Start drop test | F | START DROP button |
| Deploy parachute | G | DEPLOY CHUTE button |
| Drive | Hold W; S brakes/reverses; A/D steer | Push stick up/down/left/right |
| Pause | Esc | MENU |

Settings can force touch controls on PC for layout testing.

## Implemented in the current offline prototype
- Main menu, settings, pause menu and third-person movement/camera.
- Bihta-Amhara training map with installed Copernicus GLO-30 DEM and a 2048x2048 Sentinel-2 satellite albedo texture (6 km WGS84 AOI); NH-83 road, railway station, village, Bihta Market, canal bridge, industrial yard and test obstacles remain procedural gameplay blockout geometry.
- Exactly two main weapon slots (R-12 Carbine and Breach-8 Shotgun) plus one separate P-9 pistol sidearm.
- Magazine and reserve ammo, reload timing, hitscan firing, shotgun spread, recoil and weapon switching.
- Responsive four-prong combat reticle that widens with movement/recoil and briefly flashes on confirmed target hits.
- Weapon loadout panel showing the two main slots and pistol.
- Three stationary practice targets. These are not AI bots or online opponents.
- Player health and armor stats, a 12-slot local backpack for stored Med Kits and Armor Plates, and direct reserve-ammo pickups. Consumables are used from the backpack rather than auto-applied.
- Offline shrinking safe-zone boundary with outside-zone damage.
- One drivable vehicle prototype with hold-to-accelerate, brake/reverse, steering and enter/exit.

## Not implemented yet
- Expanded loot tables, item dropping, attachments and a full drag-and-drop inventory.
- AI bots, plane-based drop sequence, parachute animations/physics polish, multiple vehicle types and vehicle damage.
- Production-quality hand-sculpted/photogrammetric Bihar terrain, final Blender soldier/weapon/vehicle assets, advanced animations, bespoke PBR texture sets and final audio.
- Ranked matchmaking, seasons, leaderboards or online multiplayer/backend.

**Ranked-only is the locked future mode.** There is no online ranked mode yet; no fake players, bots, matchmaking or online ranks are presented.

## Validation
GitHub Actions runs Godot 4.3 headless editor parsing, main-menu startup, combat-scene startup and automated Phase 2 mechanics checks (weapons, stats, targets, vehicle and parachute) on source changes. Passing headless checks do not replace real Android touch, performance, physics and visual QA.

## Project structure
- `scripts/player` — third-person player
- `scripts/combat` — weapons, targets and player stats
- `scripts/inventory` — pickup prototype
- `scripts/battle_royale` — safe-zone prototype
- `scripts/vehicles` — vehicle prototype
- `scripts/tests` — automated gameplay smoke tests
- `scripts/ui` — menus, HUD and touch controls
- `scenes` — boot and gameplay scenes


## Graphics foundation (Phase 2.3)
- Quality-scaled environment lighting, filmic tone mapping, color grading, atmospheric fog, restrained glow and directional shadows.
- Procedural tree crowns now use multiple leaf clusters and branch shapes; the map adds quality-scaled grass tufts and rock dressing.
- Added road shoulder/edge markings, roadside reflectors, railway fastener details, village window/door trim, market storefront glazing/sign bands and industrial container seams.
- Added original tactical gear details to the player silhouette and exterior detailing to the practice SUV.
- Added procedural world-space grass/soil variation for the Bihta ground and a separate worn asphalt shader for NH-83; both are shader-only and need no downloaded textures.
- Added a detailed original weapon silhouette with rail, optic, magazine, foregrip, muzzle brake and a lightweight muzzle-flash effect.
- Smoke tests now check that both shaders and the weapon VFX resources load.
- Graphics are an original REBEL visual direction inspired by the realism target of modern mobile battle royale games. No BGMI assets, maps, UI or branding are copied.
- The current GL Compatibility renderer remains the Android-oriented baseline. Low/Medium/High quality scales visual density and shadow/AA settings.


## Graphics expansion (Phase 2.4)
- Procedural world-space terrain and worn-asphalt shaders; no downloaded textures required.
- Original weapon rail, optic, magazine, foregrip, muzzle brake and lightweight muzzle flash.
- Tech-base antenna mast, cross arms, beacon and control panel; industrial barrels and pallets; canal surface glints and guard details.
- Smoke tests verify shader resources and weapon VFX setup; GitHub Actions run 77 passed.


## Character / combat presentation update
- Soldier has low-cost procedural idle breathing and subtle helmet motion.
- Hitscan impacts now show a brief world-space spark/light effect.
- Vehicle wheel hubs rotate together with their tyres.
- Godot 4.3 CI run 82 passed the expanded Phase 2 smoke tests for these visual updates.


## Weapon handling presentation
- The first-person/over-shoulder weapon model now has movement-linked sway, visible recoil recovery and a procedural reload magazine movement.
- Weapon damage, fire rates, reload durations, ammo counts and the 2-main-plus-pistol loadout are unchanged.


## Vehicle handling presentation
- Front wheels visibly steer with input; the utility SUV body subtly leans during cornering and moves with speed.
- These are lightweight procedural visual effects. Vehicle handling physics and collision remain the existing offline prototype.


## Responsive camera
- Third-person camera FOV transitions smoothly for sprinting, crouching and parachute-drop movement.


## Combat HUD update
- Replaced the static crosshair with a responsive four-prong reticle: it opens with movement, airborne movement, weapon spread and recoil, and tightens slightly while crouched.
- Confirmed practice-target hits briefly trigger a brighter hit marker. The feature is visual feedback only; weapon balance and damage remain unchanged.


## Real Bihta terrain data (Phase 2.27)
- Source DEM: Copernicus DEM GLO-30 Public, processed to `assets/maps/bihar/bihta_dem.png` (257x257).
- Satellite base texture: Copernicus Sentinel-2 Level-2A Collection 1, processed to `assets/maps/bihar/bihta_satellite.png` (2048x2048 RGB). Scene acquisition: 2026-12-09, reported cloud cover 0.012297%.
- Coverage: Bihta-Amhara, Patna district; WGS84 bounds 84.84,25.53,84.90,25.584 (6 km square). Terrain relief normalization: 8.925 m from P01–P99 elevations 55.151–64.076 m.
- Runtime loads map extent/elevation from `assets/maps/bihar/bihta_dem_metadata.json`; source credits and terms are in `assets/maps/bihar/SOURCE_CREDITS.md`.
- GitHub Actions workflow "Prepare Bihta DEM and Sentinel-2 rasters" can regenerate the processed inputs from public source COGs.
- Terrain is divided into 16 chunks with a near high-resolution mesh and reduced far LOD; full-detail collision is retained. Near LOD range is 1,800 m and far LOD range is 1,800–5,000 m from each chunk origin.
- Grass is batched into three MultiMesh groups; road shoulders/edge paint, roadside props, rocks and grass sample DEM height. Buildings use level foundation caps and support piers.
- Limitations: GLO-30 has approximately 30 m source spacing and is not building-level survey data. The named Bihar map overview remains schematic; the playable local area is still a prototype. Android device visual/performance testing remains outstanding.

- Expanded tactical map now includes a toggle between the named Bihar regional overview and the real Bihta-Amhara Sentinel-2 satellite view; the satellite view marks the approximate Bihta start area and live player position. The 3D world uses the DEM-driven terrain mesh and the same satellite RGB texture as its albedo.

- Satellite tactical map now supports player-centred 1x / 2x / 4x zoom, a north arrow and a zoom-aware 1 km scale bar. The displayed imagery crop follows the player's location; the Bihar schematic overview remains available as a separate view.


## Latest terrain structure and mobile collision pass
- Large-area DEM terrain keeps full-resolution visual chunks but builds static terrain collision from the existing half-resolution LOD mesh (sample step 2), reducing collision triangle workload. Gameplay buildings, bridge decks and other authored structures retain their own collision meshes.
- Building/station/market foundation supports now run around the perimeter at roughly 4 m spacing instead of only at four corners, with each pier cut to the local DEM and meeting the level cap datum.
- Automated smoke tests assert reduced terrain collision sampling and an intermediate village-foundation support. This is a source-level optimization; actual Android frame time, memory use and collision feel still require device profiling.
