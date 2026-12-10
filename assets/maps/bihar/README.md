# Bihar map source rasters

Processed game inputs belong in this directory:
- `bihta_dem.png`: 257x257 grayscale elevation, normalized min-to-max.
- `bihta_satellite.png`: aligned 2048x2048 RGB satellite/land-cover imagery.
- `SOURCE_CREDITS.md`: dataset provenance, download dates, bounds, license and attribution.

Do not commit raw multi-gigabyte archives or imagery with unclear redistribution rights. Use official open-data downloads and verify license/attribution before bundling. The game falls back to the procedural Bihta ground until `bihta_dem.png` is present.


## Automated public raster acquisition
The repository includes `tools/download_bihar_rasters.py` and the GitHub Actions workflow `.github/workflows/prepare-bihar-raster.yml`. It prepares the Bihta DEM and Sentinel-2 RGB texture from public Copernicus datasets and writes source metadata/attribution. The actual PNG files appear here only after the workflow succeeds; do not treat a configured download pipeline as proof that the rasters are already present.
