#!/usr/bin/env bash
# Test the same game rules and assets locally and before desktop exports.
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
godot_bin=${GODOT_BIN:-godot}
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
run_checked() {
  local log="$scratch/godot.log"
  if ! "$@" >"$log" 2>&1 || grep -Eq 'SCRIPT ERROR:|^ERROR:' "$log"; then
    cat "$log" >&2
    exit 1
  fi
}
run_checked "$godot_bin" --headless --import
suites=(rules controls commands nations personalities fairness profiles audio art world campaign lan teams balance encounters tournament duel)
if (( $# )); then suites=("$@"); fi
for suite in "${suites[@]}"; do
  printf 'Testing %s\n' "$suite"
  run_checked env XDG_DATA_HOME="$scratch/$suite" "$godot_bin" --headless --script "tests/$suite.gd"
done
echo "All ${#suites[@]} test scripts passed."
