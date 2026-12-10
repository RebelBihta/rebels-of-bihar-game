# Character asset import and integration

## Current repository state

The licensed **Infantry Soldier** model is already committed at:

`res://assets/characters/infantry_soldier.glb`

The player controller loads this GLB automatically when Godot imports it. The GLB metadata confirms:
- 17-bone humanoid skeleton: Hips, Spine, Chest, Neck, Head, both arms/hands and both legs/feet.
- Animation clips: `Idle`, `Walk`, and `Run`.
- 13 mesh primitives and approximately 1.5 MB source file size.
- Model source metadata and CC BY 4.0 credit are embedded in the GLB.

## Godot setup

1. Open the repository in **Godot 4.3**.
2. Wait for the automatic GLB import to finish.
3. Run the practice scene. The player controller prefers the imported rigged soldier and only uses the procedural model if the GLB cannot be loaded.
4. Check model scale, facing, imported materials and animation playback in the running scene.

## Current animation behavior

- Idle plays while stationary.
- Walk plays during normal movement.
- Run plays while sprinting and during airborne movement as a temporary fallback.
- Animation transitions use a short cross-fade.

## Remaining character integration work

- Add a proper right-hand weapon socket and calibrate the weapon grip against the imported skeleton.
- Retarget/add aim, fire, reload, crouch, jump/fall and landing animations; the supplied asset only contains Idle/Walk/Run.
- Verify hand/arm pose compatibility with the existing third-person camera and weapon system.
- Profile draw calls, materials, texture memory and frame pacing on a physical Android device.
- Inspect low/medium/high quality settings and reduce texture/animation cost if required.

Do not describe the character as fully production-ready or photorealistic until the weapon pose/animation set and real-device QA are complete.
