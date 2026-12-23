#!/usr/bin/env bash
# Builds the simulation with Verilator, runs random tests and records the demo traces.
# Run in Linux (WSL) with Verilator on the PATH:   bash tb/run_sim.sh
# Work files go to $BUILD, so nothing is written into the project folder.
set -euo pipefail
cd "$(dirname "$0")/.."
BUILD=${BUILD:-$HOME/ece-work/metro/sim}
CYCLES=${CYCLES:-300000}
mkdir -p "$BUILD/vcd"

# build <folder> <the design> [extra options]
build() {
  verilator --binary --timing --assert --trace-vcd -O3 "${@:3}" -j 3 --Mdir "$BUILD/$1" --top-module tb_interlock \
    rtl/interlock_pkg.sv "$2" tb/train.sv tb/railway.sv formal/safety.sv tb/tb_interlock.sv \
    > "$BUILD/$1.log" 2>&1 || { cat "$BUILD/$1.log"; exit 1; }
}
build obj rtl/interlock.sv -Wall -Wno-UNUSEDPARAM -Wno-PROCASSINIT -Wno-IMPORTSTAR
SIM=$BUILD/obj/Vtb_interlock

echo "== random runs, $CYCLES cycles each"
run() { "$SIM" +cycles="$CYCLES" "$@" > "$BUILD/random_$1.log" 2>&1; }
#   seed                 trains at the start (B2 B1 M2 M1 A2 A1)
jobs_list=(
  "+verilator+seed+1 +start=000001"
  "+verilator+seed+2 +start=100001"
  "+verilator+seed+3 +start=010001"
  "+verilator+seed+4 +start=010011"
  "+verilator+seed+5 +start=100001 +resets=15"
  "+verilator+seed+6 +start=010011 +resets=40"
)
fail=0
for batch in 0 3; do                       # three at a time
  pids=()
  for k in 0 1 2; do
    # shellcheck disable=SC2086
    run ${jobs_list[$((batch + k))]} & pids+=($!)
  done
  for p in "${pids[@]}"; do wait "$p" || fail=1; done
done
for args in "${jobs_list[@]}"; do
  echo "-- $args"
  grep -E 'completed|together|resets|DONE|rror|atal' "$BUILD/random_${args%% *}.log" | sed 's/^/   /'
done
[ $fail = 0 ] || { echo "RANDOM RUNS FAILED"; exit 1; }

echo "== a train in every platform: nothing can move, so the testbench must complain"
if "$SIM" +cycles=2000 +start=110011 > "$BUILD/full.log" 2>&1; then echo "UNEXPECTED PASS"; exit 1; fi
grep -o 'no route was ever completed.*' "$BUILD/full.log"

echo "== does Yosys read the design the same way as Verilator?"
# The proofs run on Yosys' version of the design. Simulate its netlist with the same seeds.
yosys -q -p "read_verilog -sv rtl/interlock_pkg.sv rtl/interlock.sv; synth -flatten -top interlock; write_verilog -noattr $BUILD/netlist.v; tee -o $BUILD/cells.txt stat" > "$BUILD/yosys.log" 2>&1 \
  || { cat "$BUILD/yosys.log"; exit 1; }
build obj_netlist "$BUILD/netlist.v" -Wno-fatal
for seed in 4 6; do
  args=(+cycles="$CYCLES" +verilator+seed+$seed +start=010011)
  [ $seed = 6 ] && args+=(+resets=40)
  "$BUILD/obj_netlist/Vtb_interlock" "${args[@]}" 2>&1 | grep -E 'completed|together|resets|DONE' > "$BUILD/netlist_$seed.txt"
  grep -E 'completed|together|resets|DONE' "$BUILD/random_+verilator+seed+$seed.log" > "$BUILD/rtl_$seed.txt"
  cmp "$BUILD/netlist_$seed.txt" "$BUILD/rtl_$seed.txt" || { echo "NETLIST BEHAVES DIFFERENTLY"; exit 1; }
  echo "seed $seed: identical counts from RTL and netlist over $CYCLES cycles"
done
grep -E 'cells|DFF|LATCH' "$BUILD/cells.txt" || true

echo "== demo traces"
"$SIM" +verilator+seed+11 +cycles=90 +start=100001 +routes=011101 +go=75 +trace="$BUILD/vcd/everyday.vcd" > /dev/null
"$SIM" +verilator+seed+21 +cycles=140 +start=100001 +go=75 +trace="$BUILD/vcd/mixed.vcd" > /dev/null
"$SIM" +verilator+seed+12 +cycles=90 +start=000001 +routes=110010 +go=75 +trace="$BUILD/vcd/crossover.vcd" > /dev/null
"$SIM" +verilator+seed+13 +cycles=140 +start=010011 +go=75 +trace="$BUILD/vcd/three_trains.vcd" > /dev/null
"$SIM" +verilator+seed+14 +cycles=90 +start=100001 +resets=12 +trace="$BUILD/vcd/resets.vcd" > /dev/null
ls "$BUILD/vcd"
echo "SIMULATION PASSED"
