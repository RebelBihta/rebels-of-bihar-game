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
| Med Kit / Armor Plate / Carbine Ammo pickups | Implemented in source |
| Shrinking safe zone and outside-zone damage | Implemented in source; timing/balance test pending |
| One drivable vehicle with hold-to-accelerate and enter/exit | Implemented in source; physics/touch tuning pending |
| Full backpack / item inventory | Not implemented |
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
