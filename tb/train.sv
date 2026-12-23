// One train on the track. It knows the shape of the railway and nothing about routes.
// If the points send it the wrong way, it goes the wrong way.
//
// The go_* and turn inputs are the driver's choices. The at_* and can_* outputs say which
// choices break the rules, so the formal setup can forbid them and the simulation can skip them.

import interlock_pkg::*;   // up here because Yosys does not accept it after the module name

module train
(
  input  logic                   clk,
  input  logic                   load,          // place the train, first cycle only
  input  logic [NUM_BLOCKS-1:0]  start_on,      // 0 means this train does not exist
  input  logic                   start_east,
  input  logic [NUM_SIGNALS-1:0] signal_green,
  input  logic                   pt_reverse,
  input  logic                   go_front,      // front enters the next block
  input  logic                   go_rear,       // rear leaves its block
  input  logic                   turn,          // driver changes ends
  output logic [NUM_BLOCKS-1:0]  on,            // blocks this train is standing on
  output logic                   east,          // 1 = heading east
  output logic                   at_red,        // front is at a red signal
  output logic                   at_end,        // no track ahead
  output logic                   can_pull_in,   // on two or more blocks, so the rear may move up
  output logic                   can_turn       // completely inside one platform
);

  localparam logic [NUM_BLOCKS-1:0] ONE = 1;

  // Blocks are numbered west to east, so the front of an eastbound train is its highest block.
  logic [NUM_BLOCKS-1:0] lowest, highest, front, rear, next;

  always_comb begin
    lowest  = '0;
    highest = '0;
    for (int b = 0; b < NUM_BLOCKS; b++)
      if (on[b]) highest = ONE << b;
    for (int b = NUM_BLOCKS - 1; b >= 0; b--)
      if (on[b]) lowest = ONE << b;
  end

  assign front = east ? highest : lowest;
  assign rear  = east ? lowest  : highest;

  // Where the rails lead from the front of the train.
  always_comb begin
    next = '0;
    if (east) begin
      if (front[BLK_A1]) next = ONE << BLK_M1;
      if (front[BLK_A2]) next = ONE << BLK_M2;
      if (front[BLK_M1]) next = pt_reverse ? ONE << BLK_M2 : ONE << BLK_B1;
      if (front[BLK_M2]) next = ONE << BLK_B2;
    end else begin
      if (front[BLK_B1]) next = ONE << BLK_M1;
      if (front[BLK_B2]) next = ONE << BLK_M2;
      if (front[BLK_M2]) next = pt_reverse ? ONE << BLK_M1 : ONE << BLK_A2;
      if (front[BLK_M1]) next = ONE << BLK_A1;
    end
  end

  assign at_red = ( east && front[BLK_A1] && !signal_green[SIG_A1])
               || ( east && front[BLK_A2] && !signal_green[SIG_A2])
               || (!east && front[BLK_B1] && !signal_green[SIG_B1])
               || (!east && front[BLK_B2] && !signal_green[SIG_B2]);
  assign at_end      = (next == '0);
  assign can_pull_in = (front != rear);
  assign can_turn    = (front == rear) && !on[BLK_M1] && !on[BLK_M2] && (on != '0);

  always_ff @(posedge clk) begin
    if (load) begin
      on   <= start_on;
      east <= start_east;
    end else begin
      on   <= (on | (go_front ? next : '0)) & ~(go_rear ? rear : '0);
      east <= east ^ turn;
    end
  end

endmodule
