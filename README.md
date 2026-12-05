# REBELS OF BIHAR - BATTLE ROYAL (Phase 2 combat prototype)

Original third-person battle royale project built with **Godot 4** (GDScript), budget Rs 0.
This is an early offline prototype: movement and a first combat test range are implemented; the complete battle royale is not finished.

## Run it
1. Download Godot 4.3+ (Standard) from https://godotengine.org/download (free, no installer).
2. Open Godot > Import > select `project.godot` from this folder.
3. Press F5 (Play).

## Controls
| Action | Keyboard / mouse | Phone |
|---|---|---|
| Move | WASD / arrows | left-side stick |
| Look | mouse | drag on right side |
| Jump | Space | JUMP button |
| Sprint | Shift (hold) | SPRINT button (toggle) |
| Crouch | C or Ctrl (hold) | CROUCH button (toggle) |
| Pause | Esc | MENU button |\n| Fire | Left mouse button (hold for carbine) | FIRE button |\n| Reload | R | RELOAD button |\n| Main weapon slots | 1 / 2 | SWAP button cycles slots |\n| Pistol sidearm | 3 | SWAP button cycles slots |

Tip: Settings > "Force touch controls" shows the phone UI on PC for testing.

## Current playable foundation (Phase 1 + Phase 2 combat prototype)
- Main menu, settings (graphics Low/Medium/High, volume, sensitivity), pause menu. Settings are saved.
- Third-person soldier (primitive-shape placeholder, procedural walk swing), collision camera.
- Movement: walk, sprint, crouch (headroom check), jump.
- Test map: road, railway + Bihta station, village, industrial yard, fictional tech base with ramp, jump steps, crouch tunnel, trees.
- Touch controls + keyboard/mouse.\n- Offline combat prototype: R-12 Carbine and Breach-8 Shotgun occupy the two main slots; P-9 is the separate pistol sidearm.\n- Ammo, reserve ammo, reload timing, hitscan, recoil and weapon switching.\n- Three stationary practice targets in a clearly labelled training range; these are not AI bots or online opponents.\n- Health and armor stats with pickup logic for med kits, armor plates and carbine reserve ammo.\n- Offline shrinking safe-zone boundary with outside-zone damage and a status HUD.\n- One drivable vehicle prototype with hold-to-accelerate, brake/reverse, steering and enter/exit controls (E or the on-screen button).

## NOT built yet (honest list)
Weapons, inventory, health/armor, loot, bots, zone, parachute, ranked, vehicles, real Bihar map,
audio, animations from Blender, multiplayer/backend. See `documentation/STATUS.md`.

## Project layout
`scripts/core` (settings autoload), `scripts/player`, `scripts/ui`, `scripts/gameplay`,
`scenes/boot`, `scenes/gameplay`. Empty folders (`scripts/weapons`, `scripts/ranked`, ...) are placeholders for later phases.

## Windows build via GitHub (optional, manual, untested)
`.github/workflows/build-windows.yml` exports a Windows build when started manually (Actions > Run workflow).

## PLAY IN THE BROWSER (main goal) - GitHub Pages (untested)
`.github/workflows/build-web.yml` exports the game to HTML5 and publishes it on every push.
1. Create a NEW game repo (not the website repo) and push this project.
2. Repo > Settings > Pages > Source = **GitHub Actions** (one time).
3. Actions tab: wait for "Build and deploy (Web)" to turn green.
4. Game URL: `https://<username>.github.io/<game-repo-name>/`
5. Link that URL from the website's Gaming Zone page (open in a new tab; fullscreen gives best results).
Phones: use landscape. First load downloads several MB. Esc may release the mouse in the browser instead of pausing; use the MENU button.

## Android APK via GitHub (optional, manual, untested)
`.github/workflows/build-android.yml` builds a **debug APK** only when you start it manually (Actions > Run workflow).
1. Push to your NEW game repo (not your website repo).
2. GitHub > Actions tab > open the latest "Build (Android debug APK)" run.
3. If it is green: Artifacts > `RebelsOfBihar-android-debug-apk` (a ZIP) > extract it with a Files app.
4. Install the APK (allow "Install unknown apps" for your Files app/browser when asked).
5. If the run is red: open the failed step, copy the error text and send it to Claude.
Debug APK only: not for Play Store. A release keystore is a later step.
