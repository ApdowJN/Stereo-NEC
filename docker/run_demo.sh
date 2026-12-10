#!/bin/bash
# Headless Stereo-NEC demo: stereo-inertial SLAM on one EuRoC sequence (ASL format under /data),
# viewer disabled (the example already constructs System with bUseViewer=false).
# Every IMU initialization (Stereo-NEC gyro-bias estimator + MAP + 3-DoF translation BA, then VI-BA)
# writes results/init_traj(<kf>)imuonly.csv and ...viba.csv; scripts/test_euroc.py evaluates them.
set -o pipefail
SEQ=${SEQ:-V1_02_medium}
TS=${TS:-V102}
DATA=${DATA:-/data}
OUT=${OUT:-/out}
MAX_FRAMES=${MAX_FRAMES:-0}
cd /stereo_nec
mkdir -p "$OUT"; rm -rf results; mkdir -p results/stereo_inertial
GT="$DATA/$SEQ/mav0/state_groundtruth_estimate0/data.csv"
if [ ! -f "$GT" ]; then echo "[demo] missing $GT (run docker/fetch_euroc.sh <dir> and mount it at /data)"; echo "[demo] RESULT: FAIL"; exit 1; fi
TSF=Examples/Stereo-Inertial/EuRoC_TimeStamps/$TS.txt
if [ "$MAX_FRAMES" -gt 0 ]; then head -n "$MAX_FRAMES" "$TSF" > /tmp/ts.txt; TSF=/tmp/ts.txt; fi
echo "[demo] sequence $SEQ, $(wc -l < $TSF) stereo frames"
T0=$(date +%s)
./Examples/Stereo-Inertial/stereo_inertial_euroc Vocabulary/ORBvoc.txt Examples/Stereo-Inertial/EuRoC.yaml \
    "$DATA/$SEQ" "$TSF" 2>&1 | tee "$OUT/slam.log"
RC=$?
echo "[demo] SLAM exit code $RC, wall time $(( $(date +%s) - T0 )) s"
cp -f CameraTrajectory.txt KeyFrameTrajectory.txt "$OUT/" 2>/dev/null
mkdir -p "$OUT/results"; cp -f results/*.csv "$OUT/results/" 2>/dev/null

NIMU=$(ls results/*imuonly.csv 2>/dev/null | wc -l)
NVIBA=$(ls results/*viba.csv 2>/dev/null | wc -l)
echo "[demo] initializations: $NIMU imu-only csv, $NVIBA viba csv"
echo "[demo] first initialization:"
grep -m1 "mTinit" "$OUT/slam.log"
grep -m1 "\[Ours\] Estimate gyroscope bias takes" "$OUT/slam.log"
grep -m1 "\[Ours\] Estimate bias, g, vecl takes" "$OUT/slam.log"
grep -m1 "\[Ours\] Integrate rotation and optimize translation only takes" "$OUT/slam.log"
python3 - "$OUT/slam.log" <<'PY'
import re,sys,statistics as st
t=open(sys.argv[1],errors='ignore').read()
for k,p in [("gyro-bias (NEC)",r"\[Ours\] Estimate gyroscope bias takes: ([\d.]+)"),("bias/g/vel MAP",r"\[Ours\] Estimate bias, g, vecl takes: ([\d.]+)"),("3-DoF translation BA",r"\[Ours\] Integrate rotation and optimize translation only takes: ([\d.]+)")]:
    v=[float(x) for x in re.findall(p,t)]
    if v: print(f"[demo] {k}: n={len(v)} mean {st.mean(v):.2f} ms, median {st.median(v):.2f} ms")
v=[float(x) for x in re.findall(r"mTinit: ([\d.]+)",t)]
if v: print(f"[demo] init window length (mTinit): n={len(v)} mean {st.mean(v):.2f} s")
PY

ATE_OK=0
if [ "$NIMU" -gt 0 ] && [ "$NVIBA" -gt 0 ]; then
  echo "[demo] ---- scripts/test_euroc.py (ATE/RRE of the initialization windows) ----"
  python3 scripts/test_euroc.py --est_folder_path=results/ --gt="$GT" 2>&1 | grep -v Warning | tee "$OUT/test_euroc.txt"
  VIBA_ATE=$(awk '/ATE of W\/ VIBA/{f=1;next} f&&/Mean:/{print $2; exit}' "$OUT/test_euroc.txt")
  IMU_ATE=$(awk '/ATE of W\/O VIBA/{f=1;next} f&&/Mean:/{print $2; exit}' "$OUT/test_euroc.txt")
  echo "[demo] mean init ATE: w/o VIBA $IMU_ATE m, w/ VIBA $VIBA_ATE m"
  python3 -c "import sys,math; a=float(sys.argv[1]); sys.exit(0 if math.isfinite(a) and a<0.5 else 1)" "$VIBA_ATE" && ATE_OK=1
fi
# The fork flags the map as bad and resets it after every initialization (to evaluate many
# windows per sequence), so CameraTrajectory.txt only holds the last short map: not an ATE target.
echo "[demo] CameraTrajectory.txt (last map after the final reset): $(wc -l < CameraTrajectory.txt 2>/dev/null || echo 0) poses"
if [ $RC -eq 0 ] && [ $ATE_OK -eq 1 ]; then echo "[demo] RESULT: PASS"; else echo "[demo] RESULT: FAIL"; exit 1; fi
