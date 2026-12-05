// UVM testbench for sync_fifo - Phase 1B (v2: pipelined monitor, no clocking blocks)
`ifndef SYNC_FIFO_TB_SV
`define SYNC_FIFO_TB_SV

import uvm_pkg::*;
`include "uvm_macros.svh"

// ---------- interface ----------
interface fifo_if(input logic clk, input logic rst_n);
  logic        wr_en;
  logic [7:0]  wr_data;
  logic        full;
  logic        rd_en;
  logic [7:0]  rd_data;
  logic        empty;
endinterface

// ---------- transaction ----------
class fifo_txn extends uvm_sequence_item;
  rand bit       wr_en;
  rand bit       rd_en;
  rand bit [7:0] wr_data;
  bit      [7:0] rd_data;
  bit            full, empty;

  `uvm_object_utils_begin(fifo_txn)
    `uvm_field_int(wr_en,   UVM_ALL_ON)
    `uvm_field_int(rd_en,   UVM_ALL_ON)
    `uvm_field_int(wr_data, UVM_ALL_ON)
    `uvm_field_int(rd_data, UVM_ALL_ON)
  `uvm_object_utils_end

  function new(string name = "fifo_txn");
    super.new(name);
  endfunction
endclass

// ---------- sequence ----------
class fifo_rand_seq extends uvm_sequence #(fifo_txn);
  `uvm_object_utils(fifo_rand_seq)
  int unsigned n_items = 200;

  function new(string name = "fifo_rand_seq");
    super.new(name);
  endfunction

  task body();
    fifo_txn t;
    repeat (n_items) begin
      t = fifo_txn::type_id::create("t");
      start_item(t);
      if (!t.randomize() with {
          wr_en dist {1 := 6, 0 := 4};
          rd_en dist {1 := 4, 0 := 6};
        }) `uvm_fatal("SEQ", "randomize failed")
      finish_item(t);
    end
  endtask
endclass

// ---------- driver: NBA drive after posedge ----------
class fifo_driver extends uvm_driver #(fifo_txn);
  `uvm_component_utils(fifo_driver)
  virtual fifo_if vif;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(virtual fifo_if)::get(this, "", "vif", vif))
      `uvm_fatal("DRV", "virtual interface not found")
  endfunction

  task run_phase(uvm_phase phase);
    fifo_txn t;
    vif.wr_en = 0; vif.rd_en = 0;
    // hold idle during reset; first drive happens only after rst_n is high
    wait (vif.rst_n === 1'b1);
    @(posedge vif.clk);
    vif.wr_en <= 0;
    vif.rd_en <= 0;
    forever begin
      seq_item_port.get_next_item(t);
      @(posedge vif.clk);
      vif.wr_en   <= t.wr_en;
      vif.wr_data <= t.wr_data;
      vif.rd_en   <= t.rd_en;
      seq_item_port.item_done();
    end
  endtask
endclass

// ---------- monitor: negedge-sampled, pipelined ----------
// Sampling at negedge (all NBAs settled, race-free):
//   At negedge between edges N and N+1:
//     - ctrl signals (wr_en/rd_en/wr_data) = driven at N, DUT consumes at N+1
//     - rd_data = registered at N (result of read consumed at N, if any)
//     - full/empty = state after edge N
// So: at negedge N.5, emit txn for read consumed at N (rd_pend),
//     then record ctrl as the next candidate (consumed at N+1).
class fifo_monitor extends uvm_monitor;
  `uvm_component_utils(fifo_monitor)
  virtual fifo_if vif;
  uvm_analysis_port #(fifo_txn) ap;

  function new(string name, uvm_component parent);
    super.new(name, parent);
    ap = new("ap", this);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(virtual fifo_if)::get(this, "", "vif", vif))
      `uvm_fatal("MON", "virtual interface not found")
  endfunction

  task run_phase(uvm_phase phase);
    bit        rd_pend = 0;
    bit        p_wr;  bit [7:0] p_wdata;  bit p_full, p_empty;
    fifo_txn   t;

    forever begin
      @(negedge vif.clk);
      // A) emit read consumed at the previous posedge, data now settled
      if (rd_pend) begin
        t = fifo_txn::type_id::create("t");
        t.wr_en   = p_wr;
        t.wr_data = p_wdata;
        t.rd_en   = 1;
        t.full    = p_full;
        t.empty   = p_empty;
        t.rd_data = vif.rd_data;
        ap.write(t);
        rd_pend = 0;
      end
      // B) record ctrl that DUT will consume at the next posedge
      if (vif.rd_en) begin
        rd_pend = 1;
        p_wr    = vif.wr_en;
        p_wdata = vif.wr_data;
        p_full  = vif.full;
        p_empty = vif.empty;
      end else if (vif.wr_en) begin
        // write-only: flags are current-state; emit now
        t = fifo_txn::type_id::create("t");
        t.wr_en   = 1;
        t.wr_data = vif.wr_data;
        t.rd_en   = 0;
        t.full    = vif.full;
        t.empty   = vif.empty;
        t.rd_data = '0;
        ap.write(t);
      end
    end
  endtask
endclass

// ---------- scoreboard ----------
class fifo_scoreboard extends uvm_scoreboard;
  `uvm_component_utils(fifo_scoreboard)
  uvm_analysis_imp #(fifo_txn, fifo_scoreboard) analysis_imp;
  bit [7:0] model_q[$];
  int n_checked, n_errors;

  function new(string name, uvm_component parent);
    super.new(name, parent);
    analysis_imp = new("analysis_imp", this);
  endfunction

  function void write(fifo_txn t);
    int unsigned pre_size = model_q.size();
    if (t.wr_en && !t.full) model_q.push_back(t.wr_data);
    if (t.rd_en && !t.empty) begin
      bit [7:0] exp = model_q.pop_front();
      n_checked++;
      if (t.rd_data !== exp) begin
        n_errors++;
        `uvm_error("SCB", $sformatf("data mismatch: got=0x%02h exp=0x%02h (item #%0d)", t.rd_data, exp, n_checked))
      end
    end
    // flags describe the pre-cycle gating state => compare against `before`
    if (t.full  && pre_size != 16) `uvm_error("SCB", "full asserted but model not full")
    if (t.empty && pre_size != 0)  `uvm_error("SCB", "empty asserted but model non-empty")
  endfunction

  function void report_phase(uvm_phase phase);
    if (model_q.size() != 0)
      `uvm_warning("SCB", $sformatf("%0d items never read out (random traffic ended with non-empty FIFO)", model_q.size()))
    `uvm_info("SCB", $sformatf("checked %0d reads, %0d errors", n_checked, n_errors), UVM_LOW)
  endfunction
endclass

// ---------- agent ----------
class fifo_agent extends uvm_agent;
  `uvm_component_utils(fifo_agent)
  fifo_driver    drv;
  fifo_monitor   mon;
  uvm_sequencer #(fifo_txn) sqr;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    drv = fifo_driver::type_id::create("drv", this);
    mon = fifo_monitor::type_id::create("mon", this);
    sqr = new("sqr", this);
  endfunction

  function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    drv.seq_item_port.connect(sqr.seq_item_export);
  endfunction
endclass

// ---------- environment ----------
class fifo_env extends uvm_env;
  `uvm_component_utils(fifo_env)
  fifo_agent      agt;
  fifo_scoreboard scb;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    agt = fifo_agent::type_id::create("agt", this);
    scb = fifo_scoreboard::type_id::create("scb", this);
  endfunction

  function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    agt.mon.ap.connect(scb.analysis_imp);
  endfunction
endclass

// ---------- test ----------
class fifo_test extends uvm_test;
  `uvm_component_utils(fifo_test)
  fifo_env env;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    env = fifo_env::type_id::create("env", this);
  endfunction

  task run_phase(uvm_phase phase);
    fifo_rand_seq seq;
    phase.raise_objection(this, "fifo test running");
    seq = fifo_rand_seq::type_id::create("seq");
    seq.n_items = 200;
    seq.start(env.agt.sqr);
    // drain: let writes finish, then read everything out
    repeat (3) @(posedge env.agt.drv.vif.clk);
    env.agt.drv.vif.wr_en <= 0;
    repeat (20) begin
      @(posedge env.agt.drv.vif.clk);
      env.agt.drv.vif.rd_en <= 1;
    end
    env.agt.drv.vif.rd_en <= 0;
    repeat (5) @(posedge env.agt.drv.vif.clk);
    phase.drop_objection(this, "fifo test done");
  endtask

  function void report_phase(uvm_phase phase);
    $write("** UVM FIFO TEST DONE **\n");
  endfunction
endclass

`endif
