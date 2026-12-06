# CLAUDE.md

## What this is
CTopPRM (Novosad, Penicka, Vonasek, RA-L 2023): Clustering Topological PRM that plans multiple
topologically distinct paths between a start and a goal in 3D environments (UAV planning). Plain C++17
(no ROS). The environment is an ESDF voxel grid (`blender/<mesh>.obj.npy`) generated from a mesh by
`blender/map.py` (Python, `mesh_to_sdf`). Blender scripts (`blender/columns*.py`) visualise results.

## Build (native, Ubuntu 22.04)
- apt deps: see README (yaml-cpp, log4cxx, eigen3, lz4, hdf5, omp, ...).
- third-party libs in `lib/`: `cnpy` and `tclap-code` (git submodules), `flann` (gitman, penickar fork).
  `make dependencies` builds cnpy, flann and agilicious (agilicious is not needed for `main`).
- `make` -> `./main`. Mk/recipe.mk adds `-O3 -march=native` and `ccache`.

## Run
- `main.cpp` hardcodes `planner_config_file = "./config_files/1-2-1.yaml"`; command-line flags
  (`--output_folder`, `--start_p`, `--goal_p`, `--map`) are parsed but `--map` is ignored afterwards.
- `./prints/` must exist (output folder). Output: one CSV per path
  `roadmap_clustering_roadmap_shortened_unique_path0_<i>.csv` (rows = segment `x1,y1,z1,x2,y2,z2`),
  plus timing/length/num CSVs at `<output_folder><config path>method_clustering_*.csv`.
- ESDF map: `python3 blender/map.py blender/<mesh>.obj` (voxel 0.1 m; writes `<mesh>.obj.npy`).

## Architecture
- `src/topological_prm_clustering.cpp` / `include/topological_prm_clustering.hpp`: the CTopPRM method
  (PRM sampling, clustering of the roadmap, cluster-graph connections, distinct path extraction,
  shortening, removal of equivalent paths). `PRINT` macro dumps intermediate roadmaps for Blender.
- `topological_prm.*`, `raptor.*`, `pdr.*`: baseline methods from the paper comparison.
- `esdf_map.*` / `base_map.*`: ESDF loading (cnpy) and clearance/collision queries.
- `config_files/*.yaml`: per-scenario start/goal, map, sampling bounds, clustering parameters.

## Docker (replication)
- `Dockerfile` (Ubuntu 22.04, CPU only): builds cnpy/flann/tclap at the pinned commits over https,
  patches `main.cpp` inside the image so `CTOPPRM_CONFIG` overrides the config, builds `main`,
  and bakes ESDF maps (`ARG MAPS`, default `small_random_columns random_columns 1-2-1`).
- `docker/run_demo.sh` (default CMD): runs CTopPRM on several configs, validates each path with
  `docker/check_paths.py` (endpoints, ESDF clearance > 0 sampled every 2 cm), prints
  `[demo] RESULT: PASS|FAIL`. Select configs with `-e DEMO_CONFIGS="small_poles 1-2-1"`.
- `docker build --progress=plain -t osrr/ctu-mrs__ctopprm:demo . && docker run --rm --name osrr_ctopprm osrr/ctu-mrs__ctopprm:demo`
