#!/usr/bin/env python3
"""Build the single continuous Bihar gameplay terrain from the statewide Copernicus overview."""
from __future__ import annotations
import json
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
MAP_DIR = ROOT / "assets" / "maps" / "bihar"
SOURCE = MAP_DIR / "bihar_region_dem.png"
SOURCE_META = MAP_DIR / "bihar_region_dem_metadata.json"
SIZE = 2049
WORLD_SIZE_M = 6000.0
# Compact gameplay bounds that include every requested district and landmark.
BOUNDS = (83.70, 24.40, 87.10, 27.80)  # west, south, east, north
SOURCE_BOUNDS = (83.0, 24.0, 88.0, 28.0)

POIS = {
    "BIHTA": (84.87, 25.557),
    "PATNA": (85.1376, 25.5941),
    "VAISHALI": (85.13, 25.99),
    "NALANDA": (85.444, 25.135),
    "RAJGIR": (85.42, 25.05),
    "BODH_GAYA": (84.991, 24.696),
    "SASARAM": (84.03, 24.95),
    "ROHTAS": (83.92, 24.615),
}

def crop_overview(image: Image.Image) -> Image.Image:
    west, south, east, north = BOUNDS
    sw, ss, se, sn = SOURCE_BOUNDS
    w, h = image.size
    left = round((west - sw) / (se - sw) * w)
    right = round((east - sw) / (se - sw) * w)
    top = round((sn - north) / (sn - ss) * h)
    bottom = round((sn - south) / (sn - ss) * h)
    return image.crop((left, top, right, bottom)).resize((SIZE, SIZE), Image.Resampling.LANCZOS)

def main() -> None:
    if not SOURCE.exists() or not SOURCE_META.exists():
        raise FileNotFoundError("Bihar regional overview DEM and metadata are required")
    source_meta = json.loads(SOURCE_META.read_text(encoding="utf-8"))
    dem = crop_overview(Image.open(SOURCE).convert("L"))
    # Light smoothing removes resampling stair-steps without flattening the large landforms.
    dem = dem.filter(ImageFilter.GaussianBlur(radius=0.65))
    dem.save(MAP_DIR / "bihar_world_dem.png", optimize=True)

    values = np.asarray(dem, dtype=np.float32) / 255.0
    # A stylized land-cover albedo derived from the continuous DEM (not satellite imagery).
    low = np.array([105, 116, 76], dtype=np.float32)
    mid = np.array([145, 137, 91], dtype=np.float32)
    high = np.array([164, 157, 145], dtype=np.float32)
    t = np.clip(values / 0.55, 0, 1)[..., None]
    u = np.clip((values - 0.55) / 0.45, 0, 1)[..., None]
    base = low * (1 - t) + mid * t
    rgb = base * (1 - u) + high * u
    # Subtle deterministic land variation gives the large overview readable texture.
    yy, xx = np.indices(values.shape)
    noise = (((xx * 17 + yy * 31) % 19).astype(np.float32) - 9.0)[..., None] * 0.55
    rgb = np.clip(rgb + noise, 0, 255).astype(np.uint8)
    Image.fromarray(rgb, "RGB").save(MAP_DIR / "bihar_world_albedo.png", optimize=True)

    west, south, east, north = BOUNDS
    poi_game = {}
    for name, (lon, lat) in POIS.items():
        x = ((lon - (west + east) * 0.5) / (east - west)) * WORLD_SIZE_M
        z = (((south + north) * 0.5 - lat) / (north - south)) * WORLD_SIZE_M
        poi_game[name] = {"longitude": lon, "latitude": lat,
                          "game_x_m": round(x, 1), "game_z_m": round(z, 1)}
    metadata = {
        "area_name": "Bihar unified single continuous battle royale world",
        "crs": "EPSG:4326",
        "bbox_wgs84_west_south_east_north": list(BOUNDS),
        "world_size_m": WORLD_SIZE_M,
        "vertical_scale_m": 280.0,
        "heightmap": {"dataset": source_meta.get("dataset", "Copernicus DEM GLO-30 Public"),
                      "source": "bihar_region_dem.png statewide overview crop",
                      "output": "bihar_world_dem.png (2049x2049 normalized grayscale)",
                      "source_resolution_note": "Strategic overview raster resampled for gameplay; not survey-grade."},
        "albedo": {"output": "bihar_world_albedo.png (2049x2049 RGB)",
                   "description": "Procedural terrain color derived from DEM; not satellite imagery."},
        "district_pois": poi_game,
        "source_attribution": source_meta.get("attribution"),
        "source_terms": [source_meta.get("source_terms", "https://copernicus-dem-30m.s3.amazonaws.com/readme.html")],
        "generated_by": "tools/build_unified_bihar_map.py"
    }
    (MAP_DIR / "bihar_world_metadata.json").write_text(json.dumps(metadata, indent=2) + "\n", encoding="utf-8")
    print(f"UNIFIED_BIHAR_MAP_READY size={SIZE} world={WORLD_SIZE_M}m pois={len(POIS)}")

if __name__ == "__main__":
    main()
