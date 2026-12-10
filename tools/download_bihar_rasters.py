#!/usr/bin/env python3
"""Fetch and prepare public Copernicus DEM + Sentinel-2 RGB for the Bihta game area."""
from __future__ import annotations
import json
from datetime import datetime, timezone
from pathlib import Path
import numpy as np
import requests
import rasterio
from rasterio.enums import Resampling
from rasterio.transform import from_bounds
from rasterio.vrt import WarpedVRT
from rasterio.windows import from_bounds as window_from_bounds
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets" / "maps" / "bihar"
BBOX = (84.84, 25.53, 84.90, 25.584)
MAP_SIZE_M = 6000.0
DEM_SIZE = 257
RGB_SIZE = 2048
DEM_TILE = "Copernicus_DSM_COG_10_N25_00_E084_00_DEM"
DEM_URL = f"https://copernicus-dem-30m.s3.amazonaws.com/{DEM_TILE}/{DEM_TILE}.tif"
STAC_URL = "https://earth-search.aws.element84.com/v1/search"
OUT.mkdir(parents=True, exist_ok=True)

def fetch_dem():
    print("Opening public Copernicus GLO-30 COG…", flush=True)
    with rasterio.Env(GDAL_DISABLE_READDIR_ON_OPEN="EMPTY_DIR",
                      CPL_VSIL_CURL_ALLOWED_EXTENSIONS=".tif",
                      GDAL_HTTP_MAX_RETRY="4", GDAL_HTTP_RETRY_DELAY="2"):
        with rasterio.open(DEM_URL) as src:
            if src.crs is None or src.crs.to_epsg() != 4326:
                raise RuntimeError(f"Unexpected DEM CRS: {src.crs}")
            win = window_from_bounds(*BBOX, transform=src.transform)
            arr = src.read(1, window=win, out_shape=(DEM_SIZE, DEM_SIZE),
                           resampling=Resampling.bilinear, boundless=True,
                           fill_value=src.nodata if src.nodata is not None else 0)
            nodata = src.nodata
    arr = arr.astype(np.float32)
    valid = np.isfinite(arr)
    if nodata is not None:
        valid &= arr != nodata
    if int(valid.sum()) < DEM_SIZE * DEM_SIZE * 0.95:
        raise RuntimeError("DEM crop has too many NoData pixels; verify tile and bounds.")
    low, high = float(np.percentile(arr[valid], 1)), float(np.percentile(arr[valid], 99))
    if high - low < 1.0:
        raise RuntimeError("DEM elevation range is implausibly small.")
    gray = np.clip((arr - low) / (high - low), 0.0, 1.0)
    gray[~valid] = 0.0
    Image.fromarray(np.round(gray * 255).astype(np.uint8), mode="L").save(OUT / "bihta_dem.png", optimize=True)
    return low, high

def find_sentinel_item():
    payload = {
        "collections": ["sentinel-2-c1-l2a"],
        "bbox": list(BBOX),
        "datetime": "2023-01-01T00:00:00Z/..",
        "limit": 100,
        "query": {"eo:cloud_cover": {"lt": 35}},
        "sortby": [{"field": "properties.datetime", "direction": "desc"}],
    }
    response = requests.post(STAC_URL, json=payload, timeout=90)
    response.raise_for_status()
    items = response.json().get("features", [])
    usable = [x for x in items if all(k in x.get("assets", {}) and x["assets"][k].get("href")
                                      for k in ("red", "green", "blue"))]
    if not usable:
        payload["query"] = {"eo:cloud_cover": {"lt": 60}}
        response = requests.post(STAC_URL, json=payload, timeout=90)
        response.raise_for_status()
        items = response.json().get("features", [])
        usable = [x for x in items if all(k in x.get("assets", {}) and x["assets"][k].get("href")
                                          for k in ("red", "green", "blue"))]
    if not usable:
        raise RuntimeError("No Sentinel-2 RGB COG scene found for the Bihta AOI.")
    usable.sort(key=lambda x: (float(x.get("properties", {}).get("eo:cloud_cover", 100)),
                               x.get("properties", {}).get("datetime", "")))
    best_cloud = float(usable[0].get("properties", {}).get("eo:cloud_cover", 100))
    clear = [x for x in usable if float(x.get("properties", {}).get("eo:cloud_cover", 100)) <= best_cloud + 5]
    clear.sort(key=lambda x: x.get("properties", {}).get("datetime", ""), reverse=True)
    return clear[0]

def read_band(href):
    transform = from_bounds(*BBOX, RGB_SIZE, RGB_SIZE)
    with rasterio.Env(GDAL_DISABLE_READDIR_ON_OPEN="EMPTY_DIR",
                      CPL_VSIL_CURL_ALLOWED_EXTENSIONS=".tif",
                      GDAL_HTTP_MAX_RETRY="4", GDAL_HTTP_RETRY_DELAY="2"):
        with rasterio.open(href) as src:
            with WarpedVRT(src, crs="EPSG:4326", transform=transform,
                           width=RGB_SIZE, height=RGB_SIZE,
                           resampling=Resampling.bilinear) as vrt:
                band = vrt.read(1, masked=True).astype(np.float32)
                return band.filled(np.nan)

def main():
    dem_min, dem_max = fetch_dem()
    item = find_sentinel_item()
    props = item.get("properties", {})
    print("Selected Sentinel-2:", item.get("id"), props.get("datetime"),
          "cloud:", props.get("eo:cloud_cover"), flush=True)
    bands = [read_band(item["assets"][key]["href"]) for key in ("red", "green", "blue")]
    rgb = np.zeros((RGB_SIZE, RGB_SIZE, 3), dtype=np.uint8)
    for i, band in enumerate(bands):
        valid = np.isfinite(band)
        if int(valid.sum()) < RGB_SIZE * RGB_SIZE * 0.8:
            raise RuntimeError(f"Sentinel-2 band {i} has insufficient AOI coverage.")
        lo, hi = np.percentile(band[valid], [2, 98])
        if hi <= lo:
            raise RuntimeError("Sentinel-2 band has invalid contrast range.")
        scaled = np.clip((band - lo) / (hi - lo), 0.0, 1.0)
        scaled[~valid] = 0.0
        rgb[:, :, i] = np.round(np.power(scaled, 0.9) * 255).astype(np.uint8)
    Image.fromarray(rgb, mode="RGB").save(OUT / "bihta_satellite.png", optimize=True)
    metadata = {
        "area_name": "Bihta-Amhara, Patna district, Bihar, India",
        "crs": "EPSG:4326",
        "bbox_wgs84_west_south_east_north": list(BBOX),
        "world_size_m": MAP_SIZE_M,
        "dem": {
            "dataset": "Copernicus DEM GLO-30 Public",
            "source_url": DEM_URL,
            "elevation_min_m_p01": round(dem_min, 3),
            "elevation_max_m_p99": round(dem_max, 3),
            "vertical_scale_m": round(dem_max - dem_min, 3),
            "source_pixel_spacing": "approximately 30 m",
            "output": "bihta_dem.png (257x257, normalized 8-bit grayscale)",
        },
        "satellite": {
            "dataset": "Copernicus Sentinel-2 Level-2A Collection 1",
            "catalog": STAC_URL,
            "item_id": item.get("id"),
            "acquisition_datetime": props.get("datetime"),
            "cloud_cover_percent": props.get("eo:cloud_cover"),
            "output": "bihta_satellite.png (2048x2048 RGB)",
        },
        "generated_utc": datetime.now(timezone.utc).isoformat(),
        "attribution": [
            "Copernicus DEM: © DLR e.V. 2010–2014, Airbus Defence and Space GmbH 2014–2018, provided under COPERNICUS by the European Union and ESA.",
            f"Satellite: © Copernicus Sentinel data {str(props.get('datetime', ''))[:4]}, processed from Sentinel-2 Level-2A.",
        ],
        "terms": [
            "https://copernicus-dem-30m.s3.amazonaws.com/readme.html",
            "https://dataspace.copernicus.eu/",
            "https://registry.opendata.aws/sentinel-2-l2a-cogs/",
        ],
    }
    (OUT / "bihta_dem_metadata.json").write_text(json.dumps(metadata, indent=2) + "\n", encoding="utf-8")
    year = str(props.get("datetime", ""))[:4]
    credits = (
        "# Bihta DEM and satellite imagery source record\n\n"
        "- Area: Bihta-Amhara, Patna district, Bihar, India\n"
        f"- WGS84 bounds (west,south,east,north): {BBOX}\n"
        f"- Map span: {MAP_SIZE_M:.0f} m square\n"
        f"- DEM: Copernicus DEM GLO-30 Public; P01–P99 elevation {dem_min:.2f}–{dem_max:.2f} m.\n"
        f"- DEM source: {DEM_URL}\n"
        f"- Satellite: Copernicus Sentinel-2 Level-2A; scene {item.get('id')}; "
        f"acquired {props.get('datetime')}; cloud cover {props.get('eo:cloud_cover')}%.\n"
        "- Satellite catalogue: https://earth-search.aws.element84.com/v1\n"
        "- Attribution (DEM): © DLR e.V. 2010–2014, Airbus Defence and Space GmbH 2014–2018, "
        "provided under COPERNICUS by the European Union and ESA.\n"
        f"- Attribution (satellite): © Copernicus Sentinel data {year}, processed from Sentinel-2 Level-2A.\n"
        "- Terms and source metadata: see bihta_dem_metadata.json.\n"
        f"- Processed UTC: {metadata['generated_utc']}\n"
    )
    (OUT / "SOURCE_CREDITS.md").write_text(credits, encoding="utf-8")
    print("Prepared Bihta DEM and Sentinel-2 RGB assets.", flush=True)

if __name__ == "__main__":
    main()
