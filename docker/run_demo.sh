#!/usr/bin/env bash
# Headless CTopPRM demo: run the planner on bundled maps/configs, validate every returned path.
set -u
cd /ctopprm
CONFIGS=${DEMO_CONFIGS:-"small_poles small_poles1 small_poles2 poles 1-2-1"}
pass=0; fail=0; summary=""
for c in $CONFIGS; do
  cfg=./config_files/$c.yaml
  out=/tmp/out_$c/
  rm -rf "$out"; mkdir -p "$out/config_files"
  echo "================ [demo] config $c ($(grep '^map:' $cfg))"
  t0=$(date +%s.%N)
  CTOPPRM_CONFIG=$cfg ./main --output_folder "$out" 2>&1 | grep -v "^removing\|^/tmp/\|roadmap$" | tail -n 5
  t1=$(date +%s.%N)
  if python3 docker/check_paths.py "$cfg" "$out"; then pass=$((pass+1)); r=ok; else fail=$((fail+1)); r=FAIL; fi
  n=$(ls $out/roadmap_clustering_roadmap_shortened_unique_path0_*.csv 2>/dev/null | wc -l)
  summary+="$(printf '  %-14s paths=%-2s wall=%5.2fs %s' $c $n $(awk "BEGIN{print $t1-$t0}") $r)\n"
done
echo "================ [demo] summary"
printf "$summary"
if [ $fail -eq 0 ] && [ $pass -gt 0 ]; then echo "[demo] RESULT: PASS ($pass configs)"; exit 0
else echo "[demo] RESULT: FAIL ($fail of $((pass+fail)) configs failed)"; exit 1; fi
