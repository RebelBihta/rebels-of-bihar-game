# Visual direction and graphics roadmap

## Locked art direction
The target is an original, mobile-friendly, BGMI-inspired realistic battle-royale presentation: grounded terrain and military environments, believable lighting and shadows, realistic future-soldier silhouettes, original sci-fi weapons/gadgets, and restrained REBEL red/energy accents. Do not copy BGMI assets, maps, UI, logos, or proprietary models.

## Current graphics pass
- Kept Godot 4.3 GL Compatibility renderer for broad Android device support.
- Added quality-scaled sky ambient light, filmic tonemapping, brightness/contrast/saturation tuning, restrained glow, atmospheric fog, warm directional sunlight, and quality-scaled shadow distance/splits.
- Existing Low / Medium / High settings control the environment and foliage/shadow workload.
- This is a lighting/atmosphere improvement, not a claim that placeholder geometry is production-quality art.

## Remaining art production
1. Replace primitive blockout terrain with a sculpted, textured Bihar-inspired landscape and terrain material layers.
2. Create modular buildings, roads, railway, market, industrial and tech-corridor kits in Blender.
3. Add original realistic soldier, weapon, vehicle and parachute models with animation rigs.
4. Add foliage, decals, material detail, weapon VFX, particles and audio.
5. Profile on real Android devices; tune Low / Medium / High for stable frame pacing and thermal limits.

## Technical constraints
- ₹0 budget: use original Blender work and verified free/open-license assets only; record asset attribution and license.
- Android and Windows targets; test on device before claiming performance.
- Keep GL Compatibility unless profiling demonstrates a safe renderer change for the target-device range.
- Never present offline dummies as online opponents; ranked matchmaking is not implemented.
