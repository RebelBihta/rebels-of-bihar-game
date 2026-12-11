# Bihar 3D terrain and satellite-data pipeline

## Goal
Replace the current schematic Bihar overview and the 200 x 200 m placeholder ground with a large, terrain-following Bihar battleground. This pipeline is designed for Godot 4.3 / GL Compatibility and Android.

## Data sources and licensing
- **Elevation / 3D shape:** NASA SRTM or NASADEM at approximately 30 m posting. NASA elevation products are openly accessible; cite NASA/JPL/USGS in the game credits. NASADEM requires a free Earthdata account for some download routes.
- **Alternative elevation:** Copernicus DEM GLO-30. Free public access under Copernicus terms; retain required attribution.
- **Satellite / ground appearance:** Sentinel-2 imagery from Copernicus Data Space. Use an appropriate cloud-free scene, process it into a game-ready albedo texture, and retain Copernicus attribution and source/date metadata.
- Do not scrape Google Maps / Google Earth imagery or redistribute their tiles. Do not assume a public web map tile endpoint permits bundling tiles into a game.

## Current implementation
- `scripts/world/bihar_heightmap_terrain.gd` builds an indexed 3D terrain mesh from a grayscale heightmap PNG.
- An optional same-bounds satellite/land-cover texture is applied as the terrain albedo.
- Optional static trimesh collision is generated from the same mesh.
- The script deliberately does not download data at runtime. This avoids network dependence, API keys, tile-server terms, and mobile loading stalls.

## Required source assets (not yet committed)
Place processed files at:
- `assets/maps/bihar/bihta_dem.png` — grayscale heightmap, black=lowest, white=highest.
- `assets/maps/bihar/bihta_satellite.png` — satellite/land-cover albedo with exactly the same geographic bounds and orientation.

The images must cover a documented geographic bounding box. Keep the DEM and imagery aligned, north-up, and resampled to compatible dimensions. Convert elevation values into normalized 8-bit grayscale only after recording the minimum/maximum elevation used; set `vertical_scale_m` to that elevation range. For large maps, split the world into streamed terrain chunks rather than creating one giant collision mesh.

## Bihar world layout target
- Bihta / Amhara: initial playable region and spawn zone.
- Patna / Gandhi Maidan / Ganga Riverfront: dense urban and riverfront region.
- Rajgir: hill and rocky terrain.
- Nalanda: historic ruin/archaeological-style combat area.
- Bodh Gaya: urban / temple-district-inspired region.
- Vaishali and Madhubani: plains, villages, fields and roads.
- Sasaram / Rohtas Fortress: elevated fort and rocky terrain.
- Valmiki Nagar: forest / river / wildlife-reserve-inspired region.

The current tactical overview remains schematic until real georeferenced data and a larger playable world are installed. Do not describe the current prototype as a satellite map or geographically accurate 3D Bihar map yet.

## Android performance requirements
- Use 257 x 257 or lower terrain grids per chunk initially.
- Keep satellite textures compressed and use mipmaps.
- Use multiple chunks with distance-based visibility/LOD for a statewide world.
- Avoid a single statewide concave collision mesh on mobile.
- Profile on the target Android device before increasing resolution, texture size, shadow distance or view distance.

## Attribution checklist
Record dataset name, provider, product/version, download date, processing steps, geographic bounds, and license/attribution text in `assets/maps/bihar/SOURCE_CREDITS.md` before shipping any raster assets.


## Runtime height sampling
The terrain node exposes `get_height_at_local_position(x, z)`, which bilinearly samples the same heightmap used to build the mesh. The Bihta practice scene uses this to place the player and respawn point above the installed DEM surface. This does not yet reposition roads, buildings, props, targets, vehicles or foliage; those systems remain authored for the flat 200 m prototype and must be converted to terrain-aware placement before enabling a real elevation raster in the production map.

## DEM scaling reminder
The grayscale PNG stores normalized relative height, not absolute metres. Set `vertical_scale_m` to the recorded elevation range used during normalization. Keep the minimum elevation in the source credits for provenance; the runtime mesh uses relative height above the local minimum. Do not use a guessed vertical scale for final geographic terrain.


## Terrain-aware placement in the Bihta practice scene
When the processed DEM exists, the practice scene samples its height at each procedural placement point. The sampled elevation offsets boxes/structures, 3D labels, trees, static practice targets, loot pickups and the parked SUV. The player spawn/respawn uses the same sampling API. With no DEM file, the helper returns zero and the existing flat procedural ground behaves as before.

This is point-based vertical placement, not full terrain conformation: long road/rail meshes and building footprints remain flat at their centre sample, and the existing vehicle physics/navigation have not yet been validated on slopes. Do not enable a highly uneven raster as a production map until those systems are adapted and tested.


## Terrain-following road surface
The Bihta practice scene now builds the NH-83 asphalt as a subdivided east-west mesh. Each edge vertex samples `get_height_at_local_position()`, and the lane dashes are generated from the same strip helper. The asphalt shader is retained. The road mesh is visual-only and does not add collision; railway tracks, canal edges, long structures and building foundations still need their own slope-aware geometry. Smoke tests inspect the generated road vertices against the terrain sampler. With no DEM raster installed, all sampled heights are zero and the current flat prototype appearance is preserved.


## Chunked terrain implementation
- The heightmap builder now splits the configured grid into independently named visual chunks and independent static collision bodies (default 4 × 4).
- Adjacent chunks calculate their borders from the same global grid indices, avoiding cracks or mismatched heights. UVs remain in global 0–1 terrain coordinates so one satellite texture aligns across all chunks.
- The height sampler remains global and unchanged; each collision mesh covers only its own chunk.
- Chunk nodes expose grid-bound metadata for future distance-based streaming and LOD selection. Automatic streaming, lower-resolution distant meshes and real DEM performance profiling are not yet implemented.
- Phase 2 smoke tests verify that the chunked terrain builder loads and exposes the default 4 × 4 chunk configuration. Actual DEM mesh/collision runtime validation remains pending.


## Distance-based terrain LOD and structure supports
- Each terrain chunk now has a full-resolution near mesh and a half-resolution far mesh. The near mesh is visible to 1,800 m; the reduced mesh takes over from 1,800 m to 5,000 m. Full-resolution static collision remains active so visual LOD does not change gameplay collision.
- Chunk meshes are positioned around their own centres, making visibility-range distance checks meaningful per chunk. The global bilinear height sampler is marked ready only after the chunk build completes.
- Building foundations now include a level cap slab with collision and four terrain-sampled concrete support piers. Village houses, market shops, station platform elements and industrial containers are seated against the calculated foundation datum.
- The canal bridge now has four static concrete support piers at the deck approaches. Pier height is derived from the terrain sampler.
- These systems are code-ready for an installed DEM; the repository still does not contain the processed Bihta DEM or satellite raster, so the current prototype fallback is flat. Mobile visual/performance profiling remains pending.


## Automated Bihta source-raster acquisition
- Run the GitHub Actions workflow "Prepare Bihta DEM and Sentinel-2 rasters" (it also runs automatically when its workflow file changes).
- The workflow uses Copernicus DEM GLO-30 Public from the AWS Open Data bucket and Sentinel-2 Level-2A Collection 1 COG assets discovered through the public Earth Search STAC API. It selects a low-cloud scene covering the Bihta-Amhara AOI.
- The crop is a 6 km square in WGS84 (84.84, 25.53, 84.90, 25.584), centred near Bihta/Amhara. Outputs are 257x257 DEM grayscale and 2048x2048 RGB satellite PNG, plus JSON metadata and source credits. The game reads map span and vertical relief from the metadata automatically.
- Raw COGs are read remotely and are not committed; only compact processed PNGs and provenance records are added to the repository.
- Source data: Copernicus DEM GLO-30 Public and Copernicus Sentinel-2 Level-2A. See assets/maps/bihar/bihta_dem_metadata.json and SOURCE_CREDITS.md for selected scene, acquisition date, bounds and attribution.
- The workflow must complete successfully and generated assets must exist before claiming the satellite/DEM map is installed. If no suitable scene or data tile is available, the workflow fails rather than generating fake raster data.


## Installed Bihta source rasters (2026-12-10)
- The repository now contains the processed `assets/maps/bihar/bihta_dem.png` (257x257) and `bihta_satellite.png` (2048x2048 RGB), generated successfully by GitHub Actions from public Copernicus DEM GLO-30 and Sentinel-2 Level-2A COG sources.
- AOI: Bihta-Amhara, WGS84 bounds 84.84,25.53,84.90,25.584; 6,000 m square. DEM P01–P99 elevation is 55.151–64.076 m (8.925 m relief). Sentinel scene S2A_T44RRP_20261209T045511_L2A was acquired 2026-12-09; reported cloud cover 0.012297%.
- `bihta_dem_metadata.json` is read at runtime to set terrain world span and vertical scale. The RGB satellite texture is loaded by the terrain material. Attribution is recorded in `SOURCE_CREDITS.md`.
- DEM is a 30 m surface model resampled to 257x257; it cannot resolve every building, culvert or road crown. Fine infrastructure still needs manual/engineered placement and visual validation.

- LOD visibility ranges are scaled to the installed 6 km AOI: full-detail terrain to 1,800 m from each chunk origin and reduced far terrain from 1,800 m to 5,000 m, so central gameplay and distant map chunks are not accidentally culled.

- Satellite tactical map now supports player-centred 1x / 2x / 4x zoom, a north arrow and a zoom-aware 1 km scale bar. The displayed imagery crop follows the player's location; the Bihar schematic overview remains available as a separate view.


## Latest terrain structure and mobile collision pass
- Large-area DEM terrain keeps full-resolution visual chunks but builds static terrain collision from the existing half-resolution LOD mesh (sample step 2), reducing collision triangle workload. Gameplay buildings, bridge decks and other authored structures retain their own collision meshes.
- Building/station/market foundation supports now run around the perimeter at roughly 4 m spacing instead of only at four corners, with each pier cut to the local DEM and meeting the level cap datum.
- Automated smoke tests assert reduced terrain collision sampling and an intermediate village-foundation support. This is a source-level optimization; actual Android frame time, memory use and collision feel still require device profiling.


## Combat cover placement
- The Bihta practice scene adds ten collision-enabled cover props across four encounter lanes: market approach, village lane, industrial yard and the fictional tech-base approach.
- Props are grouped as `combat_cover` so future encounter logic can query them without relying on display names.
- Cover positions use the shared terrain-aware box helper; their collision remains static and their geometry is intentionally low-profile.
- This is a prototype combat-space pass. It does not add destructibility, AI opponents, ballistic penetration, or networked gameplay.


## Enterable building prototype
- One village house is now built as a collision-enabled shell with a walk-through front opening and two side window openings. A floor, roof, basic interior obstacles and a carbine-ammo pickup are included.
- The shell remains aligned to the DEM-derived foundation height and is tagged `enterable_building` for future building/loot systems.
- Other houses remain solid block placeholders. This prototype does not yet provide animated doors, multi-storey stairs, or a generalized modular interior kit.


## Expanded enterable village interiors
- Three village houses now use walk-in collision shells, with a front entrance, side window openings, a two-room interior split by a doorway, furniture obstacles and individual ammo pickups.
- The first house adds an exterior eight-step roof route, a landing and a rooftop pistol-ammo pickup.
- Each house remains aligned to its DEM-derived foundation datum and is tagged enterable_building.
- Loot positions are currently authored in the scene; a randomized loot director, animated doors and multi-storey stairwells remain future work.


## Village combat movement route
- Four staggered static sandbag barriers form short cover-to-cover movement hops between village house approaches.
- Route props sample DEM elevation through the existing terrain-aware placement helper, have collision, and expose village_combat_route group membership plus route_order metadata.
- This provides authored player cover lanes only; bots, navigation meshes, pathfinding and live multiplayer movement are not implemented by this batch.


## Offline enemy patrol prototype
- Two enemy CharacterBody3D units spawn in the local Bihta practice area at DEM-sampled elevations.
- The lightweight AI uses direct steering for patrol/chase, line-of-sight ray tests, short-range engagement and cooldown-based hitscan attacks. Collision queries include terrain and player layers so static cover can block shots.
- Bots share the damageable group and can be eliminated by the existing player weapon ray system.
- This is deliberately an offline prototype; there is no NavigationServer path mesh, network simulation or ranked matchmaking. Validate obstacle traversal, cover behavior, hit feedback and mobile performance in a real Godot runtime before treating the AI as production-ready.


## Tactical enemy behaviour extension
- Enemy patrol script now exposes Easy / Normal / Hard difficulty configuration, a 24-round magazine with reserve ammo and timed reload, low-health/reload cover-seeking heuristics, and alternating flank movement.
- Cover candidates are selected from the existing combat_cover group using relative distance/alignment scoring. Movement remains direct steering; no NavigationServer obstacle avoidance is claimed.
- The overhead status label reports tactical state and ammo. Procedural body bob is only placeholder motion, not a replacement for a retargeted soldier animation set.
- Phase 2 smoke coverage verifies difficulty tuning and reload ammo transfer. Runtime cover traversal, line-of-fire occlusion, reload timing under pressure, and mobile performance still require in-game validation.


## Soldier asset and squad AI integration
- Enemy visual now attempts to instance the same `soldier_human.glb` used by the player, with a procedural fallback.
- AnimationPlayer lookup and clip-name matching drive idle / locomotion / jump-fall / combat / reload states where matching clips exist in the GLB.
- Current practice bots receive SUPPORT and FLANKER squad roles, retain a five-second last-seen target memory, and use local forward/side collision rays to steer around nearby static geometry.
- The avoidance layer is deliberately lightweight and mobile-conscious. It does not replace a NavigationServer3D navigation mesh, dynamic obstacle avoidance, squad cover planning, or online authoritative AI.
- Smoke tests validate the imported soldier scene instance, animation/steering method availability and role assignment. Actual model proportions, clip names, animation retargeting, weapon grip and Android frame cost still need runtime validation.


## Expanded Bihta district on installed DEM (2026-12-10)
- The real Bihta-Amhara DEM and Sentinel-2 image remain the terrain base; the authored gameplay area now extends toward the full 6 km terrain boundary instead of stopping at the original 200 m prototype walls.
- Added DEM-sampled outer connector road ribbons, four village sectors (24 houses), two industrial/logistics yards, agricultural fields, sparse tree belts, and an education/technology corridor landmark area.
- Campus names are represented as gameplay signage only; their building positions and shapes are not claimed to be geodetically accurate. Roads are sampled visual meshes; terrain collision remains the underlying collision surface.
- This is a larger offline Bihta gameplay blockout, not a statewide Bihar map or a survey-grade representation. Confirm Android frame time, building traversal and collision feel on target devices before production tuning.


## Bihta playable road-network expansion (2026-12-11)
- Expanded the 6 km Bihta-Amhara gameplay road network with village-north, industrial-yard access, campus-service and village-market connectors.
- Rebuilt authored connector road meshes to insert intermediate vertices at no more than approximately 24 m spacing, sampling the DEM height at both road edges. This reduces long flat spans and visible terrain gaps on elevation changes.
- Road meshes keep lightweight visual-only geometry; the terrain collision remains the authoritative ground collision.
- These authored routes are gameplay layout additions, not survey-accurate road centre-lines. Verify visual placement, intersections and vehicle traversal in the Android build before treating the layout as final.


## Natural waterways, crossings and village expansion (2026-12-11)
- Added a broad seasonal river corridor across the expanded Bihta-Amhara gameplay area plus a narrower drainage channel, both sampled against the existing DEM surface.
- Added two raised, collision-enabled bridge crossings with guardrails and map labels.
- Expanded the authored village-sector set from four to seven clusters, retaining collision-enabled low-rise houses.
- These waterways and route/building layouts are gameplay-authored approximations, not surveyed hydrology, cadastral data or verified real-world bridge locations. Validate bridge alignment, water appearance, player traversal and vehicle clearance on device.


## Forest belts, combat ridges and enterable village houses (2026-12-11)
- Added three authored woodland belts using batched MultiMesh trunk/canopy instances to limit draw-call growth on mobile.
- Added three low, smooth high-ground ridges generated over the DEM samples, with a matching trimesh collision surface for traversal and combat positioning.
- Rebuilt the expanded village houses as collision-enabled floor/wall/roof sections with a clear doorway, simple interior props and walkable interiors.
- Added deterministic village loot pickups (med kits, armor plates, carbine ammo and a red-dot attachment) inside selected houses. Pickups use the existing inventory/weapon pickup flow.
- Forests and ridges are authored gameplay landmarks, not surveyed forest boundaries or real hill formations. Device testing must check collision seams, entry clearance, visibility, frame time and loot pickup reach.


## Tactical lookout POI (2026-12-11)
- Added a raised lookout deck on four supports sampled to the local DEM, with collision-backed deck, three guarded edges, low cover and a gradual 20-step approach stair.
- This authored landmark adds a high-ground rotation/combat option to the Bihta gameplay blockout; it is not a surveyed real-world tower location.
- Verify stair climbability, collision seams, cover balance, player exposure and Android frame cost in the exported build.
