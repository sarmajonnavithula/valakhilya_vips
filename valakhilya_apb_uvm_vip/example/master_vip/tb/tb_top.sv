// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : tb_top.sv
// Purpose : the testbench: clock, reset, the interface, the design under test, run_test.
// Version : 3.0.1

// THE TESTBENCH
// =========================================================================
//
// This module wires and nothing else. Every piece of verification lives in the
// VIP environment or in a test, so that a reader of the testbench can see the
// whole structure of the verification on one page.
//
//   1. The clock. A parameter, so a different frequency is one edit; 50 MHz by
//      default. The timescale is 1ns/1ps, which gives the interface clocking
//      blocks their 1 ns skew: a drive lands 1 ns after the edge, a sample 1 ns
//      before it. The VIP contains no timescale of its own.
//
//   2. The reset. presetn is a variable of the interface. This module asserts
//      it at time zero and releases it after RESET_CYCLES edges; a sequence may
//      pulse it again during a test, which is what the reset test does.
//
//   3. The interface and the design under test share one bundle. The design
//      sees the low ADDR_BITS bits of the address and drives the three response
//      pins; the VIP sees the whole interface.
//
//   4. Two handles go into the configuration database before run_test: the
//      virtual interface, and the control interface the tests use to configure
//      the design's wait states, its refusal to answer, and its strobe mode.
//
//   5. Waveforms. When +DUMP is on the command line, every signal in the
//      hierarchy is written to the file named by +DUMPFILE (dump.vcd by
//      default). The primary waveform for a failing run is the simulator's own
//      database, which the make targets always keep; this is the readable
//      second copy.
//
// =========================================================================

`timescale 1ns/1ps

module tb_top;

  import uvm_pkg::*;
  `include "uvm_macros.svh"
  import valakhilya_apb_uvm_vip_package::*;
  import valakhilya_tb_package::*;

  parameter int unsigned CLOCK_PERIOD_NS = 20;    // 50 MHz
  parameter int unsigned RESET_CYCLES    = 5;
  parameter int unsigned ADDR_BITS       = 12;

  // ---- the clock --------------------------------------------------------

  logic pclk = 1'b0;

  always #(CLOCK_PERIOD_NS/2) pclk = ~pclk;

  // ---- the bundle -------------------------------------------------------

  valakhilya_apb_uvm_vip_interface vip_if (.pclk(pclk));
  valakhilya_tb_control_if        control_if ();

  // ---- the design under test --------------------------------------------

  valakhilya_apb_register_block #(
    .ADDR_BITS (ADDR_BITS)
  ) dut (
    .pclk           (pclk),
    .presetn        (vip_if.presetn),
    .paddr          (vip_if.paddr[ADDR_BITS-1:0]),
    .psel           (vip_if.psel),
    .penable        (vip_if.penable),
    .pwrite         (vip_if.pwrite),
    .pwdata         (vip_if.pwdata),
    .pstrb          (vip_if.pstrb),
    .pprot          (vip_if.pprot),
    .prdata         (vip_if.prdata),
    .pready         (vip_if.pready),
    .pslverr        (vip_if.pslverr),
    .wait_states    (control_if.wait_states),
    .never_ready    (control_if.never_ready),
    .strobes_enable (control_if.strobes_enable)
  );

  // ---- reset ------------------------------------------------------------

  initial begin
    vip_if.presetn = 1'b0;
    repeat (RESET_CYCLES) @(posedge pclk);
    vip_if.presetn = 1'b1;
  end

  // The request and response pins belong to the agents and the design. They are
  // driven to idle at time zero only so that nothing reaches the design as an
  // X between the first edge and the first drive.
  initial begin
    vip_if.paddr  = '0;
    vip_if.pwrite = 1'b0;
    vip_if.pwdata = '0;
    vip_if.pstrb  = '0;
    vip_if.pprot  = '0;
    vip_if.psel   = 1'b0;
    vip_if.penable = 1'b0;
  end

  // ---- one run ----------------------------------------------------------

  initial begin
    control_if.wait_states    = 4'd0;
    control_if.never_ready    = 1'b0;
    control_if.strobes_enable = 1'b1;

    uvm_config_db #(virtual valakhilya_apb_uvm_vip_interface)::set(
        null, "*", "vif", vip_if);
    uvm_config_db #(virtual valakhilya_tb_control_if)::set(
        null, "*", "tb_control", control_if);

    if ($test$plusargs("DUMP")) begin
      string dump_file;
      if (!$value$plusargs("DUMPFILE=%s", dump_file)) dump_file = "dump.vcd";
      $dumpfile(dump_file);
      $dumpvars(0, tb_top);
    end

    run_test();
  end

endmodule : tb_top
