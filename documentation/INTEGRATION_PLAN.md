# Mainline Integration Plan — Soldier, Weapon Rig and Mobile HUD

Date: 2026-12-11
Base: `main` at `1e15996a2c231c34e38a665af4c20f8a9857c03c`
Working branch: `integration/soldier-hud-mainline-2026-12-11`

## Why this branch exists

The older soldier/HUD development branches are heavily diverged from current `main` (the checked comparisons showed 320 commits behind). They must not be merged wholesale. This branch was created directly from current `main` so any future integration can be reviewed as a small, forward-only change.

## Verified current-mainline state

- `scripts/player/player.gd` loads the existing root-level `soldier_human.glb` and retains the procedural fallback.
- The player already discovers a `Skeleton3D`, searches for a right-hand bone by normalized name, creates a `BoneAttachment3D` weapon socket when found, and uses a model-space fallback otherwise.
- The current player controller already exposes socket mode, discovered hand-bone name and imported animation-name metadata.
- The current controller already attempts name-matched prone, reload, aim, fire and locomotion clips. Missing clips are not fabricated; the procedural fallback remains.
- The current Android HUD in `scripts/ui/touch_controls.gd` includes JUMP, CROUCH, SPRINT, FIRE, SWAP, RELOAD and PRONE, with multi-touch ownership and focus-loss cleanup.
- Mainline weapon presentation already includes weapon variants, visual recoil/sway, reload magazine motion, muzzle flash and casing effects (source review only; physical device QA remains pending).

## Candidate asset from the older feature branch

- `assets/characters/infantry_soldier.glb` was reported on `feature/realistic-human-visuals`.
- Its branch documentation reports 17 humanoid joints and Idle/Walk/Run clips.
- This asset is not yet part of current `main`. Do not replace `soldier_human.glb` until import compatibility, license/attribution, scale, forward axis, skeleton naming, material import, clip playback and hand alignment have been checked against Godot 4.3.
- Preserve the existing `soldier_human.glb` and procedural fallback. Treat the new model as a candidate asset until visual QA passes.

## Safe implementation order

1. Import the candidate GLB on this branch without deleting or overwriting the current soldier.
2. Add a runtime-selectable test path or isolated test scene so both models can be compared.
3. Record skeleton bone names, AnimationPlayer presence, animation clip names, bounds, scale and material/texture sizes in a diagnostic report.
4. Validate the existing right-hand socket discovery against the candidate rig. Calibrate grip offsets only after visual inspection.
5. Add missing mobile HUD actions as small additive changes only after checking the latest mainline InputMap and layout. Do not copy the older HUD file wholesale.
6. Add smoke assertions for candidate asset loading, animation discovery, socket fallback and touch action press/release.
7. Run Godot 4.3 CI; then perform real Android landscape and Windows visual QA before calling the integration complete.

## Locked project rules

- ₹0 budget; use original work or verified free/open-license assets with attribution.
- Android and Windows targets.
- Ranked mode only; no Casual/Unranked.
- Exactly two main weapon slots plus one pistol sidearm.
- Never fake online matchmaking, players, ranks or server-authoritative results.

## Current state

This branch is a safe integration workspace created from current `main`. No old branch was merged, no existing asset was replaced, and no gameplay feature is claimed complete by this planning commit. Physical Android/Windows QA has not been performed.
