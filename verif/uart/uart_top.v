// UART top for cocotb (Phase 2B). LOOPBACK=1 wires txd->rxd internally;
// LOOPBACK=0 exposes rxd as a top-level input for bit-bang driving.
module uart_top #(parameter LOOPBACK = 0) (
    input  wire       clk,
    input  wire       rst_n,
    input  wire [15:0] baud_div,
    // TX side
    input  wire       start,
    input  wire [7:0] tx_data,
    output wire       txd,
    output wire       tx_done,
    output wire       tx_busy,
    // RX side
    input  wire       rxd,
    output wire [7:0] rx_data,
    output wire       rx_done,
    output wire       rx_err,
    output wire       rx_busy
);
    wire rxd_sel = (LOOPBACK != 0) ? txd : rxd;

    uart_tx #(.BDW(16)) u_tx (
        .clk      (clk),
        .rst_n    (rst_n),
        .baud_div (baud_div),
        .start    (start),
        .tx_data  (tx_data),
        .txd      (txd),
        .tx_done  (tx_done),
        .busy     (tx_busy)
    );

    uart_rx #(.BDW(16)) u_rx (
        .clk      (clk),
        .rst_n    (rst_n),
        .baud_div (baud_div),
        .rxd      (rxd_sel),
        .rx_data  (rx_data),
        .rx_done  (rx_done),
        .rx_err   (rx_err),
        .busy     (rx_busy)
    );
endmodule