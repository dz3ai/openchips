// MUTANT B — intentionally buggy, formal harness validation ONLY
// bug: read guard removed; reads leak from an empty FIFO (count underflows)
// Synchronous FIFO DUT - Phase 1B test vehicle
// Parameterizable sync FIFO with full/empty flags
module sync_fifo #(
    parameter WIDTH = 8,
    parameter DEPTH = 16,
    localparam AW   = $clog2(DEPTH)
)(
    input  logic             clk,
    input  logic             rst_n,

    // write side
    input  logic             wr_en,
    input  logic [WIDTH-1:0] wr_data,
    output logic             full,

    // read side
    input  logic             rd_en,
    output logic [WIDTH-1:0] rd_data,
    output logic             empty
);

    logic [WIDTH-1:0] mem [DEPTH];
    logic [AW-1:0] wr_ptr, rd_ptr;
    logic [AW:0]   count;

    assign full  = (count == DEPTH);
    assign empty = (count == 0);

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            wr_ptr <= '0;
            rd_ptr <= '0;
            count  <= '0;
            rd_data <= '0;
        end else begin
            // write
            if (wr_en && !full) begin
                mem[wr_ptr] <= wr_data;
                wr_ptr <= wr_ptr + 1'b1;
            end
            // read: registered read data (latency = 1 cycle)
            if (rd_en) begin
                rd_data <= mem[rd_ptr];
                rd_ptr <= rd_ptr + 1'b1;
            end
            // count update
            case ({wr_en && !full, rd_en})
                2'b10:   count <= count + 1'b1;
                2'b01:   count <= count - 1'b1;
                default: count <= count;
            endcase
        end
    end
endmodule
