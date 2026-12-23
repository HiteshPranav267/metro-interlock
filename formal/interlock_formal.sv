// Formal setup: the interlocking, the railway around it, the assumptions and the cover goals.
// Everything marked anyseq or anyconst is chosen by the solver, which tries all possibilities.

import interlock_pkg::*;   // up here because Yosys does not accept it after the module name

module interlock_formal
(
  input logic clk
);
  localparam int TRAINS = 4;

  // ---- free choices, new every cycle
  (* anyseq *)   logic                  rst_any;       // reset may strike at any time
  (* anyseq *)   logic [NUM_ROUTES-1:0] request;
  (* anyseq *)   logic [TRAINS-1:0]     go_front, go_rear, turn;
  (* anyseq *)   logic                  pt_finish;
  // ---- free choices, made once
  (* anyconst *) logic [TRAINS-1:0][NUM_BLOCKS-1:0] start_on;
  (* anyconst *) logic [TRAINS-1:0]     start_east;
  (* anyconst *) logic                  start_reverse;

  logic started = 1'b0;
  always_ff @(posedge clk) started <= 1'b1;
  wire rst = rst_any || !started;      // the design is always reset in the first cycle

  logic [NUM_ROUTES-1:0]             route_set;
  logic [NUM_SIGNALS-1:0]            signal_green;
  logic                              pt_cmd_reverse, pt_normal, pt_reverse;
  logic [NUM_BLOCKS-1:0]             occupied;
  logic [TRAINS-1:0][NUM_BLOCKS-1:0] on;
  logic [TRAINS-1:0]                 east, at_red, at_end, can_pull_in, can_turn;

  interlock dut (.*);
  railway #(.TRAINS(TRAINS)) world (.load(!started), .*);
  safety  #(.TRAINS(TRAINS)) rules (.*);

  // ---- assumptions. Each one is in docs/properties.md.
  for (genvar i = 0; i < TRAINS; i++) begin : asm
    wire one_platform = start_on[i] == 6'b000001 || start_on[i] == 6'b000010
                     || start_on[i] == 6'b010000 || start_on[i] == 6'b100000;
    always @(posedge clk) begin
      ASM_START_IN_PLATFORM: assume (start_on[i] == '0 || one_platform);
      if (started) begin
        ASM_STOPS_AT_RED:     assume (!(go_front[i] && at_red[i]));
        ASM_STOPS_AT_END:     assume (!(go_front[i] && at_end[i]));
        ASM_REAR_FOLLOWS:     assume (!go_rear[i] || can_pull_in[i]);
        ASM_TURNS_IN_PLATFORM: assume (!turn[i] || (can_turn[i] && !go_front[i]));
      end
    end
    for (genvar j = i + 1; j < TRAINS; j++) begin : pair
      always @(posedge clk)
        ASM_START_APART: assume ((start_on[i] & start_on[j]) == '0);
    end
  end

  // ---- cover goals: things that must be possible, or the proof is about a dead railway.
  logic [NUM_ROUTES-1:0] last_set, went_green;
  logic                  last_rst;
  always_ff @(posedge clk) begin
    last_set <= route_set;
    last_rst <= rst;
    for (int r = 0; r < NUM_ROUTES; r++)
      went_green[r] <= !rst && route_set[r]
        && (went_green[r] || (occupied & ROUTE_BLOCKS[6*r +: 6]) == '0 && signal_green != '0);
  end

  for (genvar r = 0; r < NUM_ROUTES; r++) begin : cov
    // The route was set, its signal went green, and it was released by a train arriving.
    always @(posedge clk) if (started)
      COV_ROUTE_COMPLETES: cover (went_green[r] && last_set[r] && !route_set[r] && !last_rst
                                  && (occupied & ROUTE_END[6*r +: 6]) != '0);
  end

  // Trains really moving side by side on each compatible pair.
  wire both_middle = occupied[BLK_M1] && occupied[BLK_M2] && pt_normal;
  always @(posedge clk) if (started) begin
    COV_BOTH_EASTBOUND:  cover (both_middle && route_set == 6'b000101);
    COV_BOTH_WESTBOUND:  cover (both_middle && route_set == 6'b011000);
    COV_EVERYDAY:        cover (both_middle && route_set == 6'b010001);
    COV_WRONG_SIDE:      cover (both_middle && route_set == 6'b001100);
    // Three trains on the line and one of them uses the crossover.
    COV_THREE_TRAINS:    cover (on[0] != '0 && on[1] != '0 && on[2] != '0
                                && occupied[BLK_M1] && occupied[BLK_M2] && pt_reverse);
    // A reset strikes while a train is on the crossover, so the proof does include that case.
    COV_RESET_UNDER_TRAIN: cover (last_rst && occupied[BLK_M1] && occupied[BLK_M2] && pt_reverse);
  end

endmodule
