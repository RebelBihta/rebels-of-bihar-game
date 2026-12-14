# Bihar map source rasters

## Playable local terrain
- `bihta_dem.png`: 257x257 grayscale elevation from Copernicus DEM GLO-30 Public.
- `bihta_satellite.png`: 2048x2048 RGB Sentinel-2 Level-2A imagery.
- `bihta_dem_metadata.json`: WGS84 crop, 6 km world span, measured elevation range, source scene/date and attribution.
- `SOURCE_CREDITS.md`: provenance and attribution.

The playable local DEM covers Bihta-Amhara only (84.84–84.90°E, 25.53–25.584°N), a 6 km square. It is not a statewide Bihar terrain dataset.

## Bihar regional overview DEM
- `bihar_region_dem.png`: 1025x1025 compact regional elevation overview, generated from Copernicus DEM GLO-30 tiles.
- `bihar_region_dem_metadata.json`: exact WGS84 bounds, coverage, elevation normalization, tile count and attribution.
- Bounds: 83–88°E, 24–28°N. This rectangular strategic overview includes surrounding areas and is not an administrative Bihar boundary mask.
- The overview raster is resampled for display; it is not intended for player collision or building-scale terrain.
- Generate it with GitHub Actions → **Prepare Bihar regional DEM overview** (manual workflow dispatch).

## Existing Bihta raster rebuild
Run GitHub Actions workflow **Prepare Bihta DEM and Sentinel-2 rasters**. It downloads public COG assets and commits processed PNGs and provenance records.

## Attribution
Copernicus DEM: © DLR e.V. 2010–2014, Airbus Defence and Space GmbH 2014–2018, provided under COPERNICUS by the European Union and ESA.
Terms: https://copernicus-dem-30m.s3.amazonaws.com/readme.html

The source DEM is approximately 30 m spacing and all game textures are resampled. Neither raster is survey-grade elevation.

## Unified playable world
- `bihar_world_dem.png`: one continuous 2049x2049 terrain heightmap spanning compact gameplay bounds 83.70–87.10°E, 24.40–27.80°N.
- `bihar_world_albedo.png`: procedural terrain albedo derived from the DEM (not satellite imagery).
- `bihar_world_metadata.json`: one world transform and geographic POI coordinates for Bihta, Patna, Vaishali, Nalanda, Rajgir, Bodh Gaya, Sasaram and Rohtas.
- Generate with `python tools/build_unified_bihar_map.py` after the regional overview DEM is present. GitHub Actions workflow: **Build unified Bihar world terrain**.
