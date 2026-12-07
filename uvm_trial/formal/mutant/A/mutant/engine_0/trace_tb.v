`ifndef VERILATOR
module testbench;
  reg [4095:0] vcdfile;
  reg clock;
`else
module testbench(input clock, output reg genclock);
  initial genclock = 1;
`endif
  reg genclock = 1;
  reg [31:0] cycle = 0;
  wire [0:0] PI_clk = clock;
  reg [0:0] PI_rst_n;
  reg [0:0] PI_rd_en;
  reg [7:0] PI_wr_data;
  reg [0:0] PI_wr_en;
  sync_fifo_props UUT (
    .clk(PI_clk),
    .rst_n(PI_rst_n),
    .rd_en(PI_rd_en),
    .wr_data(PI_wr_data),
    .wr_en(PI_wr_en)
  );
`ifndef VERILATOR
  initial begin
    if ($value$plusargs("vcd=%s", vcdfile)) begin
      $dumpfile(vcdfile);
      $dumpvars(0, testbench);
    end
    #5 clock = 0;
    while (genclock) begin
      #5 clock = 0;
      #5 clock = 1;
    end
  end
`endif
  initial begin
`ifndef VERILATOR
    #1;
`endif
    // UUT.$auto$async2sync.\cc:107:execute$542  = 1'b0;
    // UUT.$auto$async2sync.\cc:116:execute$546  = 1'b1;
    // UUT.$auto$async2sync.\cc:116:execute$552  = 1'b1;
    // UUT.$auto$async2sync.\cc:116:execute$558  = 1'b1;
    // UUT.$auto$async2sync.\cc:116:execute$564  = 1'b1;
    // UUT.$auto$async2sync.\cc:116:execute$570  = 1'b1;
    // UUT.$auto$async2sync.\cc:116:execute$576  = 1'b1;
    // UUT.$auto$async2sync.\cc:253:execute$532  = 1'b0;
    // UUT.$auto$async2sync.\cc:253:execute$534  = 1'b0;
    // UUT.$auto$async2sync.\cc:253:execute$536  = 1'b0;
    // UUT.$auto$async2sync.\cc:253:execute$538  = 1'b0;
    // UUT.$auto$async2sync.\cc:253:execute$540  = 8'b00000000;
    UUT.dut._witness_.anyinit_procdff_376 = 8'b00010000;
    UUT.dut._witness_.anyinit_procdff_381 = 4'b1101;
    UUT.dut._witness_.anyinit_procdff_386 = 4'b0101;
    UUT.dut._witness_.anyinit_procdff_391 = 5'b10000;
    UUT.dut.\mem[0]  = 8'b00000000;
    UUT.dut.\mem[10]  = 8'b00000001;
    UUT.dut.\mem[11]  = 8'b00000001;
    UUT.dut.\mem[12]  = 8'b00000001;
    UUT.dut.\mem[13]  = 8'b00000001;
    UUT.dut.\mem[14]  = 8'b00000000;
    UUT.dut.\mem[15]  = 8'b00000000;
    UUT.dut.\mem[1]  = 8'b00000000;
    UUT.dut.\mem[2]  = 8'b00000000;
    UUT.dut.\mem[3]  = 8'b00000000;
    UUT.dut.\mem[4]  = 8'b00000000;
    UUT.dut.\mem[5]  = 8'b00000000;
    UUT.dut.\mem[6]  = 8'b00000000;
    UUT.dut.\mem[7]  = 8'b00000000;
    UUT.dut.\mem[8]  = 8'b00000000;
    UUT.dut.\mem[9]  = 8'b00000000;

    // state 0
    PI_rst_n = 1'b1;
    PI_rd_en = 1'b1;
    PI_wr_data = 8'b00100010;
    PI_wr_en = 1'b1;
  end
  always @(posedge clock) begin
    // state 1
    if (cycle == 0) begin
      PI_rst_n <= 1'b1;
      PI_rd_en <= 1'b1;
      PI_wr_data <= 8'b10000000;
      PI_wr_en <= 1'b0;
    end

    // state 2
    if (cycle == 1) begin
      PI_rst_n <= 1'b0;
      PI_rd_en <= 1'b0;
      PI_wr_data <= 8'b00000000;
      PI_wr_en <= 1'b0;
    end

    genclock <= cycle < 2;
    cycle <= cycle + 1;
  end
endmodule
