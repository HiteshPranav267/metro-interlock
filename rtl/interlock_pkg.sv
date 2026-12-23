// Names and tables from docs/layout.md.
// Default taken, not yet confirmed by Hitesh.
//
// Each table has one row per route. Rows are written from route 5 down to route 0,
// because the leftmost part of a vector is its highest bits.

package interlock_pkg;

  localparam int NUM_BLOCKS  = 6;
  localparam int NUM_ROUTES  = 6;
  localparam int NUM_SIGNALS = 4;

  // Every table below has rows of 6 bits, stored end to end in one long vector.
  // TABLE[6*r +: 6] is row r: start at bit 6*r and take 6 bits upwards.
  //
  // A two-dimensional table would look nicer, but Yosys 0.72 reads one in a package wrongly and
  // gives no warning: TABLE[2] becomes bit 2 instead of row 2.

  // Block numbers, west to east.
  localparam int BLK_A1 = 0;
  localparam int BLK_A2 = 1;
  localparam int BLK_M1 = 2;
  localparam int BLK_M2 = 3;
  localparam int BLK_B1 = 4;
  localparam int BLK_B2 = 5;

  localparam int SIG_A1 = 0;
  localparam int SIG_A2 = 1;
  localparam int SIG_B1 = 2;
  localparam int SIG_B2 = 3;

  localparam int RT_A1_B1 = 0;
  localparam int RT_A1_B2 = 1;
  localparam int RT_A2_B2 = 2;
  localparam int RT_B1_A1 = 3;
  localparam int RT_B2_A2 = 4;
  localparam int RT_B2_A1 = 5;

  // Blocks that must be clear.              bit order: B2 B1 M2 M1 A2 A1
  localparam logic [35:0] ROUTE_BLOCKS = {
    6'b001101,  // RT_B2_A1: M2 M1 A1
    6'b001010,  // RT_B2_A2: M2 A2
    6'b000101,  // RT_B1_A1: M1 A1
    6'b101000,  // RT_A2_B2: M2 B2
    6'b101100,  // RT_A1_B2: M1 M2 B2
    6'b010100   // RT_A1_B1: M1 B1
  };

  // The platform the train starts from.
  localparam logic [35:0] ROUTE_START = {
    6'b100000,  // RT_B2_A1
    6'b100000,  // RT_B2_A2
    6'b010000,  // RT_B1_A1
    6'b000010,  // RT_A2_B2
    6'b000001,  // RT_A1_B2
    6'b000001   // RT_A1_B1
  };

  // The platform the train ends in.
  localparam logic [35:0] ROUTE_END = {
    6'b000001,  // RT_B2_A1
    6'b000010,  // RT_B2_A2
    6'b000001,  // RT_B1_A1
    6'b100000,  // RT_A2_B2
    6'b100000,  // RT_A1_B2
    6'b010000   // RT_A1_B1
  };

  // Routes that must never be set together.  bit order: route 5 down to route 0
  localparam logic [35:0] ROUTE_CONFLICTS = {
    6'b011111,  // RT_B2_A1: everything else
    6'b100110,  // RT_B2_A2: RT_B2_A1 RT_A2_B2 RT_A1_B2
    6'b100011,  // RT_B1_A1: RT_B2_A1 RT_A1_B2 RT_A1_B1
    6'b110010,  // RT_A2_B2: RT_B2_A1 RT_B2_A2 RT_A1_B2
    6'b111101,  // RT_A1_B2: everything else
    6'b101010   // RT_A1_B1: RT_B2_A1 RT_B1_A1 RT_A1_B2
  };

  // 1 = the route needs PT_M at REVERSE.    bit order: route 5 down to route 0
  localparam logic [NUM_ROUTES-1:0] ROUTE_REVERSE = 6'b100010;

  // Which routes each signal controls.
  localparam logic [35:0] SIGNAL_ROUTES = {
    12'b0,      // unused, four signals only
    6'b110000,  // SIG_B2: RT_B2_A1 RT_B2_A2
    6'b001000,  // SIG_B1: RT_B1_A1
    6'b000100,  // SIG_A2: RT_A2_B2
    6'b000011   // SIG_A1: RT_A1_B2 RT_A1_B1
  };

endpackage
