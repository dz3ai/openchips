// CDC-sensitive test design for 2E gap measurement.
// Two clock domains (clk_a, clk_b) plus an async reset. Contains a known set of
// intentional CDC defects (BUG1..BUG3) and correct constructs (OK1..OK2) so we can
// measure what an open-source linter / CDC tool actually detects.
//
// Every defect is a REAL register-to-register (or reset) crossing that survives
// synthesis; every sink signal is consumed by an output so nothing is optimized away.
//
//   BUG1  single-bit async control crosses clk_a -> clk_b, captured by a clk_b FF
//         with NO synchronizer                (sink: cfg_b_r, output cfg_obs_b)
//   BUG2  8-bit bus crosses clk_a -> clk_b, captured by a clk_b FF with NO gray
//         code / handshake                    (sink: bus_b_r, output data_out_b)
//   BUG3  async reset generated in clk_a domain used as the async reset of a clk_b
//         FF, no reset synchronizer           (sink: bug3_q, output bug3_obs_b)
//   OK1   single-bit correctly synchronized with a 2-FF synchronizer (ok_sync_b)
//   OK2   FIFO pointer correctly gray-coded across domains      (full_a)

module cdc_sensitive (
    input  wire       clk_a,
    input  wire       clk_b,
    input  wire       rst_a_n,     // async reset, originates in clk_a domain
    input  wire       rst_b_n,     // async reset, originates in clk_b domain
    input  wire [7:0] data_in,
    input  wire       cfg_update,  // async control, originates in clk_a domain
    input  wire       push_a,
    output wire [7:0] data_out_b,
    output wire       ok_sync_b,
    output wire       full_a,
    output wire       cfg_obs_b,
    output wire       bug3_obs_b
);

    // ------------------------------------------------------------------
    // clk_a domain: source logic
    // ------------------------------------------------------------------
    reg [7:0] src_reg;
    reg       src_valid;
    always @(posedge clk_a or negedge rst_a_n) begin
        if (!rst_a_n) begin
            src_reg   <= 8'b0;
            src_valid <= 1'b0;
        end else begin
            src_reg   <= data_in;
            src_valid <= push_a;
        end
    end

    // Gray-coded FIFO-style write pointer (correct construct OK2 source side).
    reg [2:0] wptr_bin, wptr_gray;
    always @(posedge clk_a or negedge rst_a_n) begin
        if (!rst_a_n)      wptr_bin <= 3'b0;
        else if (push_a)   wptr_bin <= wptr_bin + 3'b1;
    end
    always @(*) wptr_gray = wptr_bin ^ (wptr_bin >> 1);

    // Async reset re-timed in clk_a domain but then used raw in clk_b (BUG3 source).
    reg rst_a_q;
    always @(posedge clk_a or negedge rst_a_n) begin
        if (!rst_a_n) rst_a_q <= 1'b0; else rst_a_q <= 1'b1;
    end

    // ------------------------------------------------------------------
    // clk_b domain: sink logic
    // ------------------------------------------------------------------

    // BUG1: single-bit async control captured directly in clk_b, no synchronizer.
    reg cfg_b_r;
    always @(posedge clk_b) begin
        cfg_b_r <= cfg_update;          // <-- unsynchronized single-bit crossing
    end
    assign cfg_obs_b = cfg_b_r;

    // OK1: single-bit correctly synchronized (2-FF).
    reg ok_sync_r1, ok_sync_r2;
    always @(posedge clk_b or negedge rst_b_n) begin
        if (!rst_b_n) begin ok_sync_r1 <= 1'b0; ok_sync_r2 <= 1'b0; end
        else          begin ok_sync_r1 <= src_valid; ok_sync_r2 <= ok_sync_r1; end
    end
    assign ok_sync_b = ok_sync_r2;

    // OK2: gray pointer sampled in clk_b (gray code makes single-bit change safe).
    reg [2:0] rptr_gray;
    always @(posedge clk_b or negedge rst_b_n) begin
        if (!rst_b_n) rptr_gray <= 3'b0;
        else          rptr_gray <= wptr_gray;
    end
    assign full_a = (wptr_gray == {~rptr_gray[2:1], rptr_gray[0]});

    // BUG2: 8-bit bus captured in clk_b with no gray code / handshake.
    reg [7:0] bus_b_r1, bus_b_r2;
    always @(posedge clk_b or negedge rst_b_n) begin
        if (!rst_b_n) begin bus_b_r1 <= 8'b0; bus_b_r2 <= 8'b0; end
        else          begin bus_b_r1 <= src_reg; bus_b_r2 <= bus_b_r1; end
    end
    assign data_out_b = bus_b_r2;

    // BUG3: clk_a-domain reset used as async reset of a clk_b flop, no reset sync.
    reg bug3_q;
    always @(posedge clk_b or negedge rst_a_q) begin
        if (!rst_a_q) bug3_q <= 1'b0;
        else          bug3_q <= ok_sync_b;   // <-- reset-domain crossing
    end
    assign bug3_obs_b = bug3_q;

endmodule