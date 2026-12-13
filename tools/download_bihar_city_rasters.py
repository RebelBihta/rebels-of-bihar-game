#!/usr/bin/env python3
"""Prepare per-city Copernicus DEM and Sentinel-2 rasters for Bihar regions."""
from __future__ import annotations
import json, math
from datetime import datetime, timezone
import time
from pathlib import Path
import numpy as np
import requests
import rasterio
from rasterio.enums import Resampling
from rasterio.merge import merge
from rasterio.warp import reproject
from rasterio.transform import from_bounds as transform_from_bounds
from rasterio.vrt import WarpedVRT
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
REGIONS = [
    {"slug":"patna","name":"Patna","center":[85.1376,25.5941],"span_m":6000,"terrain":"gangetic_plain"},
    {"slug":"gaya","name":"Gaya","center":[84.9994,24.7914],"span_m":6000,"terrain":"rocky_plain"},
    {"slug":"bodh_gaya","name":"Bodh Gaya","center":[84.9869,24.6961],"span_m":5000,"terrain":"river_plain"},
    {"slug":"nalanda","name":"Nalanda","center":[85.4438,25.1367],"span_m":5000,"terrain":"plain_ruins"},
    {"slug":"rajgir","name":"Rajgir","center":[85.4125,25.0285],"span_m":6000,"terrain":"hills"},
    {"slug":"vaishali","name":"Vaishali","center":[85.13,25.99],"span_m":5000,"terrain":"gangetic_plain"},
    {"slug":"sasaram_rohtas","name":"Sasaram / Rohtas","center":[84.012,24.95],"span_m":7000,"terrain":"escarpment_hills"},
]
DEM_SIZE, RGB_SIZE = 257, 1024
STAC_URL = "https://earth-search.aws.element84.com/v1/search"
OVERPASS_URLS = [
    "https://overpass-api.de/api/interpreter",
    "https://overpass.kumi.systems/api/interpreter",
    "https://overpass.private.coffee/api/interpreter",
]

def region_bbox(region):
    lon, lat = region["center"]
    half = region["span_m"] / 2
    dlat = half / 111320.0
    dlon = half / (111320.0 * math.cos(math.radians(lat)))
    return (lon-dlon, lat-dlat, lon+dlon, lat+dlat)

def dem_urls(bbox):
    west, south, east, north = bbox
    # A city window can cross a one-degree Copernicus tile edge. Include every
    # intersecting tile instead of silently filling the neighbouring half with 0.
    min_lon, max_lon = math.floor(west), math.floor(math.nextafter(east, -math.inf))
    min_lat, max_lat = math.floor(south), math.floor(math.nextafter(north, -math.inf))
    urls = []
    for lat in range(min_lat, max_lat + 1):
        for lon in range(min_lon, max_lon + 1):
            tile = f"Copernicus_DSM_COG_10_N{lat:02d}_00_E{lon:03d}_00_DEM"
            urls.append(f"https://copernicus-dem-30m.s3.amazonaws.com/{tile}/{tile}.tif")
    return urls

def fetch_dem(urls, bbox, out_path):
    sources = []
    with rasterio.Env(GDAL_DISABLE_READDIR_ON_OPEN="EMPTY_DIR", CPL_VSIL_CURL_ALLOWED_EXTENSIONS=".tif",
                      GDAL_HTTP_MAX_RETRY="4", GDAL_HTTP_RETRY_DELAY="2"):
        try:
            for url in urls:
                src = rasterio.open(url)
                if src.crs is None or src.crs.to_epsg() != 4326:
                    raise RuntimeError(f"Unexpected DEM CRS {src.crs}: {', '.join(urls)}")
                sources.append(src)
            mosaic, mosaic_transform = merge(sources, bounds=bbox, nodata=np.nan, dtype="float32")
            arr = np.full((DEM_SIZE, DEM_SIZE), np.nan, dtype=np.float32)
            target_transform = transform_from_bounds(*bbox, DEM_SIZE, DEM_SIZE)
            reproject(
                source=mosaic[0], destination=arr,
                src_transform=mosaic_transform, src_crs=sources[0].crs, src_nodata=np.nan,
                dst_transform=target_transform, dst_crs="EPSG:4326", dst_nodata=np.nan,
                resampling=Resampling.bilinear,
            )
        finally:
            for src in sources:
                src.close()
    valid = np.isfinite(arr)
    if float(valid.mean()) < 0.995:
        raise RuntimeError(f"DEM NoData coverage too high for {bbox}: {valid.mean():.1%}")
    if float(np.nanmin(arr)) < -5.0:
        raise RuntimeError(f"DEM contains invalid negative elevation for Bihar region {bbox}: {float(np.nanmin(arr)):.2f} m")
    low, high = float(np.percentile(arr[valid],1)), float(np.percentile(arr[valid],99))
    if high-low < 1.0:
        raise RuntimeError(f"Implausible DEM relief for {bbox}: {low}..{high}")
    gray = np.clip((arr-low)/(high-low),0,1)
    gray[~valid] = 0
    Image.fromarray(np.round(gray*255).astype(np.uint8),mode="L").save(out_path,optimize=True)
    return low, high

def sentinel_item(bbox):
    payload={"collections":["sentinel-2-c1-l2a"],"bbox":list(bbox),
             "datetime":"2023-01-01T00:00:00Z/..","limit":100,
             "query":{"eo:cloud_cover":{"lt":45}},
             "sortby":[{"field":"properties.datetime","direction":"desc"}]}
    response=requests.post(STAC_URL,json=payload,timeout=90); response.raise_for_status()
    items=response.json().get("features",[])
    items=[x for x in items if all(x.get("assets",{}).get(k,{}).get("href") for k in ("red","green","blue"))]
    if not items:
        raise RuntimeError(f"No usable Sentinel-2 RGB scene for {bbox}")
    items.sort(key=lambda x:(float(x.get("properties",{}).get("eo:cloud_cover",100)),
                             x.get("properties",{}).get("datetime","")))
    best=float(items[0].get("properties",{}).get("eo:cloud_cover",100))
    clear=[x for x in items if float(x.get("properties",{}).get("eo:cloud_cover",100)) <= best+5]
    clear.sort(key=lambda x:x.get("properties",{}).get("datetime",""),reverse=True)
    return clear[0]

def read_band(href,bbox):
    transform=transform_from_bounds(*bbox,RGB_SIZE,RGB_SIZE)
    with rasterio.Env(GDAL_DISABLE_READDIR_ON_OPEN="EMPTY_DIR",CPL_VSIL_CURL_ALLOWED_EXTENSIONS=".tif",
                      GDAL_HTTP_MAX_RETRY="4",GDAL_HTTP_RETRY_DELAY="2"):
        with rasterio.open(href) as src:
            with WarpedVRT(src,crs="EPSG:4326",transform=transform,width=RGB_SIZE,height=RGB_SIZE,
                           resampling=Resampling.bilinear) as vrt:
                return vrt.read(1,masked=True).astype(np.float32).filled(np.nan)

def fetch_osm_features(region, bbox, out_path):
    west, south, east, north = bbox
    bbox_text = f"{south},{west},{north},{east}"
    query = f"""[out:json][timeout:120];
(
  way["highway"~"^(motorway|trunk|primary|secondary|tertiary|residential|unclassified|service)$"]({bbox_text});
  way["waterway"~"^(river|canal|stream|drain)$"]({bbox_text});
  way["building"]({bbox_text});
  node["historic"]({bbox_text});
  node["tourism"]({bbox_text});
  node["amenity"~"^(hospital|school|university|place_of_worship|marketplace)$"]({bbox_text});
  way["historic"]({bbox_text});
  way["tourism"]({bbox_text});
);
out body geom;"""
    payload = None
    errors = []
    # Overpass capacity varies by region. Give each public instance three
    # attempts so one transient 502/HTML response does not leave an entire city
    # without roads and landmarks; other datasets still complete independently.
    for endpoint in OVERPASS_URLS:
        for attempt in range(3):
            try:
                response = requests.post(
                    endpoint, data={"data": query}, timeout=(20, 120),
                    headers={"User-Agent": "RebelsOfBiharGame/1.0 (open geodata preparation)"}
                )
                response.raise_for_status()
                payload = response.json()
                break
            except Exception as exc:
                errors.append(f"{endpoint} attempt {attempt + 1}: {exc}")
                print(f"[{region['slug']}] OSM endpoint failed: {errors[-1]}", flush=True)
                time.sleep(6 + attempt * 3)
        if payload is not None:
            break
    if payload is None:
        result = {
            "schema_version": 1, "status": "unavailable", "source": "OpenStreetMap",
            "attribution": "© OpenStreetMap contributors",
            "center_lon_lat": region["center"], "bbox_wgs84": list(bbox),
            "counts": {"roads": 0, "waterways": 0, "buildings": 0, "pois": 0},
            "roads": [], "waterways": [], "buildings": [], "pois": [],
            "errors": errors, "generated_utc": datetime.now(timezone.utc).isoformat()
        }
        out_path.write_text(json.dumps(result, separators=(",", ":")) + "\n", encoding="utf-8")
        print(f"[{region['slug']}] OSM unavailable after retries; DEM/satellite preparation will continue.", flush=True)
        return {"status": "unavailable", **result["counts"]}

    roads, waterways, buildings, pois = [], [], [], []
    for element in payload.get("elements", []):
        tags = element.get("tags", {})
        kind = element.get("type")
        geometry = element.get("geometry", [])
        coords = [[float(p["lon"]), float(p["lat"])] for p in geometry if "lon" in p and "lat" in p]
        name = str(tags.get("name", tags.get("name:en", "")))[:100]
        if kind == "way" and tags.get("highway") in {
            "motorway", "trunk", "primary", "secondary", "tertiary",
            "residential", "unclassified", "service"
        } and len(coords) >= 2:
            stride = max(1, math.ceil(len(coords) / 80))
            reduced = coords[::stride]
            if reduced[-1] != coords[-1]:
                reduced.append(coords[-1])
            roads.append({"class": tags.get("highway", "residential"), "name": name, "coords": reduced})
        elif kind == "way" and tags.get("waterway") in {"river", "canal", "stream", "drain"} and len(coords) >= 2:
            stride = max(1, math.ceil(len(coords) / 100))
            reduced = coords[::stride]
            if reduced[-1] != coords[-1]:
                reduced.append(coords[-1])
            waterways.append({"class": tags.get("waterway", "stream"), "name": name, "coords": reduced})
        elif kind == "way" and tags.get("building") not in (None, "no") and len(coords) >= 4:
            if coords[0] != coords[-1]:
                coords.append(coords[0])
            xs = [p[0] for p in coords]
            ys = [p[1] for p in coords]
            area = max(0.0, (max(xs) - min(xs)) * (max(ys) - min(ys)))
            height = 0.0
            try:
                height = float(str(tags.get("height", "")).replace("m", "").strip())
            except (ValueError, TypeError):
                pass
            if height <= 0:
                try:
                    height = float(tags.get("building:levels", 2)) * 3.0
                except (ValueError, TypeError):
                    height = 6.0
            if len(coords) > 80:
                stride = max(1, math.ceil((len(coords) - 1) / 78))
                simplified = coords[:-1:stride]
                if simplified[-1] != coords[0]:
                    simplified.append(coords[0])
                coords = simplified[:80]
            buildings.append({
                "class": str(tags.get("building", "yes"))[:40],
                "name": name, "height_m": round(min(max(height, 3.0), 60.0), 1),
                "area_hint": area, "coords": coords
            })
        elif tags.get("historic") or tags.get("tourism") or tags.get("amenity") in {
            "hospital", "school", "university", "place_of_worship", "marketplace"
        }:
            if kind == "node":
                lon, lat = float(element["lon"]), float(element["lat"])
            elif coords:
                lon = sum(p[0] for p in coords) / len(coords)
                lat = sum(p[1] for p in coords) / len(coords)
            else:
                continue
            if name:
                pois.append({
                    "name": name, "kind": str(tags.get("historic", tags.get("tourism", tags.get("amenity", "place"))))[:40],
                    "lon": lon, "lat": lat
                })

    buildings.sort(key=lambda item: item["area_hint"], reverse=True)
    buildings = buildings[:900]
    for building in buildings:
        building.pop("area_hint", None)
    roads = roads[:1400]
    waterways = waterways[:180]
    pois = pois[:120]
    result = {
        "schema_version": 1, "status": "ready", "source": "OpenStreetMap",
        "attribution": "© OpenStreetMap contributors",
        "center_lon_lat": region["center"], "bbox_wgs84": list(bbox),
        "counts": {"roads": len(roads), "waterways": len(waterways), "buildings": len(buildings), "pois": len(pois)},
        "roads": roads, "waterways": waterways, "buildings": buildings, "pois": pois,
        "generated_utc": datetime.now(timezone.utc).isoformat()
    }
    out_path.write_text(json.dumps(result, separators=(",", ":")) + "\n", encoding="utf-8")
    print(f"[{region['slug']}] OSM ready: roads={len(roads)} waterways={len(waterways)} buildings={len(buildings)} POIs={len(pois)}", flush=True)
    return {"status": "ready", **result["counts"]}


def process(region):
    slug=region["slug"]; out=ROOT/"assets"/"maps"/"bihar"/slug; out.mkdir(parents=True,exist_ok=True)
    bbox=region_bbox(region); urls=dem_urls(bbox)
    print(f"[{slug}] DEM mosaic tiles: {urls}",flush=True)
    low,high=fetch_dem(urls,bbox,out/"dem.png")
    osm_counts=fetch_osm_features(region,bbox,out/"osm_features.json")
    item=sentinel_item(bbox); props=item.get("properties",{})
    bands=[read_band(item["assets"][k]["href"],bbox) for k in ("red","green","blue")]
    rgb=np.zeros((RGB_SIZE,RGB_SIZE,3),dtype=np.uint8)
    for i,band in enumerate(bands):
        valid=np.isfinite(band)
        if int(valid.sum()) < RGB_SIZE*RGB_SIZE*.8:
            raise RuntimeError(f"{slug}: insufficient valid Sentinel pixels in band {i}")
        lo,hi=np.percentile(band[valid],[2,98])
        if hi<=lo: raise RuntimeError(f"{slug}: invalid Sentinel contrast")
        scaled=np.clip((band-lo)/(hi-lo),0,1); scaled[~valid]=0
        rgb[:,:,i]=np.round(np.power(scaled,.9)*255).astype(np.uint8)
    Image.fromarray(rgb,mode="RGB").save(out/"satellite.png",optimize=True)
    meta={"area_name":region["name"]+", Bihar, India","slug":slug,"terrain_profile":region["terrain"],
          "crs":"EPSG:4326","center_lon_lat":region["center"],"bbox_wgs84_west_south_east_north":list(bbox),
          "world_size_m":region["span_m"],
          "dem":{"dataset":"Copernicus DEM GLO-30 Public","source_urls":urls,
                 "elevation_min_m_p01":round(low,3),"elevation_max_m_p99":round(high,3),
                 "vertical_scale_m":round(high-low,3),"source_pixel_spacing":"approximately 30 m",
                 "output":"dem.png (257x257 normalized grayscale)"},
          "osm":{"dataset":"OpenStreetMap","attribution":"© OpenStreetMap contributors","status":osm_counts.get("status","unknown"),"features":osm_counts,"output":"osm_features.json"},
          "satellite":{"dataset":"Copernicus Sentinel-2 Level-2A Collection 1","catalog":STAC_URL,
                       "item_id":item.get("id"),"acquisition_datetime":props.get("datetime"),
                       "cloud_cover_percent":props.get("eo:cloud_cover"),"output":"satellite.png (1024x1024 RGB)"},
          "generated_utc":datetime.now(timezone.utc).isoformat(),
          "attribution":["Copernicus DEM: © DLR e.V. 2010–2014, Airbus Defence and Space GmbH 2014–2018, provided under COPERNICUS by the European Union and ESA.",
                         f"Satellite: © Copernicus Sentinel data {str(props.get('datetime',''))[:4]}, processed from Sentinel-2 Level-2A."],
          "terms":["https://copernicus-dem-30m.s3.amazonaws.com/readme.html","https://dataspace.copernicus.eu/",
                   "https://registry.opendata.aws/sentinel-2-l2a-cogs/"]}
    (out/"metadata.json").write_text(json.dumps(meta,indent=2)+"\n",encoding="utf-8")
    (out/"SOURCE_CREDITS.md").write_text(
        f"# {region['name']} map source record\n\n- Bounds: {bbox}\n- Map span: {region['span_m']} m\n"
        f"- DEM P01–P99: {low:.2f}–{high:.2f} m\n- DEM: {', '.join(urls)}\n"
        f"- Sentinel-2 scene: {item.get('id')} ({props.get('datetime')}); cloud {props.get('eo:cloud_cover')}%\n"
        "- OSM vector features: see osm_features.json; © OpenStreetMap contributors.\n"
        "- Attribution and terms: see metadata.json.\n",encoding="utf-8")
    print(f"[{slug}] ready: relief {high-low:.2f} m; Sentinel {item.get('id')}",flush=True)

if __name__=="__main__":
    for region in REGIONS:
        process(region)
