// Copied from formal/results/summary.txt by model/. Do not edit.
const RESULTS = [
{ task: "prove", status: "PASS", detail: "k-induction, depth 4, SMT solver Yices" },
{ task: "pdr", status: "PASS", detail: "the same assertions with a second method, ABC pdr" },
{ task: "bmc", status: "PASS", detail: "first 30 cycles after power-on" },
{ task: "cover", status: "PASS", detail: "12 goals reached within 40 cycles" },
{ task: "bug1", status: "FAIL", detail: "expected to fail. Broken: INV_CMD_MATCHES_ROUTE P1_NO_CONFLICTING_ROUTES" },
{ task: "bug2", status: "FAIL", detail: "expected to fail. Broken: P2_GREEN_MEANS_CLEAR_A1 P2_GREEN_MEANS_POINTS_LOCKED" },
{ task: "bug3", status: "FAIL", detail: "expected to fail. Broken: P3_POINTS_STILL_UNDER_TRAIN" },
{ task: "bug1_crash", status: "FAIL", detail: "can two trains meet within 30 cycles? yes" },
{ task: "bug2_crash", status: "FAIL", detail: "can two trains meet within 30 cycles? yes" },
{ task: "bug3_crash", status: "FAIL", detail: "can two trains meet within 30 cycles? yes" },
];
