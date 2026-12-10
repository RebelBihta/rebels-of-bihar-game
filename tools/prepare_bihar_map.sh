#!/usr/bin/env bash
# Prepare aligned, game-sized Bihta DEM and Sentinel-2 RGB rasters.
# Requires GDAL (gdalwarp, gdal_translate). Input files are downloaded separately
# from official/open data portals; this script does not scrape map tiles.
set -euo pipefail
if [ "$#" -lt 3 ]; then
  echo "Usage: $0 input_dem.tif input_satellite_rgb.tif min_elevation_m max_elevation_m [bbox_wgs84]"
  echo "Example bbox: 84.80,25.45,84.95,25.60 (west,south,east,north)"
  exit 2
fi
DEM="$1"
SAT="$2"
MIN="$3"
MAX="$4"
BBOX="${5:-84.80,25.45,84.95,25.60}"
OUT="assets/maps/bihar"
mkdir -p "$OUT"
IFS=',' read -r WEST SOUTH EAST NORTH <<< "$BBOX"
if [ -z "$WEST" ] || [ -z "$SOUTH" ] || [ -z "$EAST" ] || [ -z "$NORTH" ]; then
  echo "Invalid WGS84 bbox. Expected west,south,east,north."
  exit 2
fi
if ! awk "BEGIN { exit !($MAX > $MIN) }"; then
  echo "Maximum elevation must be greater than minimum elevation."
  exit 2
fi
# Reproject/crop both datasets to the same WGS84 bounds and fixed pixel grid.
gdalwarp -overwrite -t_srs EPSG:4326 -te "$WEST" "$SOUTH" "$EAST" "$NORTH" -ts 257 257 -r bilinear -dstnodata "$MIN" "$DEM" "$OUT/bihta_dem_float.tif"
gdal_translate -q -ot Byte -scale "$MIN" "$MAX" 0 255 -outsize 257 257 "$OUT/bihta_dem_float.tif" "$OUT/bihta_dem.png"
gdalwarp -overwrite -t_srs EPSG:4326 -te "$WEST" "$SOUTH" "$EAST" "$NORTH" -ts 2048 2048 -r cubic -dstalpha "$SAT" "$OUT/bihta_satellite_aligned.tif"
gdal_translate -q -of PNG -b 1 -b 2 -b 3 -scale "$OUT/bihta_satellite_aligned.tif" "$OUT/bihta_satellite.png"
cat > "$OUT/SOURCE_CREDITS.md" <<EOF
# Bihta raster source record

- DEM input: $DEM
- Satellite input: $SAT
- Geographic bounds (WGS84 west,south,east,north): $BBOX
- Elevation range used for normalization: $MIN to $MAX metres
- DEM processing: GDAL warp to EPSG:4326, 257x257, bilinear; normalized to 8-bit grayscale.
- Imagery processing: GDAL warp to same bounds, 2048x2048, cubic; RGB PNG.
- Download date: FILL IN
- DEM dataset/version/provider and required attribution: FILL IN
- Satellite dataset/date/provider and required attribution: FILL IN
- License/terms URL: FILL IN
EOF
rm -f "$OUT/bihta_dem_float.tif" "$OUT/bihta_satellite_aligned.tif"
echo "Prepared $OUT/bihta_dem.png and $OUT/bihta_satellite.png"
