#!/usr/bin/env bash
# Runs the ARINC 429 simulations with Icarus Verilog and fails if any of them fail.
# Usage: ./run_tests.sh [tx|rx|controller|fault-baseline|fault-directed|fault-random|all]
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
ROOT=$PWD
OUT=${OUT:-$ROOT/build}
mkdir -p "$OUT"

# The sources start with a UTF-8 byte-order mark. Simulate clean copies so that
# every Icarus version reads them the same way; the originals are not changed.
SRC=$OUT/src
mkdir -p "$SRC"
for f in "$ROOT"/*.v; do sed '1s/^\xEF\xBB\xBF//' "$f" > "$SRC/$(basename "$f")"; done

RTL="arinc429_tx.v arinc429_rx.v arinc429_controller.v"

simulate() { # name, "source files", simulator arguments...
  local name=$1 files=$2; shift 2
  local dir=$OUT/$name
  mkdir -p "$dir"
  # shellcheck disable=SC2086
  (cd "$SRC" && iverilog -g2001 -o "$dir/sim.vvp" $files)
  (cd "$dir" && vvp sim.vvp "$@" > run.log 2>&1) || { tail -40 "$dir/run.log"; echo "$name: simulator error"; return 1; }
  # $finish exits 0 even when a test fails, so the verdict has to come from the log.
  if grep -q '^OVERALL RESULT = PASS' "$dir/run.log" && ! grep -qE '^FAIL|: FAIL|INTEGRITY FAIL|RESULT = FAIL' "$dir/run.log"; then
    grep -E '^(Total tests|Passed|Failed) ' "$dir/run.log" || true
    echo "$name: PASS"
  else
    grep -nE 'FAIL' "$dir/run.log" | head -40 || true
    tail -30 "$dir/run.log"
    echo "$name: FAIL"; return 1
  fi
}

fault() { # name, simulator arguments...
  local name=$1; shift
  simulate "$name" "$RTL arinc429_fault_injector.v tb_arinc429_fault_injection.v" "$@"
}

run() {
  case $1 in
    tx)             simulate tx "arinc429_tx.v tb_arinc429_tx_review1_fix.v" ;;
    rx)             simulate rx "arinc429_rx.v tb_arinc429_rx_review1_fix.v" ;;
    controller)     simulate controller "$RTL tb_arinc429_controller_review1_fix.v" ;;
    fault-baseline) fault fault-baseline +MODE=0 ;;
    fault-directed) fault fault-directed +MODE=2 ;;
    fault-random)
      # Two runs with one seed must match exactly; a different seed must not.
      fault seed42-a +MODE=1 +SEED=42 +TESTS=12
      fault seed42-b +MODE=1 +SEED=42 +TESTS=12
      fault seed7    +MODE=1 +SEED=7  +TESTS=12
      cmp "$OUT/seed42-a/run.log" "$OUT/seed42-b/run.log" || { echo "fault-random: same seed gave different results"; return 1; }
      if cmp -s "$OUT/seed42-a/run.log" "$OUT/seed7/run.log"; then echo "fault-random: seed has no effect"; return 1; fi
      echo "fault-random: PASS (seed 42 reproducible)" ;;
    *) echo "unknown test: $1"; return 2 ;;
  esac
}

if [ "${1:-all}" = all ]; then
  for t in tx rx controller fault-baseline fault-directed fault-random; do run "$t"; done
else
  run "$1"
fi
