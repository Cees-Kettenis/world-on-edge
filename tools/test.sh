#!/usr/bin/env bash
# Test the same game rules and assets locally and before desktop exports.
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
godot_bin=${GODOT_BIN:-godot}
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
run_checked() {
  local log="$scratch/godot-$BASHPID.log"
  if ! "$@" >"$log" 2>&1 || grep -Eq 'SCRIPT ERROR:|^ERROR:' "$log"; then
    cat "$log" >&2
    exit 1
  fi
}
run_checked "$godot_bin" --headless --import
run_suites() {
  local suite
  for suite in "$@"; do
    printf 'Testing %s\n' "$suite"
    run_checked env XDG_DATA_HOME="$scratch/$suite" "$godot_bin" --headless --script "tests/$suite.gd"
  done
}
if (( $# )); then
  suites=("$@")
  run_suites "${suites[@]}"
else
  suites=(rules controls commands large_battle nations personalities fairness profiles checkpoint audio art world campaign operations lan teams balance encounters tournament)
  # The full-length duels dominate build time. Give each process its own
  # save directory and log, and wait for all of them before cleaning up.
  workers=()
  run_suites "${suites[@]}" &
  workers+=("$!")
  suites+=(duel)
  echo "Testing duel"
  parts=3
  for ((part=0; part<parts; part++)); do
    run_checked env XDG_DATA_HOME="$scratch/duel-$part" "$godot_bin" --headless \
      --script tests/duel.gd -- "$part" "$parts" &
    workers+=("$!")
  done
  status=0
  for pid in "${workers[@]}"; do
    wait "$pid" || status=1
  done
  if (( status )); then exit 1; fi
fi
echo "All ${#suites[@]} test scripts passed."
