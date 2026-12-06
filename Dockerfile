# CTopPRM (RAL 2023) - Clustering Topological PRM for planning multiple distinct paths in 3D.
# CPU-only replication image (Ubuntu 22.04, the upstream development platform).
#
# Build:
#   docker build --progress=plain -t osrr/ctu-mrs__ctopprm:demo .
#   (optional) --build-arg MAPS="small_random_columns random_columns 1-2-1"  ESDF maps baked at build time
#
# Run the headless demo (CTopPRM on the bundled maps; prints "[demo] RESULT: PASS|FAIL"):
#   docker run --rm --name osrr_ctopprm osrr/ctu-mrs__ctopprm:demo
#   docker run --rm --name osrr_ctopprm -e DEMO_CONFIGS="small_poles1 1-2-1" osrr/ctu-mrs__ctopprm:demo
#
# Run the planner on one config (upstream hardcodes the config in main.cpp; the image patches main
# so CTOPPRM_CONFIG overrides it). Results land in ./prints/ (paths as CSV segments):
#   docker run --rm -it osrr/ctu-mrs__ctopprm:demo bash -c \
#       'mkdir -p prints/config_files && CTOPPRM_CONFIG=./config_files/small_poles.yaml ./main'
#
# Create an ESDF map (.obj.npy) from another mesh:
#   docker run --rm -v $PWD/blender:/ctopprm/blender osrr/ctu-mrs__ctopprm:demo python3 blender/map.py blender/<mesh>.obj
#
# Notes: cnpy/flann are fetched as GitHub tarballs at pinned commits (gitman.yml uses an ssh URL;
# anonymous git clones from GitHub were intermittently refused on the build host); the tclap submodule uses a dead
# git:// URL so it is cloned over https at the pinned commit; the agilicious dependency in
# "make dependencies" is unused by the main target and skipped; -march=native is dropped;
# mesh_to_sdf imports pyrender -> pyglet, which needs pyglet<2 and libGLU in a headless container.

FROM ubuntu:22.04

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

ENV DEBIAN_FRONTEND=noninteractive PIP_NO_CACHE_DIR=1 PYOPENGL_PLATFORM=osmesa

RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential cmake pkg-config git curl ca-certificates zlib1g-dev libomp-dev libyaml-cpp-dev \
        libhdf5-dev libgtest-dev liblz4-dev liblog4cxx-dev libeigen3-dev \
        python3 python3-dev python3-pip python3-wheel python3-yaml libosmesa6 libgl1 libglu1-mesa \
    && rm -rf /var/lib/apt/lists/*

# Python deps for the mesh -> ESDF converter (blender/map.py), versions as in the README
RUN pip3 install "setuptools~=57.5.0" wheel && \
    pip3 install "numpy<2" scikit-learn pyopengl==3.1.0 "pyglet<2" trimesh matplotlib mesh_to_sdf

# Third-party libs (pinned to the submodule commits / gitman master as of the paper)
WORKDIR /ctopprm
RUN gh() { mkdir -p "$2" && curl -fsSL --retry 5 --retry-delay 10 "https://codeload.github.com/$1/tar.gz/$3" | tar xz --strip-components=1 -C "$2"; }; \
    gh rogersce/cnpy lib/cnpy 4e8810b1a8637695171ed346ce68f6984e585ef4 && \
    gh penickar/flann lib/flann 6e297f0118e961c7f5afe41b9b4eae1a78cd3fe1 && \
    for i in 1 2 3; do rm -rf lib/tclap-code; git clone https://git.code.sf.net/p/tclap/code lib/tclap-code && break; sleep 15; done && \
    git -C lib/tclap-code checkout 3feeb7b2499b37d9cb80890cadaf7c905a9a50c6
RUN cd lib/cnpy && mkdir -p build && cd build && cmake .. -DCMAKE_INSTALL_PREFIX=../install && make -j3 && make install
RUN cd lib/flann && mkdir -p build && cd build && \
    cmake .. -DCMAKE_INSTALL_PREFIX=../install -DBUILD_EXAMPLES=OFF -DBUILD_TESTS=OFF -DBUILD_DOC=OFF \
             -DBUILD_MATLAB_BINDINGS=OFF -DBUILD_PYTHON_BINDINGS=OFF && \
    make -j3 && make install

COPY Makefile ./
COPY Mk Mk
COPY include include
COPY src src
COPY config_files config_files
COPY blender blender
COPY docker docker

# Let CTOPPRM_CONFIG override the config file hardcoded in main.cpp (patched inside the image only)
RUN sed -i 's|^  startLogger("main");|  if (const char *c = std::getenv("CTOPPRM_CONFIG")) planner_config_file = c;\n  startLogger("main");|' src/main.cpp && \
    grep -n CTOPPRM_CONFIG src/main.cpp && \
    make -j3 CXX=g++ CXXFLAGS="-std=c++17 -O3" main

ARG MAPS="small_random_columns random_columns 1-2-1"
RUN for m in $MAPS; do echo "== ESDF $m"; python3 blender/map.py blender/$m.obj | grep -E "voxel_resolution|tim it took|saved"; done && ls -la blender/*.npy

RUN mkdir -p prints

CMD ["bash", "/ctopprm/docker/run_demo.sh"]
