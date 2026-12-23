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
