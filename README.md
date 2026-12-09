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
| Weapon loadout panel | Tab | WEAPON LOADOUT button |\n| Backpack / use stored consumables | B | BACKPACK button, then USE MED KIT / USE ARMOR PLATE |
| Enter / exit vehicle | E | ENTER / EXIT VEHICLE button |
| Start drop test | F | START DROP button |
| Deploy parachute | G | DEPLOY CHUTE button |
| Drive | Hold W; S brakes/reverses; A/D steer | Push stick up/down/left/right |
| Pause | Esc | MENU |

Settings can force touch controls on PC for layout testing.

## Implemented in the current offline prototype
- Main menu, settings, pause menu and third-person movement/camera.
- Bihta-inspired placeholder training map with NH-83 road, railway station, village, Bihta Market, canal bridge, industrial yard and test obstacles.
- Exactly two main weapon slots (R-12 Carbine and Breach-8 Shotgun) plus one separate P-9 pistol sidearm.
- Magazine and reserve ammo, reload timing, hitscan firing, shotgun spread, recoil and weapon switching.
- Weapon loadout panel showing the two main slots and pistol.
- Three stationary practice targets. These are not AI bots or online opponents.
- Player health and armor stats, a 12-slot local backpack for stored Med Kits and Armor Plates, and direct reserve-ammo pickups. Consumables are used from the backpack rather than auto-applied.
- Offline shrinking safe-zone boundary with outside-zone damage.
- One drivable vehicle prototype with hold-to-accelerate, brake/reverse, steering and enter/exit.

## Not implemented yet
- Expanded loot tables, item dropping, attachments and a full drag-and-drop inventory.
- AI bots, plane-based drop sequence, parachute animations/physics polish, multiple vehicle types and vehicle damage.
- Final production-quality Bihar map, final character/weapon models, animations and audio.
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
