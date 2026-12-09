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
