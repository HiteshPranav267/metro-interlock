// The world outside the interlocking: the trains, the block detectors and the points machine.
// Used by both the simulation and the formal setup, so they agree on how trains behave.
// Four trains is the most there can ever be: they start in platforms and there are four.

import interlock_pkg::*;   // up here because Yosys does not accept it after the module name

module railway
#(
  parameter int TRAINS = 4
) (
  input  logic                               clk,
  input  logic                               load,
  input  logic [TRAINS-1:0][NUM_BLOCKS-1:0]  start_on,
  input  logic [TRAINS-1:0]                  start_east,
  input  logic                               start_reverse,
  input  logic [NUM_SIGNALS-1:0]             signal_green,
  input  logic                               pt_cmd_reverse,
  input  logic [TRAINS-1:0]                  go_front, go_rear, turn,
  input  logic                               pt_finish,    // moving points arrive this cycle
  output logic [TRAINS-1:0][NUM_BLOCKS-1:0]  on,
  output logic [TRAINS-1:0]                  east,
  output logic [NUM_BLOCKS-1:0]              occupied,
  output logic                               pt_normal,    // both are 0 while the points move
  output logic                               pt_reverse,
  output logic [TRAINS-1:0]                  at_red, at_end, can_pull_in, can_turn
);

  for (genvar i = 0; i < TRAINS; i++) begin : trains
    train t (
      .clk, .load, .signal_green, .pt_reverse,
      .start_on(start_on[i]), .start_east(start_east[i]),
      .go_front(go_front[i]), .go_rear(go_rear[i]), .turn(turn[i]),
      .on(on[i]), .east(east[i]),
      .at_red(at_red[i]), .at_end(at_end[i]), .can_pull_in(can_pull_in[i]), .can_turn(can_turn[i])
    );
  end

  // Perfect detection: a block reads occupied exactly when some train is on it.
  always_comb begin
    occupied = '0;
    for (int i = 0; i < TRAINS; i++) occupied |= on[i];
  end

  // The points leave their position one cycle after the command changes, and arrive when
  // pt_finish says so. That can take any number of cycles.
  always_ff @(posedge clk) begin
    if (load) begin
      pt_normal  <= !start_reverse;
      pt_reverse <=  start_reverse;
    end else if (!pt_normal && !pt_reverse) begin
      pt_normal  <= pt_finish && !pt_cmd_reverse;
      pt_reverse <= pt_finish &&  pt_cmd_reverse;
    end else begin
      if (pt_cmd_reverse)  pt_normal  <= 1'b0;
      if (!pt_cmd_reverse) pt_reverse <= 1'b0;
    end
  end

endmodule
