# Bihar map source rasters

Processed game inputs belong in this directory:
- `bihta_dem.png`: 257x257 grayscale elevation, normalized min-to-max.
- `bihta_satellite.png`: aligned 2048x2048 RGB satellite/land-cover imagery.
- `SOURCE_CREDITS.md`: dataset provenance, download dates, bounds, license and attribution.

Do not commit raw multi-gigabyte archives or imagery with unclear redistribution rights. Use official open-data downloads and verify license/attribution before bundling. The game falls back to the procedural Bihta ground until `bihta_dem.png` is present.
