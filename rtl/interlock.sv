// The interlocking. It sets routes, moves the points and lights the signals.
//
// State: one bit per route (is it set?) and one bit for the points command. 7 flip-flops.
// Single clock, synchronous reset, active high.

import interlock_pkg::*;   // up here because Yosys does not accept it after the module name

module interlock
(
  input  logic                   clk,
  input  logic                   rst,
  input  logic [NUM_ROUTES-1:0]  request,        // ask for a route, held until it is set
  input  logic [NUM_BLOCKS-1:0]  occupied,       // from the block detectors
  input  logic                   pt_normal,      // from the points: both are 0 while moving
  input  logic                   pt_reverse,
  output logic                   pt_cmd_reverse, // to the points: 0 = NORMAL, 1 = REVERSE
  output logic [NUM_ROUTES-1:0]  route_set,
  output logic [NUM_SIGNALS-1:0] signal_green
);

  logic [NUM_ROUTES-1:0] grant, arrived, route_green;
  logic                  points_free;

  // The points may move only if no route holds them and no train is on them.
  assign points_free = (route_set == '0) && !occupied[BLK_M1] && !occupied[BLK_M2];

  // Grant: go through the routes in order. A route granted earlier in the loop counts
  // as set for the later ones, so two requests in the same cycle cannot both win.
  always_comb begin
    grant = '0;
    for (int r = 0; r < NUM_ROUTES; r++) begin
      grant[r] = request[r]
              && !route_set[r]
              && ((route_set | grant) & ROUTE_CONFLICTS[6*r +: 6]) == '0
              && (occupied & ROUTE_BLOCKS[6*r +: 6]) == '0
              && (occupied & ROUTE_START[6*r +: 6]) != '0    // a train is waiting to use it
              && (points_free || pt_cmd_reverse == ROUTE_REVERSE[r]);
    end
  end

  // Arrived: a train is in the last block and nothing is left in the blocks before it.
  always_comb begin
    for (int r = 0; r < NUM_ROUTES; r++)
      arrived[r] = (occupied & ROUTE_END[6*r +: 6]) != '0
                && (occupied & ROUTE_BLOCKS[6*r +: 6] & ~ROUTE_END[6*r +: 6]) == '0;
  end

  always_ff @(posedge clk) begin
    if (rst) route_set <= '0;
    else     route_set <= (route_set & ~arrived) | grant;
  end

  // On reset, keep the points where they are. A train may be standing on them.
  always_ff @(posedge clk) begin
    if (rst)               pt_cmd_reverse <= pt_reverse;
    else if (grant != '0)  pt_cmd_reverse <= (grant & ROUTE_REVERSE) != '0;
  end

  // Green: the route is set, the points have arrived and every block ahead is empty.
  // The train entering the first block turns it red again.
  always_comb begin
    for (int r = 0; r < NUM_ROUTES; r++)
      route_green[r] = route_set[r]
                    && (occupied & ROUTE_BLOCKS[6*r +: 6]) == '0
                    && (ROUTE_REVERSE[r] ? pt_reverse : pt_normal);
    for (int s = 0; s < NUM_SIGNALS; s++)
      signal_green[s] = (route_green & SIGNAL_ROUTES[6*s +: 6]) != '0;
  end

endmodule
