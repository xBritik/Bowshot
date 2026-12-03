#!/bin/bash
# run_ballast.sh GB OUT CONFIGS ROUTES RUNS: holds GB gigabytes of memory (ballast.py) while run_battery.py runs, then lets it go.
# Example: dm/tools/perf/battery/run_ballast.sh 5 ~/perf-lowmem/out_ballast5 dm/tools/perf/battery/configs_lowmem_ballast.tsv plain-run,village-camera 1
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
GB="$1"; OUT="$2"; CONFIGS="$3"; ROUTES="$4"; RUNS="$5"
rm -f /tmp/ballast.stop
python3 "$HERE/ballast.py" "$GB" 14400 &
BP=$!
sleep 40   # the ballast fills its memory
caffeinate -i python3 "$HERE/run_battery.py" "$OUT" "$CONFIGS" "$ROUTES" "$RUNS"
touch /tmp/ballast.stop
wait $BP
