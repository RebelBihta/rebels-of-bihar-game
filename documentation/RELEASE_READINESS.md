# Rebels of Bihar - Battle Royal: Release Readiness

This document tracks the path from the current offline prototype to a releasable first build. A passing headless test or Debug APK is not a public-release approval.

## Current release truth

- Engine: Godot 4.3.
- Current validated target: Android Debug APK; Web export preset exists but web deployment and browser QA are not yet release-verified.
- Current gameplay baseline: offline training / prototype match flow.
- Online Ranked matchmaking, seasons, leaderboards, and a 40-player server are not implemented. Do not label these as available.
- The Android Debug APK is for testing only. A signed Release APK/AAB and device QA are separate gates.

## Release gates

### Gate 1 — Build and startup stability
- [ ] Godot resource import and script parse clean.
- [ ] Main menu starts and settings open.
- [ ] Lobby Solo / Duo / Squad selection behaves correctly.
- [ ] Deploy loads gameplay without runtime errors.
- [ ] Gameplay exits to lobby/menu without leaked nodes, audio players, or crashes.
- [ ] Android Debug APK export completes and installs on a real device.
- [ ] Web export completes and runs from an HTTP(S) host (not only local editor preview).

### Gate 2 — First playable offline match
- [ ] Match has a clear start, active-play, elimination, victory/defeat, and results flow.
- [ ] Player can move, aim, fire, reload, switch both primary weapons and pistol, heal, and use armor.
- [ ] Touch controls support independent left/right fire, ADS hold, and camera drag while firing.
- [ ] Enemy AI spawns, moves, attacks, takes damage, is eliminated, and drops/uses intended loot.
- [ ] Safe zone advances and applies damage consistently.
- [ ] Loot, ammo, backpack, weapon pickup/swap, and match scoring work end-to-end.
- [ ] Vehicle enter/drive/exit and collision are stable.
- [ ] Tactical map shows player location, map labels, zoom, and navigation cues.
- [ ] Pause, resume, quit, and restart are reliable.

### Gate 3 — Mobile and browser QA
- [ ] Test touch input on a physical Android phone in portrait/landscape as intended.
- [ ] Verify frame pacing, memory use, thermal behavior, battery use, and loading time on target hardware.
- [ ] Verify low/medium/high graphics settings and safe UI margins for different aspect ratios.
- [ ] Test audio routing, SFX, mute/volume, and background/resume behavior.
- [ ] Test Web export on Chrome Android and desktop Chrome/Firefox; document any unsupported features.
- [ ] Verify reconnect/reload behavior and graceful failure when offline.

### Gate 4 — Release packaging and publishing
- [ ] Set final application ID, display name, version code/name, icons, orientation, and permissions.
- [ ] Produce a signed Android Release APK and/or AAB using a protected release keystore.
- [ ] Verify signing certificate and install/upgrade path from the previous build.
- [ ] Add privacy policy, support/contact route, credits, third-party asset licenses, and store listing materials.
- [ ] Run a clean-install and upgrade test on a physical device.
- [ ] Create a tagged GitHub release with changelog and verified artifacts.
- [ ] Publish Web build to HTTPS hosting and verify cache/version updates.

### Gate 5 — Online Ranked (separate milestone)
- [ ] Choose a sustainable free-tier-compatible authoritative backend and validate its limits.
- [ ] Implement accounts/guest identity, party/lobby, matchmaking, server-authoritative movement/combat, anti-cheat controls, reconnect, and server monitoring.
- [ ] Load-test with the target player count before advertising 40-player matches.
- [ ] Implement ranked scoring, seasons, leaderboard integrity, moderation/reporting, and data retention.
- [ ] Do not unlock Ranked in the client until backend and load tests pass.

## Working rules
- Keep development changes on the release-candidate branch/PR until validation passes; do not merge or publish automatically.
- Every claimed pass must be backed by a completed CI job or a recorded real-device test.
- Keep the first public milestone narrowly scoped: a stable, clearly labelled offline playable build if online services are not ready.
