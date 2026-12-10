# Visual direction and graphics roadmap

## Locked art direction
The target is an original, mobile-friendly, BGMI-inspired realistic battle-royale presentation: grounded terrain and military environments, believable lighting and shadows, realistic future-soldier silhouettes, original sci-fi weapons/gadgets, and restrained REBEL red/energy accents. Do not copy BGMI assets, maps, UI, logos, or proprietary models.

## Current graphics pass
- Kept Godot 4.3 GL Compatibility renderer for broad Android device support.
- Added quality-scaled sky ambient light, filmic tonemapping, brightness/contrast/saturation tuning, restrained glow, atmospheric fog, warm directional sunlight, and quality-scaled shadow distance/splits.
- Existing Low / Medium / High settings control the environment and foliage/shadow workload.
- Added procedural world-space ground variation (grass/dry soil) and worn asphalt for NH-83, avoiding external texture downloads.
- Added multi-cluster tree crowns, quality-scaled grass/rocks, road and railway details, storefront/window trim, and industrial container seams.
- Added tactical soldier silhouette details, a more detailed utility SUV, original weapon accessories and a lightweight muzzle flash.
- Godot 4.3 CI run 77 passed editor parsing, main-menu startup, combat-scene startup and Phase 2 smoke tests, including shader and weapon VFX resource checks.
- Later environment prop pass passed in CI run 78; combat spark, soldier idle motion and vehicle wheel updates passed in CI run 82.
- This is a procedural graphics foundation, not a claim that placeholder geometry is production-quality art.
- Phase 3 human-character overhaul is now active; see the requirements below.

## Remaining art production
1. Replace primitive blockout terrain with a sculpted Bihar-inspired landscape, layered terrain meshes and optimized PBR material sets.
2. Create modular buildings, roads, railway, market, industrial and tech-corridor kits in Blender.
3. Add original realistic soldier, weapon, vehicle and parachute models with animation rigs.
4. Add foliage, decals, material detail, weapon VFX, particles and audio.
5. Profile on real Android devices; tune Low / Medium / High for stable frame pacing and thermal limits.

## Technical constraints
- ₹0 budget: use original Blender work and verified free/open-license assets only; record asset attribution and license.
- Android and Windows targets; test on device before claiming performance.
- Keep GL Compatibility unless profiling demonstrates a safe renderer change for the target-device range.
- Never present offline dummies as online opponents; ranked matchmaking is not implemented.


## Phase 3 — Real-human visual overhaul (active)
The current procedural soldier is a temporary gameplay placeholder and must not be treated as the final character. The visual target is a grounded, realistic human combatant rather than a stylized/toy-like figure.

### Character acceptance requirements
- Replace the procedural placeholder with a properly proportioned, rigged human soldier model (original or verified free/open-license asset).
- Realistic anatomy and silhouette: head/neck, shoulders, torso, elbows, forearms, hands, hips, knees, lower legs and boots; no capsule-only dummy body.
- PBR materials and texture maps for skin, cloth, boots, helmet, plate carrier, backpack, metal and rubber; natural roughness/normal detail and restrained color grading.
- Full-body skeleton with retargetable idle, walk, sprint, crouch, jump/fall, landing, aim, fire, reload and weapon-switch animations.
- Weapon held by a hand socket; believable shoulder/arm alignment and camera-relative aiming.
- Keep the model performant on Android: LODs, sensible texture sizes, optimized materials and a tested Low/Medium/High quality path.
- Practice targets must use a human-shaped target model/silhouette before they can visually resemble combatants; keep them clearly identified as static offline targets until real AI is implemented.

### Current interim change
- Reworked the temporary player silhouette with rounded anatomical body forms, separate neck/head/helmet, articulated upper/lower arm shapes, legs, boots, plate carrier, pouches and subdued military colors.
- This is a silhouette improvement only. It is **not photorealistic**, is not a substitute for a rigged human model, and must not be marketed as the final realistic character.

### Shortlisted rigged soldier asset (review before integration)
- Candidate: Vinish.Dev **Infantry Soldier** GLB, 17,460 triangles, approx. 1.5 MB, 1.83 m tall, with a 17-bone humanoid skeleton and Idle / Walk / Run clips. It includes field camouflage, helmet, goggles, plate vest and backpack.
- Source page: https://vinish.dev/free-3d-models/soldiers
- Direct GLB: https://vinish-models.pages.dev/soldiers/infantry-soldier.glb
- License: CC BY 4.0; game credits must include: "Infantry Soldier" by vinish.dev (https://vinish.dev/free-3d-models/), CC BY 4.0. If modified, identify it as recoloured/modified.
- The player controller now supports loading this GLB at `res://assets/characters/infantry_soldier.glb` and automatically selecting Idle/Walk/Run clips from an imported AnimationPlayer. The binary model itself is not yet present in the repository; the procedural fallback remains active until the user adds the downloaded GLB. Import instructions are in `assets/characters/README.md`.
- Before release, inspect the GLB in Godot/Blender, confirm textures and animation clips import correctly, attach the weapon to the right-hand bone, add aim/fire/reload/crouch/jump/landing animations, and test Android performance. Attribution is recorded in `documentation/ASSET_CREDITS.md`.
- If this model's visual style or rig is unsuitable, use an original Blender model or another verified compatible license-safe model; do not ship an unreviewed asset.

### Asset and release gate
- ₹0 budget: use original Blender-created assets or assets whose free license explicitly permits commercial game use and redistribution; preserve attribution/license files.
- Do not import ripped BGMI/PUBG/other proprietary models, textures, sounds or animations.
- Do not call the game realistic until a rigged human model, PBR materials, animation set and physical Android visual/performance QA are complete.
- Rebuild the Android APK only after the model and asset pipeline are integrated and CI passes.


## Phase 3.1 — Rigged human soldier integration update
- Committed `assets/characters/infantry_soldier.glb` on `feature/realistic-human-visuals` and verified its embedded metadata: 17 humanoid joints, 13 mesh primitives, and Idle/Walk/Run clips.
- Existing player loader now uses the rigged model in place of the procedural placeholder when import succeeds; procedural fallback remains for safety.
- Smoke test coverage now checks GLB availability, rig activation, AnimationPlayer discovery, and all three animation clips.
- Still open: right-hand weapon socket/grip alignment, aim/fire/reload/crouch/jump/landing animation retargeting, material/LOD optimization, and physical Android QA.
- Do not label the character production-ready or photorealistic until those gates pass.
