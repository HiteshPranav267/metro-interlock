# Notes

Plain-English notes, added to as the project goes on.

## Stage 1: layout, routes and conflicts

### What an interlocking does

**Example.** One train waits in BLK_A1 and wants to go east to B1. Another waits in BLK_B1 and
wants to go west to A1. Each driver can see an empty track ahead. If both get a green signal,
they meet in BLK_M1.

An **interlocking** sits between the person asking for a route and the signals. It refuses any
request that could put two trains in the same place. It does not plan the timetable. It only says
yes or no.

### Block

**Example.** A train is somewhere in the middle of track 1. The hardware does not know the exact
spot. It only knows "BLK_M1 is occupied".

A **block** is a stretch of track that reports one bit: occupied or clear. In hardware that
is one input wire per block, so six wires here. The safety rule is one train per block.

### Points

**Example.** A train leaves BLK_A1. With PT_M at NORMAL it goes straight to B1. With PT_M at
REVERSE it crosses to B2. The driver does not steer, the points decide.

**Points** are the moving rails. A crossover has two sets, one on each track. If only one of them
moved, a train could run into the side of the other track, so they always move together and share
one name.

### Route

**Example.** RT_A1_B2 means: start at SIG_A1, pass through BLK_M1 and BLK_M2, stop in BLK_B2, with
PT_M at REVERSE.

A **route** is a promise covering everything the train needs for one trip. The signal goes
green only if all of it holds. The starting platform is not in the list. If it were, the
train would block its own route.

### Conflict

**Example.** Compare RT_A1_B2 with RT_B2_A1.

| | Blocks | PT_M |
|---|---|---|
| RT_A1_B2 | BLK_M1, BLK_M2, BLK_B2 | REVERSE |
| RT_B2_A1 | BLK_M2, BLK_M1, BLK_A1 | REVERSE |

The points agree, but BLK_M1 and BLK_M2 are in both lists, so the routes conflict.

Two routes **conflict** if they share a block or need the points in opposite positions. With 6 routes
there are 6 x 5 / 2 = 15 pairs. Here 11 conflict and 4 do not. The table is symmetric: if A
conflicts with B, then B conflicts with A.

### Occupied and conflicting are different things

**Example.** A train is parked in BLK_B1. RT_A1_B1 is refused, although no other route is set.

- **Conflict** depends only on the layout. It never changes, so it can be a constant in the RTL.
- **Occupied** depends on where trains are now. It is an input that changes all the time.

The interlocking has to check both before it says yes.

### Points must also stay still

**Example.** BLK_M1 is occupied and PT_M is at REVERSE. Someone asks for RT_A2_B2, which uses only
BLK_M2 and BLK_B2. Both are clear, but the route needs PT_M at NORMAL and one end of PT_M is under
the train in BLK_M1. The answer has to be no.

So checking a route's own blocks is not enough. The hardware also has to know where the points are
and whether they are free to move.

### Safe is not the same as useful

**Example.** Put a train in all four platforms. Every route ends in a platform, so every route is
refused, for ever. Nothing is unsafe and nothing moves. With three trains there is always one empty
platform, and at least one route leads into each platform.

This is why the plan includes cover properties as well as safety properties.

<details><summary>Check yourself: stage 1</summary>

1. *RT_A1_B2 and RT_B2_A1 both need PT_M at REVERSE. Why do they still conflict?*
   They share BLK_M1 and BLK_M2, so the trains would meet head-on.
2. *BLK_M1 is occupied and PT_M is at REVERSE. Why is RT_A2_B2 refused?*
   It needs NORMAL, and the points cannot move under a train.
3. *Why is the starting platform not in a route's block list?*
   The train is standing there. The route would be blocked by its own train.

</details>

## Stage 2: properties

### Property

**Example.** "SIG_A1 is green" and "BLK_B1 is occupied" with PT_M at NORMAL. If both are ever true in
the same clock cycle, the design is broken.

A **property** is a sentence about the design that must be true in every cycle. As code:

    assert (!signal_green[0] || clear_a1_b1);

Read `!X || Y` as "if X then Y". If X is false, the first half is true and there is nothing to check.

### Assert, assume, cover

**Example.** Think of a driving test.

| Word | In the test | Here |
|---|---|---|
| assert | "You must stay in your lane." Checked. | No two trains in one block |
| assume | "Other cars obey traffic lights." Taken as given. | Trains stop at red |
| cover | "Show me one right turn." Must happen at least once. | A train crosses from A1 to B2 |

An **assume** throws away behaviour, so every assume makes the proof say a bit less. An assume
that is too strong is the easiest way to fool yourself. That is why they are few, named and listed.

### Why the model trains know nothing about routes

**Example.** Suppose the conflict table is missing an entry. If the modelled trains followed the route
table, they might politely avoid each other and hide the mistake.

So a train only follows the rails: from BLK_M1 going east, NORMAL leads to B1 and REVERSE leads to
M2. Whether that was a good idea is for P0 to find out.

<details><summary>Check yourself: stage 2</summary>

1. *What is the difference between assert and assume?*
   An assert is checked and can fail. An assume is taken as given and removes behaviour from the proof.
2. *A design keeps every signal red for ever. Which properties does it break?*
   None. It is safe and useless. Only the cover goals fail.
3. *Why does P0 use modelled trains and not the conflict table?*
   If the table is wrong, a check built from the same table would be wrong in the same way.

</details>

## Stage 3: the RTL

### One route from start to end

**Example.** A train waits in A1. The points are at NORMAL and it wants to cross to B2.

| Clock | What happens | route_set | command | points | SIG_A1 |
|---|---|---|---|---|---|
| 1 | RT_A1_B2 is requested and every check passes | 0 | NORMAL | NORMAL | red |
| 2 | The route is set and the points get their order | 1 | REVERSE | NORMAL | red |
| 3 | The points are moving | 1 | REVERSE | moving | red |
| 4 | The points have arrived | 1 | REVERSE | REVERSE | **green** |
| 5 | The front of the train enters BLK_M1 | 1 | REVERSE | REVERSE | red |
| ... | The train rolls through BLK_M1 and BLK_M2 | 1 | REVERSE | REVERSE | red |
| n | Only BLK_B2 is still occupied | 1 | REVERSE | REVERSE | red |
| n+1 | The route is released | 0 | REVERSE | REVERSE | red |

The points can take longer than one clock. The signal just waits.

### Only 7 flip-flops

One bit per route (set or not) and one bit for the points command. Everything else is
combinational logic. There is no separate "train has entered" state, because the detectors
already say so: once a train is in BLK_M1, the blocks are not clear, so the signal is red.

The price is trust in the detectors. If BLK_M1 blinked to clear for a moment with a train in it, the
signal could go green again. Assumption 6 says that never happens. A real system would not rely on it.

### Two requests in the same clock cycle

**Example.** Trains wait in A1 and A2. Both ask for B2 in the same cycle. No route is set yet,
so each request looks fine on its own.

The grant logic goes through the routes in order inside one `for` loop, and a route granted earlier in
the loop counts as set for the later ones. In C++ you would picture a loop running six times. In
hardware all six steps exist at once, one after another in a chain of gates:

    grant[2] depends on grant[1] and grant[0]
    grant[1] depends on grant[0]

This is a **fixed-priority arbiter**. Lower route numbers win ties.

### It is safe, but not fair

In a long simulation with three trains and requests held on, RT_A1_B2 won 738 times and RT_A2_B2 won
once. They want the same platform, and the lower number always wins. Nothing unsafe happens, but the train in
A2 waits almost for ever. Choosing who goes next is a job for the signaller, not for the
interlocking, so the design leaves it alone.

### Some conflicts can never come up

**Example.** RT_A1_B1 needs B1 empty. RT_B1_A1 needs a train waiting in B1. Both can never be allowed
at once, even with no conflict table.

Going through the table, only 4 of the 11 conflicts really need their entry in this design. They
are the pairs that start at the same signal or end in the same platform. The other 7 are already
refused by the occupied check. They stay in the table anyway: a second reason to say no costs a few gates.

### Reset is not always "set everything to 0"

**Example.** A train is on the crossover and PT_M is at REVERSE. Reset arrives. If the command
register resets to 0, that means NORMAL, and the points move under the train.

So on reset the command copies where the points are now. See bug 3 in stage 5.

### A test that tests nothing

The first simulation ran 100,000 cycles with no assertion failing. It also completed zero routes: it
started with a train in all four platforms, so nothing could ever move. Counting completed routes
caught it. The testbench now fails if nothing moved.

<details><summary>Check yourself: stage 3</summary>

1. *Why does the signal wait for pt_reverse and not just for pt_cmd_reverse?*
   The command says where the points should go. The detector says where they are. They take time to move.
2. *Where is "the train has entered" stored?*
   Nowhere. The block detectors show it, and the signal needs every block ahead to be clear.
3. *Two conflicting requests arrive in the same cycle. What stops both being granted?*
   The loop checks each request against the routes granted earlier in the same loop.

</details>

## Stage 4: the proof

### Bounded check

**Example.** A counter starts at 0 and adds 2 every clock. Claim: it never equals 7. Check clock 0, 1, 2,
up to 30: 0, 2, 4, ... The claim holds that far.

That is a **bounded model check** (BMC). The solver tries every possible input for the first 30 cycles.
It is far stronger than a random test, but it says nothing about cycle 31.

### Induction

**Example.** Same counter, same claim. Induction asks two questions.

1. Base: does the claim hold at the start?
2. Step: take *any* state where the claim holds. Does it still hold one clock later?

If both are yes, it holds for ever. Now try the step from the state 5. The claim holds (5 is not 7),
but one clock later the counter is 7. The step fails, although a real counter can never be at 5.

### Helper facts (strengthening invariants)

The fix is to also prove "the counter is always even". Then 5 is no longer a legal starting point for the
step, and the proof goes through. The extra fact is proved in the same run. It is not assumed.

In this project the same thing happens. "No two trains share a block" is too weak alone. The
solver could start from a state with one train in BLK_M1 rolling towards BLK_B1, and another train already
standing in BLK_B1. No rule is broken yet, but it is one clock from a collision. The helper facts rule
that state out:

| Helper | In plain English |
|---|---|
| INV_WAY_AHEAD_IS_FREE | If a train is in the middle, no other train is on the blocks it still has to enter |
| INV_TRAIN_IN_ONE_PIECE | A train covers one unbroken stretch of rail, joined up the way the points lie |
| INV_CMD_MATCHES_ROUTE | If a route is set, the command to the points is the one that route needs |
| INV_POINTS_ONE_PLACE | The points never report both positions |

How much they matter, tried on this design:

| Run | Result |
|---|---|
| Induction, depth 4, with helpers | proved |
| Induction, depth 25, without helpers | not proved, the step fails |

Going deeper did not help. A train may wait for any number of cycles, so the solver can always make the bad
starting state last longer than the depth.

A second method, called PDR, finds helper facts by itself. It proves the same assertions and is run as
a cross-check.

### When two tools disagree

The first proof run failed after 3 cycles, on a design that had passed 1.8 million cycles of
simulation. Two explanations: the solver found a rare bug, or the tools were not looking at the same design.

It was the second. Yosys had misread the tables in the package, without a warning (details in
properties.md). It was caught because the properties do not use those tables. If they had, both sides would
have been wrong in the same way, and the proof could have passed.

Now the simulation is also run on the netlist Yosys produces, with the same random seeds, and the counts
have to match exactly.

<details><summary>Check yourself: stage 4</summary>

1. *BMC passes for 30 cycles. What do you know about cycle 31?*
   Nothing. Only induction or PDR covers every cycle.
2. *Why is a helper fact asserted and not assumed?*
   An assumed fact that is wrong would hide real bugs. An asserted one has to be proved too.
3. *How do we know the assumptions do not contradict each other?*
   The cover goals are reached under the same assumptions, so at least those behaviours exist.

</details>

## Stage 5: breaking it on purpose

**Example.** A smoke alarm that never makes a sound could mean no fire or a flat battery. You press the test
button to find out. Here the button is a bug.

| Bug | The change | Caught by |
|---|---|---|
| 1 | Two requests in one cycle are not checked against each other | P1_NO_CONFLICTING_ROUTES |
| 2 | Green looks at the points command, not at the points | P2_GREEN_MEANS_POINTS_LOCKED |
| 3 | Reset sends the points to NORMAL | P3_POINTS_STILL_UNDER_TRAIN |

The tables are in `formal/results/`. The solver picks anything that is not forbidden, so its traces have odd
details, like a train turning round for no reason or a reset that does not matter.

### Broken rule versus collision

For each bug there is a second run with only P0 switched on: can it get as far as two trains in one
block? All three can. I expected bug 1 to stop short of a collision, because the points can only suit one of
the routes. The solver found the gap: in the first cycle the points have not moved yet, so
the train going straight gets green too, and then the points move while it is on its way.

### Reading a counterexample

Bug 3, in five steps:

1. RT_A1_B2 is set and the points go to REVERSE.
2. SIG_A1 turns green. The train enters BLK_M1. Reset strikes in the same cycle.
3. The command register is now 0, which means NORMAL.
4. The points move with the train on BLK_M1.
5. The train goes straight on to B1, where another train is standing.

<details><summary>Check yourself: stage 5</summary>

1. *Why keep designs that fail?*
   They show that the properties can fail, so a pass means something.
2. *In bug 2, why is the command not good enough?*
   The points take time. For a few cycles the command says REVERSE and the rails still lead to the other track.
3. *Why does "reset everything to 0" cause bug 3?*
   0 means NORMAL. If the points were at REVERSE, reset is an order to move them.

</details>

## Stage 6: the visualiser

**Example.** One line of a waveform file, `b000101 K`, means "signal K is now 000101". K was given a name at
the top of the file: `occupied`. So blocks A1 and M1 are occupied.

The path from hardware to picture:

    simulator or solver -> .vcd waveform -> Rust program -> ui/traces.js -> page

- The Rust program samples the waveform just before each rising clock edge. That is the value a
  flip-flop would see.
- It checks every trace again with rules written separately in Rust. A good trace that breaks a rule, or a
  bug trace that does not, stops the program.
- The page adds only the smooth movement between two clock cycles. It simulates nothing.

In C++ the reader would be a chain of `if (words[0] == "$var")`. In Rust, `match words.as_slice()` looks at the
shape of the list and picks out the pieces in one step:

    ["$var", _, _, code, name, ..] => ...

<details><summary>Check yourself: stage 6</summary>

1. *Why sample just before the clock edge and not just after?*
   After the edge the registers have already changed. Before it, everything belongs to the same cycle.
2. *What does the page work out by itself?*
   Only where to draw a train between two cycles. Blocks, signals, routes and points come from the recording.
3. *The Rust check finds no problem in a trace. Is the design proved?*
   No. It looked at one recording. The proof is the job of stage 4.

</details>

## Stage 7: saying exactly what was shown

**Example.** Two sentences about the same work:

- "The interlocking is proved safe."
- "It is proved that two modelled trains never share a block, if trains stop at red and the detectors are right."

The first sounds better and is wrong. A proof covers the design, the model around it and the
assumptions, and nothing else. The README keeps four words apart:

| Word | Meaning here |
|---|---|
| Proved | True in every cycle, for every input the assumptions allow |
| Bounded | True for the first 30 cycles after power-on |
| Randomly tested | No failure in the runs that were tried |
| Assumed | Not checked at all |

The last test was to clone the repo into an empty folder and run only the commands in the README. The
rebuilt files matched the committed ones exactly.

<details><summary>Check yourself: stage 7</summary>

1. *A real detector fails and shows an occupied block as clear. Does the proof still hold?*
   No. Perfect detection is an assumption, so that case was never looked at.
2. *Why keep the simulation when there is a proof?*
   It uses another tool on the same design. That is how the misread table was understood.
3. *What do "7 flip-flops and 101 cells" not tell you?*
   Area or speed on a real chip. They are generic gates with no size or delay.

</details>
