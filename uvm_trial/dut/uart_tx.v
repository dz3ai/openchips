// UART TX for openchips Phase 2B (cocotb DUT). Plain Verilog-2001.
// Baud = clk / baud_div. Frame: start(0) + 8 data (LSB first) + stop(1).
module uart_tx #(parameter BDW = 16) (
    input  wire           clk,
    input  wire           rst_n,
    input  wire [BDW-1:0] baud_div,  // clk cycles per bit
    input  wire           start,     // 1-clk pulse, ignored while busy
    input  wire [7:0]     tx_data,
    output reg            txd,       // idle high
    output reg            tx_done,   // 1-clk pulse at end of stop bit
    output wire           busy
);
    reg  [9:0]     sh;   // {stop, data[7:0], start} — shifted out LSB first
    reg  [BDW-1:0] cnt;
    reg  [4:0]     n;    // bits remaining

    assign busy = (n != 0);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            txd     <= 1'b1;
            sh      <= 10'd0;
            cnt     <= {BDW{1'b0}};
            n       <= 5'd0;
            tx_done <= 1'b0;
        end else begin
            tx_done <= 1'b0;
            if (n == 5'd0) begin
                txd <= 1'b1;                 // idle line high
                if (start) begin
                    sh  <= {1'b1, tx_data, 1'b0};
                    n   <= 5'd10;
                    cnt <= {BDW{1'b0}};
                    txd <= 1'b0;             // start bit begins now
                end
            end else if (cnt == baud_div - 1) begin
                cnt <= {BDW{1'b0}};
                if (n == 5'd1) begin
                    // stop bit duration elapsed -> frame complete
                    n       <= 5'd0;
                    txd     <= 1'b1;
                    tx_done <= 1'b1;
                end else begin
                    sh  <= sh >> 1;
                    n   <= n - 5'd1;
                    txd <= sh[1];            // next bit, LSB first
                end
            end else begin
                cnt <= cnt + 1'b1;
            end
        end
    end
endmodule