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
- Bihta-inspired training map with NH-83 road, railway station, village, Bihta Market, canal bridge, industrial yard and test obstacles; current geometry is still procedural blockout, enhanced with multi-cluster trees, roadside markers, storefront/window detail, container trim, rocks and grass tufts.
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
- Production-quality sculpted Bihar terrain, final Blender soldier/weapon/vehicle assets, advanced animations, high-resolution texture sets and final audio.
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


## Realistic soldier model (Phase 3.1)
- The licensed Infantry Soldier GLB is committed at `assets/characters/infantry_soldier.glb` on the realistic-human-visuals development branch.
- The player controller loads the skinned 17-bone human model instead of the procedural placeholder when the GLB imports successfully.
- Imported Idle, Walk and Run clips are selected automatically from movement state.
- The procedural character remains as a safe fallback if the model cannot be imported.
- Smoke tests validate the model resource, rig loading and all three animation clips.
- The source asset is licensed CC BY 4.0; retain the attribution in `documentation/ASSET_CREDITS.md`.
- Right-hand weapon socket/grip calibration, aim/fire/reload/crouch/jump/landing animations and physical Android visual/performance QA remain open. This is an integrated realistic human base model, not yet a complete production character.

## Full-game development expansion (active)

The active development branch is `feature/full-game-world-weapons-characters`. This is still an offline development build, not a finished online battle royale.

- Expanded the Bihta-inspired battleground with floodplain fields, rural courtyard compounds, a freight/logistics depot, a roadside checkpoint, cover lanes and named landmarks.

- Expanded the weapon catalogue with a compact SMG, assault rifle, DMR, precision rifle and support LMG. Weapon pickups replace only the selected main slot; the separate pistol and two-main-slot limit remain enforced.

- Added saved local outfit colorway presets and an in-game outfit cycle control.

- Weapon pickups are distributed around the map so the player can acquire alternate weapons during the offline run.

- The weapon models are still procedural shared silhouettes with per-class proportions; final individual meshes, PBR textures, attachment models, hand sockets and weapon animations remain future work.

- Outfit presets currently tint the existing rigged character; separate wearable helmets, vests, backpacks, gloves, boots and character-part customization are not yet complete.

- Map structures and cover are still procedural blockout geometry. Production terrain, detailed Blender buildings/interiors, foliage and PBR texture sets remain future work.


- Added five attachment types (red dot, 4x optic, vertical grip, muzzle brake, suppressor and extended magazine pickups) with per-weapon modifiers and optic-dependent ADS zoom.
- Weapon damage now falls off by weapon range; practice targets support headshot zones and double-damage feedback.
