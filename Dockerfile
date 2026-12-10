# Stereo-NEC (ICRA 2024) — ORB-SLAM3 stereo-inertial with Normal-Epipolar-Constraint initialization.
# Ubuntu 22.04 + OpenCV 4.5.4 (apt) + Pangolin v0.8 + Ceres 1.14.0 (both built from source) + evo.
#
# Build (the CMakeLists uses -march=native, so build on the machine that runs it):
#   docker build --progress=plain -t osrr/apdowjn__stereo-nec:demo .
#
# Get EuRoC V1_02_medium in ASL format (668 MB, range-extracted from the ETH Research Collection):
#   docker/fetch_euroc.sh /path/to/euroc          # -> /path/to/euroc/V1_02_medium/mav0/...
#
# Run the headless demo (stereo-inertial SLAM on V1_02 without the Pangolin viewer; every IMU
# initialization writes results/init_traj(<kf>)imuonly.csv / viba.csv, which scripts/test_euroc.py
# evaluates (ATE / RRE vs. ground truth); prints "[demo] RESULT: PASS|FAIL"):
#   docker run --rm --name osrr_stereonec -v /path/to/euroc:/data -v /path/to/out:/out \
#       osrr/apdowjn__stereo-nec:demo
#   (env: SEQ=V1_02_medium TS=V102 MAX_FRAMES=<n, 0 = whole sequence>)
#
# Manual use:
#   docker run --rm -it -v /path/to/euroc:/data osrr/apdowjn__stereo-nec:demo bash
#   ./Examples/Stereo-Inertial/stereo_inertial_euroc Vocabulary/ORBvoc.txt \
#       Examples/Stereo-Inertial/EuRoC.yaml /data/V1_02_medium Examples/Stereo-Inertial/EuRoC_TimeStamps/V102.txt

FROM ubuntu:22.04

ENV DEBIAN_FRONTEND=noninteractive PIP_NO_CACHE_DIR=1

RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential cmake git wget ca-certificates pkg-config unzip \
        libeigen3-dev libopencv-dev libboost-serialization-dev libssl-dev \
        libgoogle-glog-dev libgflags-dev libatlas-base-dev libsuitesparse-dev \
        libgl1-mesa-dev libglew-dev libegl1-mesa-dev libwayland-dev libxkbcommon-dev wayland-protocols \
        libepoxy-dev \
        python3 python3-pip python3-dev \
    && rm -rf /var/lib/apt/lists/*

# Pangolin (linked by libStereo_NEC even when the viewer is disabled)
RUN git clone --depth 1 --branch v0.8 https://github.com/stevenlovegrove/Pangolin.git /opt/Pangolin \
    && cmake -S /opt/Pangolin -B /opt/Pangolin/build -DCMAKE_BUILD_TYPE=Release -DBUILD_EXAMPLES=OFF -DBUILD_TOOLS=OFF \
         -DBUILD_PANGOLIN_PYTHON=OFF -DBUILD_PANGOLIN_FFMPEG=OFF \
    && cmake --build /opt/Pangolin/build -j8 && cmake --install /opt/Pangolin/build && rm -rf /opt/Pangolin

# Ceres 1.14.0 (README pins it). SuiteSparse off: 1.14 FindTBB.cmake cannot parse 22.04 oneTBB headers
RUN git clone --depth 1 --branch 1.14.0 https://github.com/ceres-solver/ceres-solver.git /opt/ceres \
    && cmake -S /opt/ceres -B /opt/ceres/build -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=OFF -DBUILD_EXAMPLES=OFF \
         -DSUITESPARSE=OFF -DCXSPARSE=OFF \
    && cmake --build /opt/ceres/build -j8 && cmake --install /opt/ceres/build && rm -rf /opt/ceres && ldconfig

# Evaluation deps (scripts/test_euroc.py)
RUN pip3 install "evo==1.28.0" pandas tqdm

COPY . /stereo_nec
WORKDIR /stereo_nec

# Same steps as build.sh, with bounded parallelism
RUN set -e; for d in DBoW2 g2o Sophus; do \
        cmake -S Thirdparty/$d -B Thirdparty/$d/build -DCMAKE_BUILD_TYPE=Release && cmake --build Thirdparty/$d/build -j8; \
    done \
    && cd Vocabulary && tar -xf ORBvoc.txt.tar.gz && cd .. \
    && cmake -S . -B build -DCMAKE_BUILD_TYPE=Release && cmake --build build -j8 \
    && ldconfig

ENV LD_LIBRARY_PATH=/stereo_nec/lib:/stereo_nec/Thirdparty/DBoW2/lib:/stereo_nec/Thirdparty/g2o/lib:/usr/local/lib

CMD ["bash", "/stereo_nec/docker/run_demo.sh"]
