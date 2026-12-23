// The safety rules in plain English. Names match formal/safety.sv.
// "show" is an example to set up on the panel: a route, a second route, blocks with trains.
const RULES = [
  { id: "P0", names: ["P0_ONE_TRAIN_PER_BLOCK"],
    text: "No block ever has two trains on it.",
    show: { one: "RT_A1_B1", two: "RT_B1_A1", trains: [] },
    note: "Both of these trains would enter BLK_M1. The interlocking must never let it get that far." },
  { id: "P1", names: ["P1_NO_CONFLICTING_ROUTES"],
    text: "Two conflicting routes are never set together.",
    show: { one: "RT_A1_B2", two: "RT_B2_A1", trains: [] },
    note: "The points agree here, but the trains still meet. The conflict table has to catch it." },
  { id: "P2", names: ["P2_GREEN_MEANS_CLEAR", "P2_GREEN_MEANS_POINTS_LOCKED", "P2_STRAIGHT_ONLY_SIGNALS"],
    text: "A signal is green only if every block in its route is empty and the points are in place and locked.",
    show: { one: "RT_A1_B1", two: null, trains: ["BLK_B1"] },
    note: "The far platform is occupied, so SIG_A1 stays red even though BLK_M1 is empty." },
  { id: "P3", names: ["P3_POINTS_STILL_UNDER_TRAIN", "P3_POINTS_LOCKED_BY_ROUTE"],
    text: "The points never move under a train, or while a route holds them.",
    show: { one: "RT_A2_B2", two: null, trains: ["BLK_M1"] },
    note: "This route never touches BLK_M1. But one end of PT_M is under that train, so it cannot be moved." },
  { id: "P4", names: ["P4_RED_AFTER_RESET"],
    text: "After reset, every signal is red.",
    show: { one: null, two: null, trains: [] },
    note: "No route is set, so all four signals show red." },
];
