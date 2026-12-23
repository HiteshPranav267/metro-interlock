#!/usr/bin/env bash
# Runs every formal check and writes formal/results/summary.txt.
# Run in Linux (WSL) with SymbiYosys on the PATH:   bash formal/run.sh
#
# The good design must pass everything. Each bug must fail, with the rule named in the list below.
# Work files go to $BUILD. Three jobs run at a time.
set -uo pipefail
cd "$(dirname "$0")/.."
BUILD=${BUILD:-$HOME/ece-work/metro/formal}
rm -rf "$BUILD"; mkdir -p "$BUILD" "${VCD:=$HOME/ece-work/metro/sim/vcd}"

# One folder per design: the real one, and one per bug.
for design in good bug1 bug2 bug3; do
  mkdir -p "$BUILD/$design/rtl"
  cp rtl/*.sv "$BUILD/$design/rtl/"
  if [ $design != good ]; then
    patch -s -p1 -d "$BUILD/$design" < formal/bugs/$design.patch || { echo "patch $design failed"; exit 1; }
  fi
  mv "$BUILD/$design"/rtl/*.sv "$BUILD/$design/"
  cp tb/train.sv tb/railway.sv formal/*.sv formal/interlock.sby "$BUILD/$design/"
done

job() { (cd "$BUILD/$1" && sby -f interlock.sby "$2" > "$2.log" 2>&1); }
jobs_list=("good prove" "good pdr" "good bmc" "good cover"
           "bug1 bmc" "bug2 bmc" "bug3 bmc" "bug1 crash" "bug2 crash" "bug3 crash")
for j in "${jobs_list[@]}"; do
  while [ "$(jobs -rp | wc -l)" -ge 3 ]; do wait -n; done
  # shellcheck disable=SC2086
  job $j &
done
wait

ok=1
status() { awk '{print $1}' "$BUILD/$1/interlock_$2/status" 2>/dev/null || echo MISSING; }
# rule names in the "Assert failed" lines
failed() { grep -oE 'Assert failed.*' "$BUILD/$1/$2.log" | grep -oE '(P[0-9]|INV)_[A-Z0-9_]+' | sort -u | tr '\n' ' '; }

{
  s=$(status good prove)
  echo "prove | $s | k-induction, depth 4, SMT solver Yices"
  s=$(status good pdr)
  echo "pdr | $s | the same assertions with a second method, ABC pdr"
  s=$(status good bmc)
  echo "bmc | $s | first 30 cycles after power-on"
  s=$(status good cover)
  n=$(grep -cE 'Reached cover statement' "$BUILD/good/cover.log")
  echo "cover | $s | $n goals reached within 40 cycles"
  for b in bug1 bug2 bug3; do
    s=$(status $b bmc); names=$(failed $b bmc)
    echo "$b | $s | expected to fail. Broken: ${names:-nothing}"
  done
  for b in bug1 bug2 bug3; do
    s=$(status $b crash)
    echo "${b}_crash | $s | can two trains meet within 30 cycles? $([ "$s" = FAIL ] && echo yes || echo "no, not found")"
  done
} | tee formal/results/summary.txt

# Verdict: four passes, and each bug caught by the rule that is meant to catch it.
want() { grep -qE "$1" formal/results/summary.txt || { echo "missing: $1"; ok=0; }; }
for t in prove pdr bmc cover; do want "^$t \| PASS"; done
want '^bug1 \| FAIL .*P1_NO_CONFLICTING_ROUTES'
want '^bug2 \| FAIL .*P2_GREEN_MEANS_POINTS_LOCKED'
want '^bug3 \| FAIL .*P3_POINTS_STILL_UNDER_TRAIN'

for b in bug1 bug2 bug3; do
  cp "$BUILD/$b/interlock_bmc/engine_0/trace.vcd" "$VCD/$b.vcd" 2>/dev/null
  cp "$BUILD/$b/interlock_crash/engine_0/trace.vcd" "$VCD/${b}_crash.vcd" 2>/dev/null
done
if [ $ok = 1 ]; then echo "FORMAL: everything as expected"; else echo "FORMAL: NOT as expected, see $BUILD"; exit 1; fi
