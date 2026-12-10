# Full-game development — master execution tracker

This document tracks implementation, not aspirations. Only items marked implemented have source changes committed.

## Locked design
- Android-first third-person battle royale; Windows supported; Godot 4.3 GL Compatibility.
- ₹0 budget and original/license-safe assets only.
- Ranked mode only; no Casual or Unranked.
- Solo, Duo and four-player Squad.
- Two main weapon slots plus one pistol sidearm.
- Bihar-inspired battleground with Bihta — The Rebel Zone as signature location.
- Never simulate online opponents, ranked results or matchmaking.

## Active development branch
`feature/full-game-world-weapons-characters`

## Current implementation in this development pass
- Expanded the offline battleground with floodplain field plots, rural courtyard compounds, freight/logistics depot, roadside checkpoint, tactical cover lanes and landmark signage.
- Added five additional weapon profiles: compact SMG, assault rifle, DMR, precision sniper and support LMG, while preserving the two-main-slot plus pistol rule.
- Added weapon pickups that replace only the currently selected main slot; sidearm cannot be displaced.
- Added attachment pickups and per-weapon optic, grip, muzzle and magazine slots. Red dot/4x optics, vertical grip, muzzle brake, suppressor and extended magazine modify weapon handling; ADS FOV responds to equipped optics.
- Added weapon-specific damage falloff ranges and practice-target headshot hit zones with double-damage feedback.
- Added five locally saved outfit colorway presets: Field Ops, Desert Raider, Urban Shadow, Rebel Redline and Jungle Ghost. Cosmetic changes do not alter combat stats.
- Preserved the rigged infantry GLB and Android HUD foundation.

## Next production gates
1. Replace blockout geometry with original modular Blender buildings, terrain, foliage, road kits and PBR materials; add interiors and collision/visibility budgets.
2. Create distinct original weapon meshes, first/third-person presentation, hand sockets, muzzle/impact effects, weapon audio, attachment rails, scopes and per-weapon reload/aim animations.
3. Build complete character customization: head/helmet, vest, backpack, gloves, boots, outfit parts, rarity and locally saved presets.
4. Implement loot tables, weapon rarity, attachments, healing/boost items, armor tiers, backpack capacity and swap/drop UI.
5. Add plane/drop sequence, parachute landing flow, match phases, elimination/spectating and local match-end state.
6. Add audio buses and original/licensed ambience, footsteps, weapons, UI and environment sound.
7. Add offline training AI only if clearly labeled; online Ranked remains disabled until a verified free server-authoritative backend exists.
8. Create Android/Windows release pipelines and maintain versioned backups; do not overwrite prior releases.

## Honest limitations
The current map expansion still uses procedural blockout geometry. Weapon profiles currently share a procedural presentation mesh; final distinct weapon models and animations are not yet integrated. Outfit presets are tint overlays, not separate wearable mesh parts. No real online multiplayer, ranked matchmaking, bots or global rank data are implemented.
