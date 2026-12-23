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
