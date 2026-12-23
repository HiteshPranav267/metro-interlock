// Layout, route table and conflict table for metro-interlock.
// Default taken, not yet confirmed by Hitesh.
// Written by hand. The page only displays this data, it does not work anything out
// about which routes conflict. docs/layout.md holds the same tables in readable form.

const LAYOUT = {
  status: "default taken, not yet confirmed",

  blocks: [
    { id: "BLK_A1", track: 1, what: "Station A, platform on track 1" },
    { id: "BLK_M1", track: 1, what: "Middle of track 1, contains one end of the crossover" },
    { id: "BLK_B1", track: 1, what: "Station B, platform on track 1" },
    { id: "BLK_A2", track: 2, what: "Station A, platform on track 2" },
    { id: "BLK_M2", track: 2, what: "Middle of track 2, contains the other end of the crossover" },
    { id: "BLK_B2", track: 2, what: "Station B, platform on track 2" },
  ],

  signals: [
    { id: "SIG_A1", at: "BLK_A1", faces: "eastbound" },
    { id: "SIG_A2", at: "BLK_A2", faces: "eastbound" },
    { id: "SIG_B1", at: "BLK_B1", faces: "westbound" },
    { id: "SIG_B2", at: "BLK_B2", faces: "westbound" },
  ],

  // One name for both ends of the crossover, because they always move together.
  points: {
    id: "PT_M",
    inBlocks: ["BLK_M1", "BLK_M2"],
    NORMAL: "both tracks run straight",
    REVERSE: "track 1 at the A end joins track 2 at the B end",
  },

  // blocks: every block that must be clear, in the order the train enters them.
  // The starting platform is left out because the train is standing in it.
  routes: [
    { id: "RT_A1_B1", from: "BLK_A1", signal: "SIG_A1", blocks: ["BLK_M1", "BLK_B1"], points: "NORMAL" },
    { id: "RT_A1_B2", from: "BLK_A1", signal: "SIG_A1", blocks: ["BLK_M1", "BLK_M2", "BLK_B2"], points: "REVERSE" },
    { id: "RT_A2_B2", from: "BLK_A2", signal: "SIG_A2", blocks: ["BLK_M2", "BLK_B2"], points: "NORMAL" },
    { id: "RT_B1_A1", from: "BLK_B1", signal: "SIG_B1", blocks: ["BLK_M1", "BLK_A1"], points: "NORMAL" },
    { id: "RT_B2_A2", from: "BLK_B2", signal: "SIG_B2", blocks: ["BLK_M2", "BLK_A2"], points: "NORMAL" },
    { id: "RT_B2_A1", from: "BLK_B2", signal: "SIG_B2", blocks: ["BLK_M2", "BLK_M1", "BLK_A1"], points: "REVERSE" },
  ],

  // All 15 pairs of different routes, so a missing pair is a mistake and not a "no".
  pairs: [
    { a: "RT_A1_B1", b: "RT_A1_B2", conflict: true, shared: ["BLK_M1"], pointsClash: true,
      why: "Both start at SIG_A1 and enter BLK_M1, and they need PT_M in opposite positions." },
    { a: "RT_A1_B1", b: "RT_A2_B2", conflict: false, shared: [], pointsClash: false,
      why: "Two eastbound trains side by side, one on each track. Both want PT_M at NORMAL." },
    { a: "RT_A1_B1", b: "RT_B1_A1", conflict: true, shared: ["BLK_M1"], pointsClash: false,
      why: "Opposite directions on track 1. The trains would meet head-on in BLK_M1." },
    { a: "RT_A1_B1", b: "RT_B2_A2", conflict: false, shared: [], pointsClash: false,
      why: "One eastbound on track 1, one westbound on track 2. This is the everyday service." },
    { a: "RT_A1_B1", b: "RT_B2_A1", conflict: true, shared: ["BLK_M1"], pointsClash: true,
      why: "The train crossing over from track 2 enters BLK_M1, and PT_M would have to be in both positions." },
    { a: "RT_A1_B2", b: "RT_A2_B2", conflict: true, shared: ["BLK_M2", "BLK_B2"], pointsClash: true,
      why: "Both trains end up in the same platform, BLK_B2, and they need PT_M in opposite positions." },
    { a: "RT_A1_B2", b: "RT_B1_A1", conflict: true, shared: ["BLK_M1"], pointsClash: true,
      why: "They approach each other in BLK_M1, and they need PT_M in opposite positions." },
    { a: "RT_A1_B2", b: "RT_B2_A2", conflict: true, shared: ["BLK_M2"], pointsClash: true,
      why: "They approach each other in BLK_M2, and they need PT_M in opposite positions." },
    { a: "RT_A1_B2", b: "RT_B2_A1", conflict: true, shared: ["BLK_M1", "BLK_M2"], pointsClash: false,
      why: "The same crossover in opposite directions. PT_M agrees (REVERSE for both), but the trains meet head-on." },
    { a: "RT_A2_B2", b: "RT_B1_A1", conflict: false, shared: [], pointsClash: false,
      why: "One eastbound on track 2, one westbound on track 1. Both want PT_M at NORMAL." },
    { a: "RT_A2_B2", b: "RT_B2_A2", conflict: true, shared: ["BLK_M2"], pointsClash: false,
      why: "Opposite directions on track 2. The trains would meet head-on in BLK_M2." },
    { a: "RT_A2_B2", b: "RT_B2_A1", conflict: true, shared: ["BLK_M2"], pointsClash: true,
      why: "They approach each other in BLK_M2, and they need PT_M in opposite positions." },
    { a: "RT_B1_A1", b: "RT_B2_A2", conflict: false, shared: [], pointsClash: false,
      why: "Two westbound trains side by side, one on each track. Both want PT_M at NORMAL." },
    { a: "RT_B1_A1", b: "RT_B2_A1", conflict: true, shared: ["BLK_M1", "BLK_A1"], pointsClash: true,
      why: "Both trains end up in the same platform, BLK_A1, and they need PT_M in opposite positions." },
    { a: "RT_B2_A2", b: "RT_B2_A1", conflict: true, shared: ["BLK_M2"], pointsClash: true,
      why: "Both start at SIG_B2 and enter BLK_M2, and they need PT_M in opposite positions." },
  ],

  assumptions: [
    "A train never passes a red signal.",
    "A train moves from one block to the next along the track, in the direction the points send it. It never jumps.",
    "A train enters the next block before it leaves the last one, so it is always detected somewhere.",
    "A train fits completely inside one platform block.",
    "A train changes direction only while standing in a platform, never part-way through a route.",
    "Block detection is always correct and has no delay.",
    "Points take time to move. While moving they are neither NORMAL nor REVERSE.",
    "The line ends at both stations, so trains never appear or disappear.",
    "At reset, no block holds more than one train and every train is standing in a platform.",
    "A train may wait at a green signal for any length of time.",
  ],
};
