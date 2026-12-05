# Development status

## Phase 1 - Project foundation: CODE WRITTEN, NOT YET RUN IN GODOT
Written without access to a Godot engine, so nothing has been executed or tested yet.
Expect a few small script errors on first run; send the exact error text and they will be fixed.

| Item | State |
|---|---|
| Godot project + folder architecture | written |
| Main menu, settings, pause menu | written, untested |
| Third-person character (placeholder shapes) | written, untested |
| Movement + camera (keyboard/mouse + touch) | written, untested |
| Test environment | written, untested |
| Windows CI workflow | written, untested |
| Web export + GitHub Pages deploy (main target) | written, untested |
| Android debug APK (manual workflow) | written, untested |

## Known issues / limits
- Web: Esc releases the browser mouse lock and may not pause; use MENU. Web build is single-threaded (no SharedArrayBuffer needed).
- Web: first load is several MB; weak phones may be slow. Keep later phases light.
- Character is made of primitive shapes; no skeletal animation yet.
- Pressing Esc while the Settings overlay is open also toggles pause.
- Graphics quality changes fully apply on the next map load.
- Only Master volume exists (no audio assets yet).
- Compatibility renderer chosen for wide device support; 3D resolution scaling is unavailable in it.
- No FPS promises: performance not measured on any real device.

## Next: Phase 2 (core gameplay)
Weapon system, inventory (max 2 main + 1 pistol, enforced in code), health/armor, loot pickup,
offline bots clearly labelled as bots.
