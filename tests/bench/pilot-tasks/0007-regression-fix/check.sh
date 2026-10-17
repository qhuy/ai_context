#!/bin/bash
set -euo pipefail
support_dir="${BENCH_SUPPORT_DIR:-$BENCH_TASK_DIR/../..}"
exec python3 "$support_dir/pilot_case.py" check "$BENCH_TASK_ID"
