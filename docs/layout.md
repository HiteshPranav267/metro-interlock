# Layout, routes and conflicts (stage 1)

**Status: default taken, not yet confirmed.** The later stages use this layout. Hitesh still has to
confirm the decisions at the bottom.

The page in `ui/` shows the same tables. Its data is in `ui/layout.js`. If you change one,
change the other.

## Drawing

![Two stations joined by two tracks, with one crossover in the middle](layout.svg)

West is left, east is right. Track 1 is on top, track 2 is below.

## Names

All names are legal SystemVerilog identifiers. The middle blocks use M and not X, because
X already means "unknown value" in SystemVerilog.

| Name | What it is |
|---|---|
| BLK_A1 | Station A, platform on track 1 |
| BLK_M1 | Middle of track 1, contains one end of the crossover |
| BLK_B1 | Station B, platform on track 1 |
| BLK_A2 | Station A, platform on track 2 |
| BLK_M2 | Middle of track 2, contains the other end of the crossover |
| BLK_B2 | Station B, platform on track 2 |
| SIG_A1, SIG_A2 | Signals for eastbound trains leaving station A |
| SIG_B1, SIG_B2 | Signals for westbound trains leaving station B |
| PT_M | The points. One name for both ends, because they move together |

PT_M at NORMAL: both tracks run straight.
PT_M at REVERSE: track 1 at the A end joins track 2 at the B end.

## Route table

"Blocks that must be clear" leaves out the starting platform, because the train is standing in it.

| Route | Entry signal | Blocks that must be clear | PT_M |
|---|---|---|---|
| RT_A1_B1 | SIG_A1 | BLK_M1, BLK_B1 | NORMAL |
| RT_A1_B2 | SIG_A1 | BLK_M1, BLK_M2, BLK_B2 | REVERSE |
| RT_A2_B2 | SIG_A2 | BLK_M2, BLK_B2 | NORMAL |
| RT_B1_A1 | SIG_B1 | BLK_M1, BLK_A1 | NORMAL |
| RT_B2_A2 | SIG_B2 | BLK_M2, BLK_A2 | NORMAL |
| RT_B2_A1 | SIG_B2 | BLK_M2, BLK_M1, BLK_A1 | REVERSE |

There is no route from A2 to B1 or from B1 to A2. The crossover slopes the other way.

## Conflict table

X means the two routes must never be granted together. "ok" means they can be.

| | RT_A1_B1 | RT_A1_B2 | RT_A2_B2 | RT_B1_A1 | RT_B2_A2 | RT_B2_A1 |
|---|---|---|---|---|---|---|
| **RT_A1_B1** | - | X | ok | X | ok | X |
| **RT_A1_B2** | X | - | X | X | X | X |
| **RT_A2_B2** | ok | X | - | ok | X | X |
| **RT_B1_A1** | X | X | ok | - | ok | X |
| **RT_B2_A2** | ok | X | X | ok | - | X |
| **RT_B2_A1** | X | X | X | X | X | - |

11 pairs conflict and 4 do not.

### Why each pair conflicts

| Pair | Shared blocks | Opposite points? | Reason |
|---|---|---|---|
| RT_A1_B1 + RT_A1_B2 | BLK_M1 | yes | Both start at SIG_A1 and enter BLK_M1, and they need PT_M in opposite positions. |
| RT_A1_B1 + RT_B1_A1 | BLK_M1 | no | Opposite directions on track 1. The trains would meet head-on in BLK_M1. |
| RT_A1_B1 + RT_B2_A1 | BLK_M1 | yes | The train crossing over from track 2 enters BLK_M1, and PT_M would have to be in both positions. |
| RT_A1_B2 + RT_A2_B2 | BLK_M2, BLK_B2 | yes | Both trains end up in the same platform, BLK_B2, and they need PT_M in opposite positions. |
| RT_A1_B2 + RT_B1_A1 | BLK_M1 | yes | They approach each other in BLK_M1, and they need PT_M in opposite positions. |
| RT_A1_B2 + RT_B2_A2 | BLK_M2 | yes | They approach each other in BLK_M2, and they need PT_M in opposite positions. |
| RT_A1_B2 + RT_B2_A1 | BLK_M1, BLK_M2 | no | The same crossover in opposite directions. PT_M agrees (REVERSE for both), but the trains meet head-on. |
| RT_A2_B2 + RT_B2_A2 | BLK_M2 | no | Opposite directions on track 2. The trains would meet head-on in BLK_M2. |
| RT_A2_B2 + RT_B2_A1 | BLK_M2 | yes | They approach each other in BLK_M2, and they need PT_M in opposite positions. |
| RT_B1_A1 + RT_B2_A1 | BLK_M1, BLK_A1 | yes | Both trains end up in the same platform, BLK_A1, and they need PT_M in opposite positions. |
| RT_B2_A2 + RT_B2_A1 | BLK_M2 | yes | Both start at SIG_B2 and enter BLK_M2, and they need PT_M in opposite positions. |

In this layout every conflicting pair shares at least one block. Opposite points is never the
only reason. That is because the crossover has no block of its own, so a crossing train takes
both middle blocks.

## Assumptions about trains

Any later proof is only as good as this list.

1. A train never passes a red signal.
2. A train moves from one block to the next along the track, in the direction the points send it. It never jumps.
3. A train enters the next block before it leaves the last one, so it is always detected somewhere.
4. A train fits completely inside one platform block.
5. A train changes direction only while standing in a platform, never part-way through a route.
6. Block detection is always correct and has no delay.
7. Points take time to move. While moving they are neither NORMAL nor REVERSE.
8. The line ends at both stations, so trains never appear or disappear.
9. At reset, no block holds more than one train and every train is standing in a platform.
10. A train may wait at a green signal for any length of time.

## Decisions: defaults taken, not yet confirmed by Hitesh

| # | Question | Proposed | Other option |
|---|---|---|---|
| 1 | Are the names above fine? | Yes, as listed | Any scheme that is legal in SystemVerilog |
| 2 | Can trains run both ways on each track? | Yes, 6 routes. Gives head-on conflicts to prove safe | One way per track. Fewer routes, less to prove |
| 3 | Which way does the crossover slope? | Track 1 at A to track 2 at B | The mirror image |
| 4 | What is past the stations? | Nothing, the line ends | Open ends where trains enter and leave. More realistic, more assumptions |
| 5 | Does the crossover get its own block? | No, it is split between BLK_M1 and BLK_M2 | A separate BLK_X. Finer detail, one more block |
| 6 | When is a route released? | Only when the train is fully inside the last block. No cancelling | Free each block as the train leaves it. More trains per hour, harder to prove |

Three more came up while writing the RTL. They were also taken without asking:

| # | Question | Taken | Other option |
|---|---|---|---|
| 7 | Can a route be set with no train waiting? | No. It could never be released, because nothing would arrive | Allow it and add cancelling |
| 8 | Two requests want the same platform. Who wins? | The lower route number, always. Simple, but one route can be starved | Take turns (round robin). A few more flip-flops |
| 9 | What does reset do to the points? | Leaves them where they are | Send them to NORMAL. Unsafe with a train on them, see bug 3 |
