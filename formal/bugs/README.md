# Bugs added on purpose

Each file is a small patch to the RTL. `formal/run.sh` applies it to a copy, never to `rtl/`.
Each one is **expected to fail**.

| Patch | The mistake | Rule that catches it |
|---|---|---|
| bug1.patch | Requests are checked against routes already set, but not against each other. Two in the same clock cycle both win | P1_NO_CONFLICTING_ROUTES |
| bug2.patch | The signal looks at the points *command*, not at where the points really are | P2_GREEN_MEANS_POINTS_LOCKED |
| bug3.patch | Reset sends the points to NORMAL, like any other register, even with a train on them | P3_POINTS_STILL_UNDER_TRAIN |
