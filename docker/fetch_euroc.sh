#!/bin/bash
# Fetch EuRoC MAV V1_02_medium in ASL format (V1_02_medium.zip, 668 MB) into ${1:-./Dataset/EuRoC}
# and unpack it to <out>/V1_02_medium/mav0/...
# The old ETH server used by scripts/download_euroc_dataset.sh (robotics.ethz.ch/~asl-datasets)
# is gone; EuRoC now lives in the ETH Research Collection (DOI 10.3929/ethz-b-000690084) only as
# one 6 GB vicon_room1.zip. remote_zip.py extracts just the inner ASL zip with HTTP range requests.
set -e
OUT=${1:-Dataset/EuRoC}
mkdir -p "$OUT"
URL="https://www.research-collection.ethz.ch/server/api/core/bitstreams/02ecda9a-298f-498b-970c-b7c44334d880/content"
SIZE=6042263426
if [ -s "$OUT/V1_02_medium/mav0/state_groundtruth_estimate0/data.csv" ]; then echo "already present: $OUT/V1_02_medium"; exit 0; fi
if [ ! -s "$OUT/V1_02_medium.zip" ]; then
  python3 -I "$(dirname "$0")/remote_zip.py" "$URL" $SIZE vicon_room1/V1_02_medium/V1_02_medium.zip "$OUT/V1_02_medium.zip.part"
  mv "$OUT/V1_02_medium.zip.part" "$OUT/V1_02_medium.zip"
fi
mkdir -p "$OUT/V1_02_medium"
python3 -I -c "import zipfile,sys; zipfile.ZipFile(sys.argv[1]).extractall(sys.argv[2])" "$OUT/V1_02_medium.zip" "$OUT/V1_02_medium"
rm -rf "$OUT/V1_02_medium/__MACOSX"
ls "$OUT/V1_02_medium/mav0"
