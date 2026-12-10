[object Object]

## Phase 3.1 — Rigged character loader integration
- Added an optional GLB scene loader at `res://assets/characters/infantry_soldier.glb`; when the asset exists, the player instantiates the skinned soldier scene instead of the primitive placeholder.
- Added automatic AnimationPlayer discovery and Idle/Walk/Run selection based on movement speed and airborne state.
- Preserved the procedural character fallback so the project remains runnable before the model binary is added.
- Added `assets/characters/README.md` with the exact asset location/import steps and `documentation/ASSET_CREDITS.md` with required CC BY 4.0 attribution.
- The model binary is **not yet committed**; therefore the current build still uses the fallback until the GLB is supplied and imported. Weapon-hand socket alignment and aim/fire/reload/crouch/jump/landing animations remain pending.
