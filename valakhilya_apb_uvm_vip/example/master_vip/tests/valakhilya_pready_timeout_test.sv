// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_pready_timeout_test.sv
// Purpose : a design that never answers, and the driver's pready timeout.
// Version : 3.0.1

// THIS TEST IS EXPECTED TO END IN UVM_FATAL
// =========================================================================
//
// The pass condition is that the run stops with the pready timeout fatal,
// naming the transfer and its cycle count. The fatal is raised by the driver,
// the only component holding both the item's threshold and the cycle count. The
// make target matches the message id
// VALAKHILYA_APB_UVM_VIP_MESSAGE_MASTER_DRIVER_0010 and treats that fatal as a
// pass and any other outcome as a failure; without that, a test whose whole
// purpose is to prove a fatal would be counted as a broken run.
//
// =========================================================================

`ifndef VALAKHILYA_PREADY_TIMEOUT_TEST_GUARD
`define VALAKHILYA_PREADY_TIMEOUT_TEST_GUARD

class valakhilya_pready_timeout_test extends valakhilya_base_test;

  `uvm_component_utils(valakhilya_pready_timeout_test)

  function new(string name = "valakhilya_pready_timeout_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction : new

  virtual function bit scoreboard_enabled();
    return 1'b0;
  endfunction : scoreboard_enabled

  virtual task run_test_body();
    valakhilya_pready_timeout_sequence seq;

    // The design never asserts pready, and the item carries a timeout the
    // design cannot meet.
    control.never_ready = 1'b1;

    seq = valakhilya_pready_timeout_sequence::type_id::create("seq");
    if (!seq.randomize() with { timeout_cycles == 8; }) begin
      `uvm_fatal("TEST", "the timeout sequence could not be randomized")
    end
    seq.start(env.master_agt[0].sequencer);

    // Reached only if the driver did not time the transfer out, which is the
    // failure this test exists to catch.
    `uvm_error("TEST", "the transfer completed or was abandoned without a pready timeout")
  endtask : run_test_body

endclass : valakhilya_pready_timeout_test

`endif // VALAKHILYA_PREADY_TIMEOUT_TEST_GUARD
