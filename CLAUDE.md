# metro-interlock

A small railway interlocking in SystemVerilog, with safety proved formally, plus a
Rust visualiser that shows trains moving.

**Pitch:** the hardware can never let two trains into the same track section.

## Starting layout
Two stations, two tracks and one crossover. Draw it in docs/ and agree on block,
signal and points names before writing RTL.

## Safety properties (write these first)
1. Two conflicting routes are never granted together
2. A signal is green only if every block in its route is clear and points are locked
3. Points never move while occupied or locked in a route
4. After reset, every signal is red

Also show that trains can still move (cover properties). A design that keeps
everything red is safe but useless.

## Stages
1. Layout, route table and conflict table. No code yet
2. Properties in plain English, then as SystemVerilog assertions
3. Interlocking RTL, single clock, synchronous reset
4. SymbiYosys: bounded check, then induction, then cover traces
5. Break the design on purpose in 3 ways and show each bug being caught
6. Rust terminal or web visualiser driven by simulation traces
7. README with a GIF, the properties, and a counterexample waveform

## Rules
- State every assumption about train behaviour. Proofs are only as good as these.
- Check which SVA features the open-source tools support before using them.
- Educational only. Do not claim compliance with any railway safety standard.

## Status
Stages 1 to 7 done (2026-12-23), built without Hitesh at the keyboard.
Layout and design choices: default taken, not yet confirmed by Hitesh. Nine decisions are listed at
the end of docs/layout.md.

- P0 to P4 proved for any number of cycles (k-induction depth 4, cross-checked with PDR).
- 12 of 12 cover goals reached. Three bugs each caught by the rule meant for it.
- Random simulation: 6 runs of 300,000 cycles, on the RTL and partly on the Yosys netlist.

Not done: no place and route, so no area or timing numbers. Not run on an FPGA. No GitHub repo.
Next: Hitesh reviews the decisions and goes through docs/notes.md with the check questions.
