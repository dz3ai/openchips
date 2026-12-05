// Top-level: connects DUT + interface, runs UVM test
module top;
  logic clk, rst_n;

  initial begin
    clk = 0;
    forever #5ns clk = ~clk;
  end

  initial begin
    rst_n = 0;
    #23ns rst_n = 1;
  end

  fifo_if fif(clk, rst_n);
  sync_fifo dut (
    .clk     (clk),
    .rst_n   (rst_n),
    .wr_en   (fif.wr_en),
    .wr_data (fif.wr_data),
    .full    (fif.full),
    .rd_en   (fif.rd_en),
    .rd_data (fif.rd_data),
    .empty   (fif.empty)
  );

  initial begin
    uvm_config_db#(virtual fifo_if)::set(null, "*", "vif", fif);
    run_test("fifo_test");
  end

  initial begin
    $dumpfile("fifo_uvm.vcd");
    $dumpvars(0, top);
  end
endmodule
