# Character asset import

The player controller now looks for this optional imported Godot scene:

`res://assets/characters/infantry_soldier.glb`

To enable the rigged character:
1. Open the Infantry Soldier model page: https://vinish.dev/free-3d-models/soldiers
2. Select **Infantry Soldier** and download its **GLB** file.
3. Copy/rename it to `assets/characters/infantry_soldier.glb` in this repository.
4. Open the project in Godot 4.3 and let the GLB import finish.
5. Run the combat scene and verify scale, facing, texture import and the Idle/Walk/Run animation names.

The controller detects an AnimationPlayer recursively and plays Idle, Walk or Run according to movement. If the GLB is absent, the game intentionally falls back to its procedural placeholder so the project remains runnable.

## Important integration checks still required
- Inspect the imported skeleton and locate the right-hand bone.
- Attach the selected weapon to a BoneAttachment3D and calibrate its grip/orientation.
- Add/retarget Aim, Fire, Reload, crouch, jump/fall and landing animations; the source pack only documents Idle/Walk/Run.
- Verify material texture paths and Android texture import.
- Test on a physical Android phone for frame pacing and memory.
