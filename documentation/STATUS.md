# Project status

## Phase 3.1 — Rigged soldier model integrated

<badge> </badge>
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
