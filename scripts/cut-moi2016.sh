#!/usr/bin/env bash
# Reproduce data/moi2016/, the fill layer, from the 2016 MOI 20 m DTM.
#
# 內政部 no longer lists the 2016 edition. This uses the copy kept by the Rudy
# Map contour project, pinned to a commit and checked against recorded digests.
# Every edition since 2018 leaves one inland block out; the cut is that block's
# bounding box and nothing else. It is a cut only: no reprojection,
# resampling or change of value.
#
# The whole 2016 raster cannot be layered in: its sea is 0 rather than NoData,
# so it would turn "no value" over the sea and along the coast into 0 m. The box
# is all land, and this script refuses a cut holding 0 m or below.
#
# Needs GDAL and bsdtar (macOS's tar) or 7-Zip. The output's bytes can depend on
# the GDAL version, so compare the band checksum it prints with README.md
# rather than the SHA-256.
#
#   usage: cut-moi2016.sh <work-dir> <out-dir>

set -euo pipefail

WORK="${1:?usage: cut-moi2016.sh <work-dir> <out-dir>}"
OUT="${2:?usage: cut-moi2016.sh <work-dir> <out-dir>}"

COMMIT=96ac79a8f5844863cf8c21413ab1c3cbaa6a3119
BASE="https://raw.githubusercontent.com/alpha-rudy/taiwan-contour/$COMMIT/moi-2016"
# west south east north, WGS84
BOX=(120.99 24.43 121.17 24.58)

sha() { shasum -a 256 "$1" | cut -d' ' -f1; }
want() {
    local got; got=$(sha "$1")
    [ "$got" = "$2" ] || { echo "$1: sha256 $got, expected $2" >&2; exit 1; }
}

mkdir -p "$WORK" "$OUT"
cd "$WORK"
for part in 001:ebb73f12c66b3e9d071b7f5a8ad5449867a1537c3f05c01c205e1ef1a135d38c \
            002:519ab35f16d9f5efac8a06f7a1a93eb38d0e3dc5b201689b529032b5ddfc2b13; do
    n=${part%%:*}
    [ -f "dem_20m.7z.$n" ] || curl -fsSL -o "dem_20m.7z.$n" "$BASE/dem_20m.7z.$n"
    want "dem_20m.7z.$n" "${part#*:}"
done
cat dem_20m.7z.001 dem_20m.7z.002 > dem_20m.7z
if command -v bsdtar >/dev/null; then bsdtar -xf dem_20m.7z dem_20m.tif dem_20m.tfw
else 7z x -y dem_20m.7z dem_20m.tif dem_20m.tfw >/dev/null; fi
want dem_20m.tif 8dba195ee10138028b39c433e8cabcb1ff442ab27b615deb7fff4eb295462ade
want dem_20m.tfw cac81de333ffbc49ed879f0aadb885ee606511a2a05ff788bf7c0f087965e30e
cd - >/dev/null

CUT="$OUT/moi2016_cut.tif"
[ ! -e "$CUT" ] || { echo "$CUT exists; refusing to overwrite" >&2; exit 1; }
GDAL_PAM_ENABLED=NO gdal_translate -q \
    -projwin "${BOX[0]}" "${BOX[3]}" "${BOX[2]}" "${BOX[1]}" -projwin_srs EPSG:4326 \
    -co TFW=YES "$WORK/dem_20m.tif" "$CUT"

lowest=$(gdalinfo -mm "$CUT" | sed -n 's/.*Computed Min\/Max=\([-0-9.]*\),.*/\1/p')
if awk -v v="$lowest" 'BEGIN{exit !(v<=0)}'; then
    rm -f "$CUT" "${CUT%.tif}.tfw"
    echo "the cut holds ${lowest} m: the box reaches the 2016 sea" >&2
    exit 1
fi
gdalinfo -checksum "$CUT" | grep -E 'Size is|Checksum='
sha "$CUT"; sha "${CUT%.tif}.tfw"
