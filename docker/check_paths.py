#!/usr/bin/env python3
"""Validate CTopPRM output paths for one config: endpoints match start/goal, every path is
collision-free w.r.t. the ESDF map (sampled every 2 cm, trilinear interpolation like esdf_map.cpp),
and report lengths. Exit 0 if >=1 valid path."""
import glob, sys
import numpy as np
import yaml

cfg_file, out_dir = sys.argv[1], sys.argv[2]
cfg = yaml.safe_load(open(cfg_file))
start, goal = np.array(cfg["start"]["position"], float), np.array(cfg["end"]["position"], float)
with open(cfg["map"], "rb") as f:
    vox = np.load(f); centroid = np.load(f); extents = np.load(f); np.load(f)
n = vox.shape[0]; max_ext = float(np.max(extents))
mn = centroid - max_ext / 2.0
dp = max_ext / (n - 1)

def clearance(p):
    ijk = np.clip((p - mn) / dp, 0, n - 1 - 1e-9)
    i0 = np.floor(ijk).astype(int); t = ijk - i0
    c = 0.0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (t[0] if dx else 1 - t[0]) * (t[1] if dy else 1 - t[1]) * (t[2] if dz else 1 - t[2])
                c += w * vox[i0[0] + dx, i0[1] + dy, i0[2] + dz]
    return c

files = sorted(glob.glob(out_dir + "/roadmap_clustering_roadmap_shortened_unique_path0_*.csv"))
ok = 0
for fn in files:
    seg = np.loadtxt(fn, delimiter=",", ndmin=2)
    pts = np.vstack([seg[:, :3], seg[-1:, 3:]])
    length = float(np.sum(np.linalg.norm(pts[1:] - pts[:-1], axis=1)))
    ends_ok = np.linalg.norm(pts[0] - start) < 1e-3 and np.linalg.norm(pts[-1] - goal) < 1e-3
    minc = np.inf
    for a, b in zip(pts[:-1], pts[1:]):
        k = max(2, int(np.linalg.norm(b - a) / 0.02))
        for s in np.linspace(0, 1, k):
            minc = min(minc, clearance(a + s * (b - a)))
    valid = ends_ok and minc > 0.0
    ok += valid
    print(f"  path {fn.rsplit('_',1)[-1][:-4]}: {len(pts)} waypoints, length {length:.2f} m, "
          f"min clearance {minc:.3f} m, endpoints {'ok' if ends_ok else 'WRONG'} -> {'valid' if valid else 'INVALID'}")
print(f"  {ok}/{len(files)} paths valid")
sys.exit(0 if ok >= 1 and ok == len(files) else 1)
