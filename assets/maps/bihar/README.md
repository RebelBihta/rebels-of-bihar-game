# Bihar map source rasters

The processed Bihta-Amhara source assets are now installed:
- `bihta_dem.png`: 257x257 grayscale elevation from Copernicus DEM GLO-30 Public.
- `bihta_satellite.png`: 2048x2048 RGB Sentinel-2 Level-2A imagery.
- `bihta_dem_metadata.json`: WGS84 crop, 6 km world span, measured elevation range, source scene/date and attribution.
- `SOURCE_CREDITS.md`: concise provenance and attribution.

## Geographic coverage
- Area: Bihta-Amhara, Patna district, Bihar, India.
- WGS84 bounds (west,south,east,north): 84.84, 25.53, 84.90, 25.584.
- Map span: 6,000 m square, centred close to Bihta/Amhara.
- DEM 1st–99th percentile elevation: 55.151–64.076 m; relief range used by the terrain material: 8.925 m.
- Sentinel-2 scene: S2A_T44RRP_20261209T045511_L2A, acquired 2026-12-09, reported cloud cover 0.012297%.

## Rebuild
Run GitHub Actions workflow "Prepare Bihta DEM and Sentinel-2 rasters". It downloads public COG assets, resamples and aligns them, then commits only the processed PNGs and provenance records. Raw source COGs are not committed.

The Godot terrain node reads `bihta_dem_metadata.json` automatically for the world span and vertical relief. The satellite image is applied as the terrain albedo texture.

## Attribution
- DEM: © DLR e.V. 2010–2014, Airbus Defence and Space GmbH 2014–2018, provided under COPERNICUS by the European Union and ESA.
- Satellite: © Copernicus Sentinel data 2026, processed from Sentinel-2 Level-2A.

See `bihta_dem_metadata.json` for source URLs and terms. This is a 30 m DEM resampled to game texture resolution; it is not survey-grade building/road elevation.
