// The safety properties. docs/properties.md says the same things in plain English.
// This module only watches. The formal setup and the simulation both use it.
//
// It does not use the tables in interlock_pkg. Paths and conflicts are written out again here
// from the track drawing, so a wrong table in the RTL cannot also make the check wrong.

module safety #(
  parameter int TRAINS = 4
) (
  input logic                   clk,
  input logic                   rst,
  input logic                   started,        // 0 only in the very first cycle
  input logic [5:0]             route_set,
  input logic [3:0]             signal_green,
  input logic                   pt_cmd_reverse, pt_normal, pt_reverse,
  input logic [TRAINS-1:0][5:0] on,             // the real trains, not the detector inputs
  input logic [TRAINS-1:0]      east
);

  localparam int A1 = 0, A2 = 1, M1 = 2, M2 = 3, B1 = 4, B2 = 5;

  logic [5:0] busy;
  always_comb begin
    busy = '0;
    for (int i = 0; i < TRAINS; i++) busy |= on[i];
  end

  wire moving      = !pt_normal && !pt_reverse;
  wire middle_busy = busy[M1] || busy[M2];

  // Clear paths, read off the drawing.
  wire clear_a1_b1 = !busy[M1] && !busy[B1];
  wire clear_a1_b2 = !busy[M1] && !busy[M2] && !busy[B2];
  wire clear_a2_b2 = !busy[M2] && !busy[B2];
  wire clear_b1_a1 = !busy[M1] && !busy[A1];
  wire clear_b2_a2 = !busy[M2] && !busy[A2];
  wire clear_b2_a1 = !busy[M2] && !busy[M1] && !busy[A1];

  // What was true one clock ago.
  logic past_ok = 1'b0;
  logic past_rst, past_any_route, past_cmd;
  always_ff @(posedge clk) begin
    past_ok        <= started;
    past_rst       <= rst;
    past_any_route <= (route_set != '0);
    past_cmd       <= pt_cmd_reverse;
  end

  // ---------------------------------------------------------------- the pitch
  // P0: never two trains in one block.
  for (genvar i = 0; i < TRAINS; i++) begin : p0_i
    for (genvar j = i + 1; j < TRAINS; j++) begin : p0_j
      always @(posedge clk) if (started)
        P0_ONE_TRAIN_PER_BLOCK: assert ((on[i] & on[j]) == '0);
    end
  end

`ifndef ONLY_P0   // set by the "crash" task, which asks how far a bug can go before trains meet

  always @(posedge clk) if (started) begin
    // -------------------------------------------------------------- the four rules
    // P1: at most one route, or one of the four pairs that can run side by side.
    //                                            bit order: B2_A1 B2_A2 B1_A1 A2_B2 A1_B2 A1_B1
    P1_NO_CONFLICTING_ROUTES: assert (
         (route_set & (route_set - 6'd1)) == '0   // zero or one bit set
      || route_set == 6'b000101                   // A1_B1 with A2_B2
      || route_set == 6'b010001                   // A1_B1 with B2_A2
      || route_set == 6'b001100                   // A2_B2 with B1_A1
      || route_set == 6'b011000);                 // B1_A1 with B2_A2

    // P2: green only if the way ahead is clear and the points are in place and locked.
    P2_GREEN_MEANS_CLEAR_A1: assert (!signal_green[0] || (pt_reverse ? clear_a1_b2 : clear_a1_b1));
    P2_GREEN_MEANS_CLEAR_A2: assert (!signal_green[1] || clear_a2_b2);
    P2_GREEN_MEANS_CLEAR_B1: assert (!signal_green[2] || clear_b1_a1);
    P2_GREEN_MEANS_CLEAR_B2: assert (!signal_green[3] || (pt_reverse ? clear_b2_a1 : clear_b2_a2));
    P2_GREEN_MEANS_POINTS_LOCKED: assert (signal_green == '0
      || (!moving && pt_cmd_reverse == pt_reverse && route_set != '0));
    P2_STRAIGHT_ONLY_SIGNALS: assert (!(signal_green[1] || signal_green[2]) || pt_normal);

    // P3: points stay still under a train, and while a route holds them.
    P3_POINTS_STILL_UNDER_TRAIN: assert (!middle_busy || (!moving && pt_cmd_reverse == pt_reverse));
    P3_POINTS_LOCKED_BY_ROUTE: assert (!past_ok || past_rst || !past_any_route
      || pt_cmd_reverse == past_cmd);

    // P4: every signal is red after reset.
    P4_RED_AFTER_RESET: assert (!past_rst || (signal_green == '0 && route_set == '0));

    // -------------------------------------------------------------- helper facts
    // Not safety rules themselves. Induction starts from any state that passes the assertions,
    // even one the design can never reach, so these rule out the unreachable ones.
    // They are asserted, so they are proved like everything else.
    INV_CMD_MATCHES_ROUTE: assert (
         ((route_set & 6'b100010) == '0 ||  pt_cmd_reverse)
      && ((route_set & 6'b011101) == '0 || !pt_cmd_reverse));
    INV_POINTS_ONE_PLACE: assert (!(pt_normal && pt_reverse));
  end

  // A train covers one unbroken stretch of rail, joined up the way the points lie.
  function automatic logic shape_ok(input logic [5:0] t, input logic n, input logic r);
    case (t)                               // bit order: B2 B1 M2 M1 A2 A1
      6'b000000, 6'b000001, 6'b000010, 6'b000100,
      6'b001000, 6'b010000, 6'b100000:     shape_ok = 1'b1;   // none, or one block
      6'b000101, 6'b101000:                shape_ok = 1'b1;   // A1-M1, M2-B2: either position
      6'b010100, 6'b010101,                                   // M1-B1, A1-M1-B1
      6'b001010, 6'b101010:                shape_ok = n;      // A2-M2, A2-M2-B2
      6'b001100, 6'b001101,                                   // M1-M2, A1-M1-M2
      6'b101100, 6'b101101:                shape_ok = r;      // M1-M2-B2, A1-M1-M2-B2
      default:                             shape_ok = 1'b0;
    endcase
  endfunction

  // Blocks a train in the middle still has to enter before it reaches a platform.
  function automatic logic [5:0] ahead(input logic [5:0] t, input logic e, input logic r);
    ahead = '0;
    if (t[M1] || t[M2]) begin
      if (e)  ahead = r ? 6'b101000 : (t[M1] ? 6'b010000 : 6'b100000);
      if (!e) ahead = r ? 6'b000101 : (t[M1] ? 6'b000001 : 6'b000010);
    end
    ahead = ahead & ~t;
  endfunction

  for (genvar i = 0; i < TRAINS; i++) begin : inv_i
    always @(posedge clk) if (started)
      INV_TRAIN_IN_ONE_PIECE: assert (shape_ok(on[i], pt_normal, pt_reverse));
    for (genvar j = 0; j < TRAINS; j++) begin : inv_j
      if (i != j) begin : other
        always @(posedge clk) if (started)
          INV_WAY_AHEAD_IS_FREE: assert ((ahead(on[i], east[i], pt_reverse) & on[j]) == '0);
      end
    end
  end

`endif

endmodule
