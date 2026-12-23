# Safety properties

Written in stage 2, before the RTL. The SystemVerilog versions are in `formal/safety.sv`.
Results from stage 4 are in `formal/results/summary.txt`: all of P0 to P4 and the helper facts are
proved by k-induction at depth 4, and again by PDR. All 12 cover goals are reached.

## The pitch

| Name | In plain English |
|---|---|
| P0_ONE_TRAIN_PER_BLOCK | No block ever has two trains on it |

P0 is checked on modelled trains that follow the rails and the points. They know nothing about
routes. This is the property that matters. P1 to P4 are the rules that make it true.

## The four rules

| Name | In plain English |
|---|---|
| P1_NO_CONFLICTING_ROUTES | Two conflicting routes are never set together |
| P2_GREEN_MEANS_CLEAR (one per signal) | If a signal is green, every block up to the next platform is empty |
| P2_GREEN_MEANS_POINTS_LOCKED | If any signal is green, the points have finished moving, match their command, and a route holds them |
| P2_STRAIGHT_ONLY_SIGNALS | SIG_A2 and SIG_B1 have no route over the crossover, so they are green only at NORMAL |
| P3_POINTS_STILL_UNDER_TRAIN | The points never move while a train is on either middle block |
| P3_POINTS_LOCKED_BY_ROUTE | While a route is set, the command to the points does not change |
| P4_RED_AFTER_RESET | One clock after reset, no route is set and every signal is red |

**A detail about P3.** Setting a route may itself move the points. So "locked in a route" means:
once the route is set, the command stays put until the route is released.

## What must be possible

A design that keeps every signal red passes everything above. These cover goals rule it out.

| Name | In plain English |
|---|---|
| COV_ROUTE_COMPLETES (one per route) | The route is set, goes green, and a train arrives and releases it |
| COV_BOTH_EASTBOUND, COV_BOTH_WESTBOUND, COV_EVERYDAY, COV_WRONG_SIDE | Two trains move side by side, one goal for each compatible pair |
| COV_THREE_TRAINS | Three trains on the line, one using the crossover |
| COV_RESET_UNDER_TRAIN | A reset arrives while a train is on the crossover |

## Assumptions

The solver chooses freely when trains move, when they turn, what is requested, how long the points
take and when reset strikes. It is only held to these:

| Name | In plain English | From layout.md |
|---|---|---|
| ASM_STOPS_AT_RED | A train at a red signal does not go | 1 |
| ASM_REAR_FOLLOWS | The rear leaves a block only after the front is in the next one | 3 |
| ASM_TURNS_IN_PLATFORM | A train changes direction only when it is fully inside a platform | 4, 5 |
| ASM_STOPS_AT_END | A train stops at the end of the line | 8 |
| ASM_START_IN_PLATFORM | At power-on, every train is in a platform | 9 |
| ASM_START_APART | At power-on, no two trains share a platform | 9 |

Three more are built into the model in `tb/`, not written as `assume`:

- Trains follow the rails and the points (2).
- Block detectors are perfect and have no delay (6).
- The points move only when the command changes, and may take any time to arrive (7).

Assumption 10, that a train may wait as long as it likes, needs nothing. The solver is never told
to move a train.

If the assumptions contradicted each other, every proof would pass for a silly reason: there would
be no behaviour left to check. The cover goals run under the same assumptions, so reaching
them shows this is not the case.

## Which assertion syntax the tools accept

Tested with Yosys 0.72+113, using its own SystemVerilog reader, one small file per feature.

| Accepted | Rejected with a syntax error |
|---|---|
| `NAME: assert (...)`, `assume (...)` and `cover (...)` inside `always @(posedge clk)` | `assert property (@(posedge clk) ...)` |
| `$past`, `$stable`, `$rose` | `disable iff`, `\|->`, `\|=>`, `##1` |
| `$onehot0`, `$countones` | `property ... endproperty`, `cover property` with a sequence |
| `import pkg::*;` above the module, `.*` ports | `import` after the module name, `bind` |

So the properties are plain clocked assertions. Where a rule looks one clock back, a register named
`past_...` remembers the old value.

**One case is accepted and wrong.** A two-dimensional table in a package is read without any warning, but
`TABLE[2]` gives bit 2 instead of row 2. The first proof run failed because of it, while the
simulation passed. The tables are now flat vectors, and `tb/run_sim.sh` simulates Yosys' own netlist
to check that both tools see the same design.

## How many trains?

Four, and any of them can be missing. Trains start in platforms, one each, and there are four
platforms, so four is the most this line can hold. The proof covers 0, 1, 2, 3 and 4 trains.

## Reset

Layout assumption 9 only talks about power-on. Reset is allowed at **any** time here, even
with a train on the crossover. That is stricter than the plan asked for.
