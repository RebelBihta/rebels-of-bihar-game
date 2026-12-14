#!/usr/bin/env python3
"""Build separate 6 km playable DEM + Sentinel-2 arenas for Bihar landmarks."""
from __future__ import annotations
import json, math
from datetime import datetime, timezone
from pathlib import Path
import numpy as np
import requests
import rasterio
from rasterio.enums import Resampling
from rasterio.transform import from_bounds
from rasterio.warp import reproject
from rasterio.vrt import WarpedVRT
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets" / "maps" / "bihar"
DEM_SIZE, RGB_SIZE, MAP_SIZE_M = 257, 1024, 6000.0
STAC_URL = "https://earth-search.aws.element84.com/v1/search"
AREAS = {
    "patna": ("Patna urban battleground", 85.1376, 25.5941),
    "vaishali": ("Vaishali heritage battleground", 85.13, 25.99),
    "nalanda": ("Nalanda ruins battleground", 85.444, 25.135),
    "rajgir": ("Rajgir hills battleground", 85.42, 25.05),
    "bodh_gaya": ("Bodh Gaya temple battleground", 84.991, 24.696),
    "sasaram": ("Sasaram city battleground", 84.03, 24.95),
    "rohtas": ("Rohtasgarh fort battleground", 83.92, 24.615),
}

def bounds_for(lon: float, lat: float) -> tuple[float, float, float, float]:
    # Roughly 6 km square at Bihar latitude; each crop stays within one 1-degree DEM tile.
    return (lon - 0.03, lat - 0.027, lon + 0.03, lat + 0.027)

def dem_tiles_for(bounds):
    west, south, east, north = bounds
    min_lat, max_lat = math.floor(south), math.floor(north - 1e-9)
    min_lon, max_lon = math.floor(west), math.floor(east - 1e-9)
    tiles = []
    for lat in range(min_lat, max_lat + 1):
        for lon in range(min_lon, max_lon + 1):
            name = f"Copernicus_DSM_COG_10_N{lat:02d}_00_E{lon:03d}_00_DEM"
            tiles.append((name, f"https://copernicus-dem-30m.s3.amazonaws.com/{name}/{name}.tif"))
    return tiles

def fetch_dem(key: str, bounds):
    tiles = dem_tiles_for(bounds)
    dst = np.full((DEM_SIZE, DEM_SIZE), -9999.0, dtype=np.float32)
    dst_transform = from_bounds(*bounds, DEM_SIZE, DEM_SIZE)
    with rasterio.Env(GDAL_DISABLE_READDIR_ON_OPEN="EMPTY_DIR",
                      CPL_VSIL_CURL_ALLOWED_EXTENSIONS=".tif",
                      GDAL_HTTP_MAX_RETRY="4", GDAL_HTTP_RETRY_DELAY="2"):
        for tile, url in tiles:
            with rasterio.open(url) as src:
                tile_arr = np.full((DEM_SIZE, DEM_SIZE), -9999.0, dtype=np.float32)
                reproject(
                    source=rasterio.band(src, 1),
                    destination=tile_arr,
                    src_transform=src.transform,
                    src_crs=src.crs,
                    src_nodata=src.nodata,
                    dst_transform=dst_transform,
                    dst_crs="EPSG:4326",
                    dst_nodata=-9999.0,
                    resampling=Resampling.bilinear,
                    init_dest_nodata=True
                )
                fill = (dst == -9999.0) & (tile_arr != -9999.0)
                dst[fill] = tile_arr[fill]
    valid = np.isfinite(dst) & (dst != -9999.0)
    if float(valid.mean()) < 0.95:
        raise RuntimeError(f"{key}: DEM coverage too low ({valid.mean():.1%}) from {[x[0] for x in tiles]}")
    low, high = (float(x) for x in np.percentile(dst[valid], [1, 99]))
    if high - low < 1.0:
        raise RuntimeError(f"{key}: elevation range invalid")
    gray = np.zeros(dst.shape, dtype=np.uint8)
    gray[valid] = np.round(np.clip((dst[valid] - low) / (high - low), 0, 1) * 255).astype(np.uint8)
    Image.fromarray(gray, mode="L").save(OUT / f"{key}_dem.png", optimize=True)
    return low, high, [x[0] for x in tiles], [x[1] for x in tiles]

def find_sentinel(bounds):
    payload = {"collections": ["sentinel-2-c1-l2a"], "bbox": list(bounds),
               "datetime": "2023-01-01T00:00:00Z/..", "limit": 100,
               "query": {"eo:cloud_cover": {"lt": 45}},
               "sortby": [{"field": "properties.datetime", "direction": "desc"}]}
    response = requests.post(STAC_URL, json=payload, timeout=90)
    response.raise_for_status()
    items = [x for x in response.json().get("features", [])
             if all(x.get("assets", {}).get(k, {}).get("href") for k in ("red", "green", "blue"))]
    if not items:
        payload["query"] = {"eo:cloud_cover": {"lt": 75}}
        response = requests.post(STAC_URL, json=payload, timeout=90)
        response.raise_for_status()
        items = [x for x in response.json().get("features", [])
                 if all(x.get("assets", {}).get(k, {}).get("href") for k in ("red", "green", "blue"))]
    if not items:
        raise RuntimeError(f"No Sentinel-2 RGB scene for {bounds}")
    items.sort(key=lambda x: (float(x.get("properties", {}).get("eo:cloud_cover", 100)),
                              x.get("properties", {}).get("datetime", "")))
    best = float(items[0].get("properties", {}).get("eo:cloud_cover", 100))
    candidates = [x for x in items if float(x.get("properties", {}).get("eo:cloud_cover", 100)) <= best + 5]
    candidates.sort(key=lambda x: x.get("properties", {}).get("datetime", ""), reverse=True)
    return candidates[0]

def read_band(href, bounds):
    transform = from_bounds(*bounds, RGB_SIZE, RGB_SIZE)
    with rasterio.Env(GDAL_DISABLE_READDIR_ON_OPEN="EMPTY_DIR",
                      CPL_VSIL_CURL_ALLOWED_EXTENSIONS=".tif",
                      GDAL_HTTP_MAX_RETRY="4", GDAL_HTTP_RETRY_DELAY="2"):
        with rasterio.open(href) as src:
            with WarpedVRT(src, crs="EPSG:4326", transform=transform,
                           width=RGB_SIZE, height=RGB_SIZE,
                           resampling=Resampling.bilinear) as vrt:
                return vrt.read(1, masked=True).astype(np.float32).filled(np.nan)

def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for key, (title, lon, lat) in AREAS.items():
        bounds = bounds_for(lon, lat)
        print(f"Preparing {title}: {bounds}", flush=True)
        low, high, tiles, dem_urls = fetch_dem(key, bounds)
        item = find_sentinel(bounds)
        props = item.get("properties", {})
        rgb = np.zeros((RGB_SIZE, RGB_SIZE, 3), dtype=np.uint8)
        for i, band_name in enumerate(("red", "green", "blue")):
            band = read_band(item["assets"][band_name]["href"], bounds)
            valid = np.isfinite(band)
            if float(valid.mean()) < 0.80:
                raise RuntimeError(f"{key}: Sentinel band {band_name} coverage too low")
            lo, hi = np.percentile(band[valid], [2, 98])
            scaled = np.clip((band - lo) / max(float(hi - lo), 1e-6), 0, 1)
            scaled[~valid] = 0
            rgb[:, :, i] = np.round(np.power(scaled, 0.9) * 255).astype(np.uint8)
        Image.fromarray(rgb, mode="RGB").save(OUT / f"{key}_satellite.png", optimize=True)
        metadata = {
            "area_name": title, "crs": "EPSG:4326",
            "bbox_wgs84_west_south_east_north": list(bounds),
            "world_size_m": MAP_SIZE_M,
            "dem": {"dataset": "Copernicus DEM GLO-30 Public", "source_tiles": tiles,
                    "source_urls": dem_urls, "elevation_min_m_p01": round(low, 3),
                    "elevation_max_m_p99": round(high, 3), "vertical_scale_m": round(high-low, 3),
                    "source_pixel_spacing": "approximately 30 m",
                    "output": f"{key}_dem.png (257x257 normalized grayscale)"},
            "satellite": {"dataset": "Copernicus Sentinel-2 Level-2A Collection 1",
                          "catalog": STAC_URL, "item_id": item.get("id"),
                          "acquisition_datetime": props.get("datetime"),
                          "cloud_cover_percent": props.get("eo:cloud_cover"),
                          "output": f"{key}_satellite.png (1024x1024 RGB)"},
            "generated_utc": datetime.now(timezone.utc).isoformat(),
            "attribution": [
                "Copernicus DEM: © DLR e.V. 2010–2014, Airbus Defence and Space GmbH 2014–2018, provided under COPERNICUS by the European Union and ESA.",
                f"Satellite: © Copernicus Sentinel data {str(props.get('datetime', ''))[:4]}, processed from Sentinel-2 Level-2A."
            ],
            "terms": ["https://copernicus-dem-30m.s3.amazonaws.com/readme.html",
                      "https://dataspace.copernicus.eu/",
                      "https://registry.opendata.aws/sentinel-2-l2a-cogs/"]
        }
        (OUT / f"{key}_dem_metadata.json").write_text(json.dumps(metadata, indent=2) + "\n", encoding="utf-8")
        print(f"READY {key}: {item.get('id')} cloud={props.get('eo:cloud_cover')}%", flush=True)

if __name__ == "__main__":
    main()
