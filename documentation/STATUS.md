# Development status

## Phase 1 — Foundation
Source has been unpacked into the repository. Main menu, settings, pause, third-person movement, camera, test map and touch controls are present in code. Godot editor import and real-device execution still need validation.

## Phase 2 — Offline combat prototype (code added; validation pending)
| Item | State |
|---|---|
| Two main weapon slots enforced in weapon controller | implemented in source |\n| Loadout panel for two main slots + pistol | implemented in source |
| Separate pistol sidearm | implemented in source |
| Carbine / shotgun / pistol ammo and reload | implemented in source |
| Hitscan raycast, spread, recoil and hit feedback | implemented in source |
| Mouse + touch fire, reload and weapon swap inputs | implemented in source |
| Three stationary practice targets (not bots) | implemented in source |
| Health / armor / ammo loot pickups | implemented in source |\n| Offline shrinking safe zone and outside-zone damage | implemented in source; timing/balance test pending |\n| Inventory UI and full loot inventory | not implemented |
| Health and armor stats component | implemented; safe-zone damage source wired |
| One offline drivable vehicle prototype | implemented in source; physics/touch tuning pending |\n| AI bots, parachute, multiple vehicle types/damage | not implemented |
| Ranked and real multiplayer/backend | not implemented |

## Validation still required
- Run Godot 4.3 headless editor import and parse checks.
- Open the main scene and test firing, reload, slot changes and target damage.
- Test touch controls in landscape on an Android device.
- Profile rendering and input latency on a real mid-range phone.
- Do not claim online play, AI bots or ranked progression until implemented and verified.

## Locked rules
- Ranked only; no Casual or Unranked.
- Exactly two main weapon slots plus one pistol sidearm.
- Offline targets are stationary practice dummies, never presented as online players.
- No fake matchmaking, fake bots or simulated online ranks.
