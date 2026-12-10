---
venue: ICRA
year: 2024
repo: ApdowJN__Stereo-NEC
url: https://github.com/ApdowJN/Stereo-NEC
commit: c08452f
paper: "Stereo-NEC: Enhancing Stereo Visual-Inertial SLAM Initialization with Normal Epipolar Constraints"
languages: C++, Python
ros: none
upstream_docker: none
replication_files: Dockerfile, docker/run_demo.sh, docker/fetch_euroc.sh, docker/remote_zip.py
base_image: ubuntu:22.04
gpu_required: "no"
data: downloaded EuRoC MAV V1_02_medium ASL zip (668 MB, range-extracted from the ETH Research Collection vicon_room1.zip)
demo: headless stereo-inertial ORB-SLAM3+Stereo-NEC on EuRoC V1_02_medium (1710 frames, no viewer); 30 IMU initializations evaluated with the repo's scripts/test_euroc.py (ATE/RRE vs. ground truth)
run_command: docker build --progress=plain -t osrr/apdowjn__stereo-nec:demo . && docker/fetch_euroc.sh /path/euroc && docker run --rm --name osrr_stereonec -v /path/euroc:/data -v /path/out:/out osrr/apdowjn__stereo-nec:demo
result: success
result_detail: "EuRoC V1_02: 30/30 initializations (2.3 s windows; NEC gyro bias ~185 ms, MAP 0.8 ms, 3-DoF BA 9 ms); init ATE mean 0.021 m w/o VIBA / 0.014 m w/ VIBA, RRE mean 0.19 / 0.17 deg; RESULT: PASS"
fixes: dead ETH EuRoC URLs -> range-extract V1_02_medium.zip from ETH Research Collection; Ceres 1.14 FindTBB fails with 22.04 oneTBB -> build Ceres without SuiteSparse/CXSparse; build.sh unbounded make -j -> -j8
image_size: 2.78 GB
build_minutes: 8
work_minutes: 60
date: "2026-12-05"
---

## Summary

Stereo-NEC is ORB-SLAM3 v1.0 (stereo-inertial EuRoC example only) with a new IMU initialization:
gyroscope bias from normal epipolar constraints (Ceres), inertial-only MAP, 3-DoF translation-only BA
with IMU-integrated rotation, then joint VI-BA. The fork resets the map after every initialization, so
a sequence yields many initialization windows, each saved as `results/init_traj(<kf>)imuonly.csv` and
`...viba.csv`; `scripts/test_euroc.py` evaluates them against ground truth. The Docker image builds the
repo unmodified and runs EuRoC V1_02_medium headless (the example already disables the viewer):
30 initializations, all succeeded, mean init-window ATE 0.014 m / RRE 0.17 deg after VI-BA.

## Repository

- C++14, CMake; deps OpenCV >= 4.4, Eigen3, Pangolin (linked even without viewer), Ceres 1.14.0,
  Boost serialization, OpenSSL; Thirdparty DBoW2, g2o, Sophus; ORB vocabulary bundled (tar.gz).
- No Dockerfile; `.gitignore` ignores `*Dockerfile` (so the added Dockerfile does not show in git status).
- Only a version for the EuRoC stereo-inertial example is released ("comprehensive" product version not released).

## Steps

1. Read README, CMakeLists, `build.sh`, `stereo_inertial_euroc.cc`, `LocalMapping::InitializeIMU`, `scripts/test_euroc.py`.
   The example constructs `System(..., IMU_STEREO, false)`: no viewer, so no Xvfb needed.
2. Data: `scripts/download_euroc_dataset.sh` uses `robotics.ethz.ch/~asl-datasets` (connection fails, server gone).
   EuRoC is now in the ETH Research Collection as a 6 GB `vicon_room1.zip`; reusing the ranged-HTTP zip
   reader from an earlier replication (VI-MEAN), `docker/fetch_euroc.sh` extracts only
   `vicon_room1/V1_02_medium/V1_02_medium.zip` (668 MB, ASL format) and unpacks it. ~5 min.
3. Dockerfile (Ubuntu 22.04, apt OpenCV 4.5.4; Ubuntu 20.04's OpenCV 4.2 fails `find_package(OpenCV 4.4)`),
   Pangolin v0.8 from source, Ceres 1.14.0 from source. First build failed:
   `CMake Error at cmake/FindTBB.cmake:224 ... /usr/include/tbb/tbb_stddef.h` (Ceres 1.14 vs oneTBB, via SuiteSparse).
   Fixed with `-DSUITESPARSE=OFF -DCXSPARSE=OFF` (README marks SuiteSparse optional). Second build OK
   (repo compile ~5 min, warnings only). evo 1.28.0 + pandas + tqdm for the evaluation script.
4. `docker/run_demo.sh`: runs the sequence (real-time paced, ~95 s), summarizes per-init timing from the log,
   runs `scripts/test_euroc.py`, PASS if SLAM exits 0, init CSVs exist and mean VIBA ATE < 0.5 m.
   Run 1: PASS; an extra full-trajectory ATE step failed (no matching timestamps): `CameraTrajectory.txt`
   holds only the last map after the final reset (9-21 poses), so it is not meaningful in this fork; step removed.
5. Final run (after rebuild): PASS.

## Result

```
[demo] sequence V1_02_medium, 1710 stereo frames
[demo] SLAM exit code 0, wall time 94 s
[demo] initializations: 30 imu-only csv, 30 viba csv
[demo] gyro-bias (NEC): n=30 mean 185.43 ms, median 184.42 ms
[demo] bias/g/vel MAP: n=30 mean 0.77 ms, median 0.78 ms
[demo] 3-DoF translation BA: n=30 mean 9.46 ms, median 9.26 ms
[demo] init window length (mTinit): n=30 mean 2.29 s
ATE of W/O VIBA   Mean: 0.02145  Median: 0.01371  std: 0.02232
RRE of W/O VIBA   Mean: 0.19284  Median: 0.09496  std: 0.18815
ATE of W/ VIBA    Mean: 0.01353  Median: 0.00624  Min: 0.00146
RRE of W/ VIBA    Mean: 0.16528  Median: 0.07670  Min: 0.01958
[demo] RESULT: PASS
```
Run 1 gave similar values (ATE 0.0146 / 0.0095 m, RRE 0.164 / 0.139 deg): multithreaded SLAM is not deterministic.

## How to reproduce

```
git clone -b osrr-replication https://github.com/OpenSourceRoboticsRepos/ApdowJN__Stereo-NEC.git
cd ApdowJN__Stereo-NEC
docker build --progress=plain -t osrr/apdowjn__stereo-nec:demo .
docker/fetch_euroc.sh $PWD/data
docker run --rm --name osrr_stereonec -v $PWD/data:/data \
    -v $PWD/out:/out osrr/apdowjn__stereo-nec:demo
```
Env options: `SEQ`, `TS` (timestamp file name, e.g. V102), `MAX_FRAMES`.

## Limitations / notes

- One sequence (V1_02_medium) instead of all 11 EuRoC sequences; numbers are not directly comparable to the paper's tables
  (which aggregate over sequences and compare against ORB-SLAM3); the ORB-SLAM3 baseline would require editing
  `InitializeIMU(..., isUsed)` in the source (the repo's `evaluate_init_euroc.sh` evaluates the same folder twice).
- CMake uses `-march=native`: the image must be built on the machine that runs it.
- CPU only; no GPU used or needed.
