#!/usr/bin/env python3
"""Build a compact Bihar-region overview DEM from public Copernicus GLO-30 COG tiles.

This strategic overview is separate from the 6 km playable Bihta terrain.
The rectangular bounds intentionally include a small surrounding margin.
"""
from __future__ import annotations
import json
from datetime import datetime, timezone
from pathlib import Path
import numpy as np
import rasterio
from rasterio.enums import Resampling
from rasterio.transform import from_bounds
from rasterio.warp import reproject
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets" / "maps" / "bihar"
BOUNDS = (83.0, 24.0, 88.0, 28.0)  # west, south, east, north; WGS84
SIZE = 1025
BASE = "Copernicus_DSM_COG_10_{lat}_{lon}_DEM"
URL = "https://copernicus-dem-30m.s3.amazonaws.com/{tile}/{tile}.tif"
OUT.mkdir(parents=True, exist_ok=True)

def tile_name(lat: int, lon: int) -> str:
    return BASE.format(lat=f"N{lat:02d}_00", lon=f"E{lon:03d}_00")

def main() -> None:
    sources = []
    missing = []
    try:
        with rasterio.Env(GDAL_DISABLE_READDIR_ON_OPEN="EMPTY_DIR",
                          CPL_VSIL_CURL_ALLOWED_EXTENSIONS=".tif",
                          GDAL_HTTP_MAX_RETRY="4", GDAL_HTTP_RETRY_DELAY="2"):
            for lat in range(24, 28):
                for lon in range(83, 88):
                    name = tile_name(lat, lon)
                    try:
                        ds = rasterio.open(URL.format(tile=name))
                        if ds.crs is None:
                            ds.close()
                            raise RuntimeError("tile has no CRS")
                        sources.append(ds)
                        print("Opened", name, flush=True)
                    except Exception as exc:
                        missing.append({"tile": name, "error": str(exc)[:240]})
            if missing:
                raise RuntimeError("Missing Copernicus tiles: " + json.dumps(missing))
            dst_transform = from_bounds(*BOUNDS, SIZE, SIZE)
            arr = np.full((SIZE, SIZE), -9999.0, dtype=np.float32)
            for ds in sources:
                tile_arr = np.full((SIZE, SIZE), -9999.0, dtype=np.float32)
                reproject(
                    source=rasterio.band(ds, 1),
                    destination=tile_arr,
                    src_transform=ds.transform,
                    src_crs=ds.crs,
                    src_nodata=ds.nodata,
                    dst_transform=dst_transform,
                    dst_crs="EPSG:4326",
                    dst_nodata=-9999.0,
                    resampling=Resampling.bilinear,
                    init_dest_nodata=True
                )
                fill = (arr == -9999.0) & (tile_arr != -9999.0)
                arr[fill] = tile_arr[fill]
            print("Reprojected all source tiles to the compact regional grid.", flush=True)
    finally:
        for ds in sources:
            ds.close()

    valid = np.isfinite(arr) & (arr != -9999.0)
    coverage = float(valid.mean())
    if coverage < 0.98:
        raise RuntimeError(f"Regional DEM coverage only {coverage:.2%}; expected >=98%.")
    low, high = (float(x) for x in np.percentile(arr[valid], [1, 99]))
    if high - low < 5.0:
        raise RuntimeError("Regional elevation range is implausibly small.")
    normalized = np.zeros(arr.shape, dtype=np.uint8)
    normalized[valid] = np.round(np.clip((arr[valid] - low) / (high - low), 0, 1) * 255).astype(np.uint8)
    Image.fromarray(normalized, mode="L").save(OUT / "bihar_region_dem.png", optimize=True)

    metadata = {
        "area_name": "Bihar region strategic overview (includes surrounding margin)",
        "crs": "EPSG:4326",
        "bbox_wgs84_west_south_east_north": list(BOUNDS),
        "output": "bihar_region_dem.png",
        "width": SIZE, "height": SIZE,
        "dataset": "Copernicus DEM GLO-30 Public",
        "source_pixel_spacing": "approximately 30 m before resampling",
        "world_size_m": 500000.0,
        "vertical_scale_m": round(high - low, 3),
        "elevation_p01_m": round(low, 3),
        "elevation_p99_m": round(high, 3),
        "coverage_fraction": round(coverage, 6),
        "normalization": "P01-P99 mapped to 8-bit grayscale; overview-only, not survey grade",
        "source_tile_count": len(sources),
        "generated_utc": datetime.now(timezone.utc).isoformat(),
        "attribution": "© DLR e.V. 2010–2014, Airbus Defence and Space GmbH 2014–2018, provided under COPERNICUS by the European Union and ESA.",
        "source_terms": "https://copernicus-dem-30m.s3.amazonaws.com/readme.html"
    }
    (OUT / "bihar_region_dem_metadata.json").write_text(json.dumps(metadata, indent=2) + "\n", encoding="utf-8")
    print("Created Bihar regional overview DEM:", metadata, flush=True)

if __name__ == "__main__":
    main()
