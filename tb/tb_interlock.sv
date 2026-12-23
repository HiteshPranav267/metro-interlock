// Random simulation of the interlocking with trains moving around it.
// The rules in formal/safety.sv are checked in every cycle.
//
// Options:  +cycles=N       how long to run
//           +start=BBBBBB   which platforms hold a train at the start (B2 B1 M2 M1 A2 A1)
//           +routes=RRRRRR  which routes may be asked for (route 5 down to route 0)
//           +go=P           chance in percent that a train moves when it may
//           +ask=P          chance in percent that a waiting train asks for a route
//           +resets=N       reset about once every N cycles (0 = only at the start)
//           +trace=FILE     write a waveform
//           +verilator+seed+N   random seed

module tb_interlock;
  import interlock_pkg::*;
  localparam int TRAINS = 4;

  logic clk;
  initial begin
    clk = 1'b0;
    forever #5 clk = ~clk;
  end

  logic                              rst = 1'b1, started = 1'b0;
  logic [NUM_ROUTES-1:0]             request = '0, route_set;
  logic [NUM_SIGNALS-1:0]            signal_green;
  logic                              pt_cmd_reverse, pt_normal, pt_reverse, pt_finish = 1'b0;
  logic [NUM_BLOCKS-1:0]             occupied;
  logic [TRAINS-1:0][NUM_BLOCKS-1:0] on, start_on;
  logic [TRAINS-1:0]                 east, start_east = 4'b0011;
  logic                              start_reverse = 1'b0;
  logic [TRAINS-1:0]                 go_front = '0, go_rear = '0, turn = '0;
  logic [TRAINS-1:0]                 at_red, at_end, can_pull_in, can_turn;

  interlock dut (.*);
  railway #(.TRAINS(TRAINS)) world (.load(!started), .*);
  safety  #(.TRAINS(TRAINS)) rules (.*);

  int cycles = 1000, go = 60, ask = 40, resets = 0;
  logic [NUM_BLOCKS-1:0] start = 6'b010011;   // three trains, B2 free
  logic [NUM_ROUTES-1:0] routes = '1;
  string trace;

  function automatic logic chance(input int percent);
    return $urandom_range(99) < percent;
  endfunction

  // Counters, so that a run which never exercised something is noticed.
  int completed [NUM_ROUTES];
  int together = 0, resets_seen = 0, resets_with_train = 0;
  logic [NUM_ROUTES-1:0] last_set = '0;

  function automatic int total();
    total = 0;
    for (int r = 0; r < NUM_ROUTES; r++) total += completed[r];
  endfunction

  initial begin
    void'($value$plusargs("cycles=%d", cycles));
    void'($value$plusargs("go=%d", go));
    void'($value$plusargs("ask=%d", ask));
    void'($value$plusargs("resets=%d", resets));
    void'($value$plusargs("start=%b", start));
    void'($value$plusargs("routes=%b", routes));
    if ($value$plusargs("trace=%s", trace)) begin
      $dumpfile(trace);
      $dumpvars(1, tb_interlock);     // this level only
    end
    // Trains 0 to 3 stand in A1, A2, B1, B2, if there is one there.
    start_on = '0;
    start_on[0][BLK_A1] = start[BLK_A1];
    start_on[1][BLK_A2] = start[BLK_A2];
    start_on[2][BLK_B1] = start[BLK_B1];
    start_on[3][BLK_B2] = start[BLK_B2];

    repeat (cycles) begin
      @(negedge clk);               // choose while everything is steady
      if (started) begin
        rst = (resets != 0) && ($urandom_range(resets - 1) == 0);
        for (int i = 0; i < TRAINS; i++) begin
          go_front[i] = chance(go) && !at_red[i] && !at_end[i];
          go_rear[i]  = chance(go) && can_pull_in[i];
          // At the end of the line, turn round. Now and then turn for no reason.
          turn[i]     = can_turn[i] && !go_front[i] && (at_end[i] ? chance(go) : chance(2));
        end
        pt_finish = chance(50);
        // Ask for routes that have a waiting train. Now and then give up and ask again later,
        // because the interlocking serves requests in a fixed order and could starve one.
        for (int r = 0; r < NUM_ROUTES; r++) begin
          if (route_set[r] || chance(20)) request[r] = 1'b0;
          else if (routes[r] && (occupied & ROUTE_START[6*r +: 6]) != '0 && chance(ask)) request[r] = 1'b1;
        end
      end
    end

    @(negedge clk);
    for (int r = 0; r < NUM_ROUTES; r++) $display("route %0d completed %0d times", r, completed[r]);
    $display("two routes set together in %0d cycles", together);
    $display("resets %0d, of which %0d with a train on the middle blocks", resets_seen, resets_with_train);
    // A railway where nothing moves breaks no rule. Do not let that count as a pass.
    if (total() == 0) $fatal(1, "no route was ever completed, so this run tested nothing");
    $display("DONE %0d cycles, no assertion failed", cycles);
    $finish;
  end

  always @(posedge clk) begin
    started <= 1'b1;
    if (started) begin
      last_set <= rst ? '0 : route_set;
      if ((route_set & (route_set - 1)) != '0) together <= together + 1;
      if (rst) begin
        resets_seen <= resets_seen + 1;
        if (occupied[BLK_M1] || occupied[BLK_M2]) resets_with_train <= resets_with_train + 1;
      end
      for (int r = 0; r < NUM_ROUTES; r++)
        if (last_set[r] && !route_set[r]) completed[r] <= completed[r] + 1;
    end
  end

endmodule
