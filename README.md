# metro-interlock

![Two trains pass each other, then one uses the crossover while the other waits](docs/trains.gif)

A small railway interlocking in SystemVerilog. **Within the model described below, it is proved that it can
never let two trains into the same track section.**

Trains ask for routes. The interlocking checks the track, moves the points, and only then turns a signal
green. The picture is a replay of the RTL running in simulation.

## Try it

**[Open the live page](https://hiteshpranav267.github.io/metro-interlock/)**, or open `ui/index.html` from a copy of this folder. Nothing to install.

- **Watch the hardware:** play recordings of the RTL, step clock by clock, or watch the three broken versions
  crash.
- **Explore the tables:** pick routes, park trains, see what conflicts and why, and take the quiz.

![Comparing two routes that conflict in block BLK_M1](docs/panel.png)

## Run the checks

In Linux or WSL, with the [OSS CAD Suite](https://github.com/YosysHQ/oss-cad-suite-build) and Rust:

    bash tb/run_sim.sh      # random simulation, records the demo waveforms
    bash formal/run.sh      # proofs, cover goals and the three bugs
    cd model && cargo test && cargo run -- ../formal/traces.txt ~/ece-work/metro/sim/vcd ..

Each script takes under a minute on a laptop. The last line rebuilds the data for the page.

## Results

| Property | Result |
|---|---|
| P0 Never two trains in one block | Proved |
| P1 Conflicting routes are never set together | Proved |
| P2 Green only if the path is empty and the points are locked in place | Proved |
| P3 Points never move under a train or while a route holds them | Proved |
| P4 Every signal is red after reset | Proved |
| Every route can be used, and every compatible pair can run together | 12 of 12 goals reached |

"Proved" means for any number of clock cycles, any requests, any timing of trains and points, 0 to 4 trains, and reset
at any moment. Method: k-induction at depth 4 with SymbiYosys and Yices, checked again with ABC's PDR.

| Broken on purpose | Caught by | Two trains can meet? |
|---|---|---|
| Two requests in one cycle are not checked against each other | P1 | yes |
| Green before the points arrive | P2 | yes |
| Reset moves the points | P3 | yes |

![Waveform of bug 3: reset changes the points command while a train is on its way, and two trains end up in BLK_B1](docs/counterexample.png)

*Bug 3. Reset arrives just as the train leaves A1. The points command drops to NORMAL, the points move under the train,
and in the red cycle it runs into the train standing in B1.*

Size: 7 flip-flops and 101 cells in total, after `synth -flatten` in Yosys 0.72 (generic gates, not a real
technology). `tb/run_sim.sh` prints this.

## Proved, tested, assumed

| | What |
|---|---|
| **Proved** | P0 to P4, for the RTL together with the train model in `tb/` |
| **Randomly tested** | 6 simulations of 300,000 cycles with the same rules switched on. Two of them repeated on the Yosys netlist, with identical counts |
| **Checked by `cargo test`** | The tables in the docs, the page and the RTL are the same |
| **Assumed** | Trains stop at red, turn only in platforms, and start in separate platforms. Block detectors are always right. Points move only when told to. Full list in [docs/properties.md](docs/properties.md) |

If a real train or detector broke an assumption, the proof would say nothing about it.

## What I learned

- A design that keeps every signal red passes every safety check. Cover goals catch that.
- My first simulation passed 100,000 cycles because no train could move. Now it counts completed routes.
- The first proof failed because Yosys misread a table without a warning. Properties that do not share tables with the
  design caught it.
- Induction needed four helper facts. Without them it still failed at depth 25.
- "Reset everything to 0" is not always safe.

More in [docs/notes.md](docs/notes.md).

## Files

| Folder | What |
|---|---|
| `rtl/` | The interlocking and its tables |
| `tb/` | Train and points model, random testbench |
| `formal/` | Properties, proof setup, bugs, results |
| `model/` | Rust tool: reads waveforms, checks them again, writes the page data |
| `ui/` | The page |
| `docs/` | [Layout and decisions](docs/layout.md), [properties](docs/properties.md), [notes](docs/notes.md) |

## Known limits

- One small fixed layout. The tables are written by hand for it.
- Safe, but not fair: when two routes want the same platform, the lower-numbered one always wins.
- A set route cannot be cancelled. Only an arriving train or a reset clears it.
- One wrong reading from a block detector could turn a signal green too early.
- No area or timing figures for a real chip or FPGA.
- For learning only. It does not follow or claim to meet any railway safety standard.
