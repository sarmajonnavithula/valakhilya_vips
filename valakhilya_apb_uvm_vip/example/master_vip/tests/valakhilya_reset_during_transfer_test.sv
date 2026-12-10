// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_reset_during_transfer_test.sv
// Purpose : reset pulsed during live traffic, then the bus proved usable again.
// Version : 3.0.1

`ifndef VALAKHILYA_RESET_DURING_TRANSFER_TEST_GUARD
`define VALAKHILYA_RESET_DURING_TRANSFER_TEST_GUARD

class valakhilya_reset_during_transfer_test extends valakhilya_base_test;

  `uvm_component_utils(valakhilya_reset_during_transfer_test)

  function new(string name = "valakhilya_reset_during_transfer_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction : new

  // Transfers abandoned at the reset are not evidence about memory, so the
  // scoreboard is off and the recovery sequence carries the expectation.
  virtual function bit scoreboard_enabled();
    return 1'b0;
  endfunction : scoreboard_enabled

  virtual task run_test_body();
    valakhilya_reset_recovery_sequence seq;
    seq = valakhilya_reset_recovery_sequence::type_id::create("seq");
    if (!seq.randomize() with { settle_cycles inside {[4 : 20]}; }) begin
      `uvm_fatal("TEST", "the reset recovery sequence could not be randomized")
    end
    seq.start(env.vseqr);
  endtask : run_test_body

endclass : valakhilya_reset_during_transfer_test

`endif // VALAKHILYA_RESET_DURING_TRANSFER_TEST_GUARD
