// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : tb_top.sv
// Purpose : the slave example's testbench: clock, reset, interface, DUT, run_test.
// Version : 3.0.1

// THE SLAVE EXAMPLE TESTBENCH
// =========================================================================
//
// The pins, and only the pins. Everything that judges lives in the VIP
// environment or in a test.
//
//   1. The clock, 50 MHz by default; the timescale is 1ns/1ps, which is what
//      gives the VIP's clocking blocks their 1 ns skew. The design drives and
//      samples at the clock edge, the VIP at its skew, so the two never
//      contend for a pin in the same instant.
//
//   2. The reset. presetn is a variable of the interface; this module asserts
//      it at time zero and releases it after RESET_CYCLES edges. A test may
//      pulse it again, which is how the reset test cuts a transfer in half.
//
//   3. The design under test is a MASTER: it drives the request pins and
//      samples the response pins, and the VIP's slave agent answers it.
//
//   4. Three handles go into the configuration database before run_test: the
//      virtual interface of the bus, the control bundle the test uses to tell
//      the design what to run, and nothing else. What the design observed is
//      read from the same control bundle by the checker.
//
// =========================================================================

`timescale 1ns/1ps

module tb_top;

  import uvm_pkg::*;
  `include "uvm_macros.svh"
  import valakhilya_apb_uvm_vip_package::*;
  import valakhilya_slave_tb_package::*;

  parameter int unsigned CLOCK_PERIOD_NS = 20;    // 50 MHz
  parameter int unsigned RESET_CYCLES    = 5;
  parameter int unsigned ADDR_BITS       = 12;

  // ---- the clock --------------------------------------------------------

  logic pclk = 1'b0;

  always #(CLOCK_PERIOD_NS/2) pclk = ~pclk;

  // ---- the bundles ------------------------------------------------------

  valakhilya_apb_uvm_vip_interface vip_if (.pclk(pclk));
  valakhilya_slave_control_if     control_if ();

  // ---- the design under test: an APB master -----------------------------

  valakhilya_apb_master_stimulus #(
    .ADDR_BITS (ADDR_BITS)
  ) dut (
    .pclk                  (pclk),
    .presetn               (vip_if.presetn),
    .paddr                 (vip_if.paddr[ADDR_BITS-1:0]),
    .psel                  (vip_if.psel),
    .penable               (vip_if.penable),
    .pwrite                (vip_if.pwrite),
    .pwdata                (vip_if.pwdata),
    .pstrb                 (vip_if.pstrb),
    .pprot                 (vip_if.pprot),
    .prdata                (vip_if.prdata),
    .pready                (vip_if.pready),
    .pslverr               (vip_if.pslverr),
    .start                 (control_if.start),
    .num_transfers         (control_if.num_transfers),
    .base_address          (control_if.base_address),
    .expected_wait_states  (control_if.expected_wait_states),
    .expect_error          (control_if.expect_error),
    .partial_writes        (control_if.partial_writes),
    .done                  (control_if.done),
    .completed_transfers   (control_if.completed_transfers),
    .observed_wait_states  (control_if.observed_wait_states),
    .wait_mismatch_count   (control_if.wait_mismatch_count),
    .data_mismatch_count   (control_if.data_mismatch_count),
    .error_mismatch_count  (control_if.error_mismatch_count)
  );

  // ---- reset ------------------------------------------------------------

  initial begin
    vip_if.presetn = 1'b0;
    repeat (RESET_CYCLES) @(posedge pclk);
    vip_if.presetn = 1'b1;
  end

  // The response pins belong to the slave agent. They are set to idle at time
  // zero only so that nothing reaches the design as an X before the first
  // answer is driven.
  initial begin
    vip_if.prdata  = '0;
    vip_if.pready  = 1'b0;
    vip_if.pslverr = 1'b0;
  end

  // ---- one run ----------------------------------------------------------

  initial begin
    control_if.start                = 1'b0;
    control_if.num_transfers        = 1;
    control_if.base_address         = 32'h0000_0100;
    control_if.expected_wait_states = 0;
    control_if.expect_error         = 1'b0;
    control_if.partial_writes       = 1'b0;

    uvm_config_db #(virtual valakhilya_apb_uvm_vip_interface)::set(
        null, "*", "vif", vip_if);
    uvm_config_db #(virtual valakhilya_slave_control_if)::set(
        null, "*", "tb_control", control_if);

    run_test();
  end

endmodule : tb_top
