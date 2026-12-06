---
venue: RAL
year: 2023
repo: ctu-mrs__CTopPRM
url: https://github.com/ctu-mrs/CTopPRM
commit: 9c958a4
paper: "CTopPRM: Clustering Topological PRM for Planning Multiple Distinct Paths in 3D Environments"
languages: C++, Python
ros: none
upstream_docker: none
replication_files: CLAUDE.md, Dockerfile, docker/run_demo.sh, docker/check_paths.py
base_image: ubuntu:22.04
gpu_required: "no"
data: bundled (meshes in blender/; ESDF .npy maps generated from them at build time, ~116 MB)
demo: CTopPRM on 5 bundled scenarios (small_poles x3, poles, 1-2-1) on 3 ESDF maps; every returned path checked for start/goal endpoints and ESDF clearance > 0
run_command: docker build --progress=plain -t osrr/ctu-mrs__ctopprm:demo . && docker run --rm --name osrr_ctopprm osrr/ctu-mrs__ctopprm:demo
result: partial
result_detail: "5/5 configs PASS: small_poles 18 paths, small_poles1 1, small_poles2 4, poles 9, 1-2-1 2; all 34 paths collision-free (min clearance 0.18-0.51 m), clustering time 8-770 ms"
fixes: tclap submodule git:// URL dead -> https clone at pinned commit; flann gitman ssh URL -> GitHub tarball at pinned commit (anonymous GitHub git clones also intermittently refused on host); skipped unused agilicious dependency; dropped -march=native/ccache; pyglet<2 + libglu1-mesa for headless mesh_to_sdf/pyrender import; in-image patch so CTOPPRM_CONFIG overrides the hardcoded config in main.cpp
image_size: 1.87 GB
build_minutes: 9
work_minutes: 30
date: "2026-12-06"
---

## Summary
CTopPRM (C++17, no ROS) builds on Ubuntu 22.04 in Docker and runs CPU-only. The image builds the
pinned third-party libraries (cnpy, flann fork, tclap), compiles `main`, and generates the ESDF maps
for three of the bundled meshes with the upstream `blender/map.py` (mesh_to_sdf). The default
container command runs the planner on five bundled scenarios and checks every returned path
independently against the ESDF. All five scenarios pass. GPU not needed or used.

## Repository
- Plain Makefile project (`Makefile`, `Mk/`), sources in `src/` + `include/`; the method is in
  `topological_prm_clustering.*`; baselines (`topological_prm`, `raptor`, `pdr`) are compiled but not called by `main`.
- Dependencies: two git submodules (`lib/cnpy`, `lib/tclap-code`, the latter with a dead `git://` URL)
  and gitman (`flann` from `git@github.com:penickar/flann.git`, plus unused mesh-voxelization).
- `main.cpp` hardcodes `./config_files/1-2-1.yaml`; output CSVs go to `./prints/` (must exist).
- ESDF maps are not shipped: they are produced from the `.obj` meshes by `blender/map.py` (voxel 0.1 m).
  `arch`, `mst`, `two_rooms_two_windows` meshes referenced by some configs are not in the repo.

## Steps
1. Read README/Makefile/main.cpp/map.py. Chose Ubuntu 22.04 (upstream test platform), apt deps from README.
2. Dockerfile: libs pinned to the submodule commits (cnpy 4e8810b, tclap 3feeb7b) and flann HEAD
   (6e297f0). `make dependencies` would also build agilicious (absent, not needed) -> built cnpy/flann
   directly. Built `main` with `make CXX=g++ CXXFLAGS="-std=c++17 -O3"` (drop ccache / -march=native).
   Patched `main()` inside the image (sed) to read `CTOPPRM_CONFIG` env var. Compiles cleanly (~20 s).
3. First build: ESDF step failed. `mesh_to_sdf` imports pyrender -> pyglet 2.x ->
   `AttributeError: 'NoneType' object has no attribute 'XRenderFindVisualFormat'`; with `pyglet<2`
   then `ImportError: Library "GLU" not found` -> added `libglu1-mesa`. map.py uses
   `surface_point_method="sample", sign_method="normal"`, so no actual rendering is needed (OSMesa
   platform set anyway).
4. Rebuild failed at the git clones: `fatal: could not read Username for 'https://github.com'` from
   inside the build container (5 retries), although the host could reach the repo -> switched cnpy and
   flann to `codeload.github.com` tarballs at the same commits; tclap still cloned from SourceForge over https.
5. Full build 8m43s (load avg ~11 on 16 cores, other replications running); ESDF generation:
   small_random_columns 100^3 27 s, random_columns 201^3 59 s, 1-2-1 271^3 191 s.
6. Wrote `docker/run_demo.sh` (runs configs, per-config output folder) and `docker/check_paths.py`
   (reads ESDF .npy, trilinear interpolation, samples each path every 2 cm, checks endpoints == start/goal).

## Result
Host load during run: load average 12.0 (16 cores, shared).
```
================ [demo] config small_poles (map: blender/small_random_columns.obj.npy)
INFO main - found 563 paths
INFO main - found 221 paths after shortening
INFO main - used 14 cluster centers
INFO main - computation time clustering 0.101644
INFO main - number of paths found 18
  18/18 paths valid
...
================ [demo] config 1-2-1 (map: blender/1-2-1.obj.npy)
INFO main - found 4 paths
INFO main - used 5 cluster centers
INFO main - computation time clustering 0.0713688
INFO main - number of paths found 2
  path 0: 10 waypoints, length 38.86 m, min clearance 0.348 m, endpoints ok -> valid
  path 1: 10 waypoints, length 41.88 m, min clearance 0.339 m, endpoints ok -> valid
  2/2 paths valid
================ [demo] summary
  small_poles    paths=18 wall= 0.11s ok
  small_poles1   paths=1  wall= 0.02s ok
  small_poles2   paths=4  wall= 0.02s ok
  poles          paths=9  wall= 0.81s ok
  1-2-1          paths=2  wall= 0.15s ok
[demo] RESULT: PASS (5 configs)
```
Clustering times (tens to hundreds of ms) are in the range the paper reports for CTopPRM.

## How to reproduce
```
git clone --recurse-submodules -b osrr-replication https://github.com/OpenSourceRoboticsRepos/ctu-mrs__CTopPRM.git
cd ctu-mrs__CTopPRM
docker build --progress=plain -t osrr/ctu-mrs__ctopprm:demo .
docker run --rm --name osrr_ctopprm osrr/ctu-mrs__ctopprm:demo
docker run --rm --name osrr_ctopprm -e DEMO_CONFIGS="small_poles 1-2-1" osrr/ctu-mrs__ctopprm:demo
```
More maps at build time: `--build-arg MAPS="small_random_columns random_columns 1-2-1 building_crop"`.

## Limitations / notes
- The planner is seeded from time, so the number of distinct paths varies between runs
  (an earlier test run gave small_poles 18/small_poles1 2/small_poles2 9 paths); all were valid each time.
- Only CTopPRM (what `main` runs) was exercised; the baseline planners (TopologicalPRM, Raptor, PDR)
  and the paper's full benchmark tables were not reproduced. Blender visualisation not run (GUI).
- Path validity check uses clearance > 0; a few shortened paths have clearance below the configured
  `min_clearance` 0.3 m (min 0.18 m in the logged run), the planner enforces it on roadmap nodes, not after shortening.
- Configs referring to missing meshes (arch, mst, two_rooms_two_windows) cannot be run.
- Build logs: /data/ecervera/replication_scratch/ctu-mrs__CTopPRM/build2.log, demo.log.
- Reviewer note (result changed from success to partial): CTopPRM runs and returns multiple collision-free distinct paths on the five runnable configurations, but the paper's main claim is comparative: more distinct homotopy classes, found faster than TopologicalPRM, Raptor and PDR. The baselines and the benchmark tables were not run, so that claim was not checked.
