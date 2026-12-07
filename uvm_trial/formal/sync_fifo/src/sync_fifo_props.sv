// Phase 2C — SymbiYosys formal properties for sync_fifo
// DUT: ../dut/sync_fifo.sv  (WIDTH=8, DEPTH=16)
//
// yosys 0.71 toolchain limits (empirically mapped 2026-12-07):
//   - SVA subset = boolean-only `assert/assume/cover property`; clocking
//     events `@(posedge clk)`, `|->`, `|=>`, `##N`, `disable iff` unsupported
//     -> sequential properties use shadow registers + clocked immediate assert
//   - hierarchical references (dut.count) do NOT resolve in the slang frontend
//     -> all properties are stated at the DUT interface (ports only).
//     Internal-state invariants are expressed as their observable consequences:
//     count > DEPTH can only surface as "full deasserts without a read".
//
// Property set (impl-plan 2C: empty/full safety):
//   combinational: full/empty mutex; reset forces empty & not-full
//   sequential:    no overflow / no underflow (flags hold unless opposite op)
//                 empty+write => non-empty; full+read => non-full
//                 simultaneous rw at empty: push wins
//                 rd_data holds when reads blocked
//   covers:        full / empty reachable (anti-vacuity)
//
// wr_en / rd_en / wr_data / rst_n are free inputs: the proof covers every
// environment behavior and every reset sequence.

module sync_fifo_props #(
    parameter WIDTH = 8,
    parameter DEPTH = 16
)(
    input  logic             clk,
    input  logic             rst_n,
    input  logic             wr_en,
    input  logic             rd_en,
    input  logic [WIDTH-1:0] wr_data
);

    logic             full, empty;
    logic [WIDTH-1:0] rd_data;

    sync_fifo #(
        .WIDTH (WIDTH),
        .DEPTH (DEPTH)
    ) dut (
        .clk     (clk),
        .rst_n   (rst_n),
        .wr_en   (wr_en),
        .wr_data (wr_data),
        .full    (full),
        .rd_en   (rd_en),
        .rd_data (rd_data),
        .empty   (empty)
    );

    // shadow registers: values as seen one cycle before the current edge.
    // `initial` is REQUIRED in formal (verified 2026-12-07): without it the
    // shadow FFs power up in an arbitrary solver-chosen state, inconsistent
    // with the DUT, and the first-edge checks produce false counterexamples
    // (basecase fails at step 1 while induction passes). With init=0 the
    // first-cycle checks are vacuous (prev_* not yet warmed) instead.
    logic             prev_full, prev_empty, prev_wr_en, prev_rd_en;
    logic [WIDTH-1:0] prev_rd_data;

    initial begin
        prev_full    = 1'b0;
        prev_empty   = 1'b0;
        prev_wr_en   = 1'b0;
        prev_rd_en   = 1'b0;
        prev_rd_data = '0;
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            prev_full    <= 1'b0;
            prev_empty   <= 1'b0;
            prev_wr_en   <= 1'b0;
            prev_rd_en   <= 1'b0;
            prev_rd_data <= '0;
        end else begin
            prev_full    <= full;
            prev_empty   <= empty;
            prev_wr_en   <= wr_en;
            prev_rd_en   <= rd_en;
            prev_rd_data <= rd_data;
        end
    end

    // ------------------------------------------------------------------
    // combinational invariants — checked at every model step
    // ------------------------------------------------------------------
    a_full_empty_mutex:     assert property (!(full && empty));
    a_reset_forces_empty:   assert property (rst_n || empty);
    a_reset_forces_not_full: assert property (rst_n || !full);

    // ------------------------------------------------------------------
    // sequential safety — shadow-register pattern. At edge E the clocked
    // assertion reads pre-edge state; prev_* hold values captured at edge
    // E-1, so each check is the transition relation S_{E-1} = F(S_{E-2}).
    // ------------------------------------------------------------------
    always @(posedge clk) begin
        if (rst_n) begin
            // full stays full unless popped — catches writes leaking
            // through a full FIFO (count > DEPTH surfaces as full dropping)
            a_no_overflow: assert (!(prev_full && !prev_rd_en) || full);
            // empty stays empty unless pushed — catches reads leaking
            // through an empty FIFO (count underflow surfaces as empty dropping)
            a_no_underflow: assert (!(prev_empty && !prev_wr_en) || empty);
            // empty + write => non-empty next cycle (push accepted)
            a_empty_recovers: assert (!(prev_empty && prev_wr_en) || !empty);
            // full + read => non-full next cycle (pop accepted)
            a_full_recovers: assert (!(prev_full && prev_rd_en) || !full);
            // simultaneous rw at empty: push wins, pop blocked
            a_simul_rw_at_empty: assert (!(prev_empty && prev_wr_en && prev_rd_en)
                                        || !empty);
            // registered output holds while reads are blocked
            a_rd_data_holds: assert (!(prev_empty && !prev_rd_en)
                                     || (rd_data == prev_rd_data));
        end
    end

    // ------------------------------------------------------------------
    // anti-vacuity covers — the states the proofs talk about must occur
    // ------------------------------------------------------------------
    c_full_reachable:  cover property (full);
    c_empty_reachable: cover property (empty);

endmodule