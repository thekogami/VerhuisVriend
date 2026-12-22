#!/usr/bin/env bash
# Builds data/osm/movers.geojson: every moving company (office=moving_company) in the
# Netherlands from the OpenStreetMap extract published by Geofabrik.
#
# Why a file instead of the live Overpass API? The public Overpass instances must not be used
# as the backend of commercial websites. A periodic extract is the policy-compliant way.
#
# Requirements: curl and osmium-tool (apt install osmium-tool / brew install osmium-tool).
# Data licence: © OpenStreetMap contributors, ODbL 1.0 (https://www.openstreetmap.org/copyright).
#
# Usage:
#   scripts/export-osm-movers.sh
#   swift run App import-companies --file data/osm/movers.geojson
set -euo pipefail

OUT_DIR="${OUT_DIR:-data/osm}"
EXTRACT_URL="${EXTRACT_URL:-https://download.geofabrik.de/europe/netherlands-latest.osm.pbf}"
PBF="$OUT_DIR/netherlands-latest.osm.pbf"

command -v osmium >/dev/null || { echo "osmium-tool is required (apt install osmium-tool)" >&2; exit 1; }
mkdir -p "$OUT_DIR"

# -z: only download when the remote file is newer than the local copy (~1.3 GB).
echo "Downloading $EXTRACT_URL ..."
curl -fL --retry 3 -z "$PBF" -o "$PBF" "$EXTRACT_URL"

echo "Filtering office=moving_company ..."
osmium tags-filter "$PBF" nwr/office=moving_company -o "$OUT_DIR/movers.osm.pbf" --overwrite

echo "Exporting GeoJSON ..."
osmium export "$OUT_DIR/movers.osm.pbf" --attributes=type,id -f geojson -o "$OUT_DIR/movers.geojson" --overwrite

echo "Done: $OUT_DIR/movers.geojson"
echo "Next: swift run App import-companies --file $OUT_DIR/movers.geojson [--dry-run]"
