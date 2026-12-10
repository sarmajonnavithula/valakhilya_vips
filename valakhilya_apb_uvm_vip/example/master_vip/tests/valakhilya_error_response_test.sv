// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_error_response_test.sv
// Purpose : refused transfers, each followed by one that must succeed.
// Version : 3.0.1

`ifndef VALAKHILYA_ERROR_RESPONSE_TEST_GUARD
`define VALAKHILYA_ERROR_RESPONSE_TEST_GUARD

class valakhilya_error_response_test extends valakhilya_base_test;

  `uvm_component_utils(valakhilya_error_response_test)

  function new(string name = "valakhilya_error_response_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction : new

  // The scoreboard models memory, not responses: a refused transfer would
  // update a word the design never wrote. The sequence carries the expectation
  // for this test, and the scoreboard is switched off rather than taught a
  // protocol rule it does not own.
  virtual function bit scoreboard_enabled();
    return 1'b0;
  endfunction : scoreboard_enabled

  virtual task run_test_body();
    valakhilya_error_response_sequence seq;
    seq = valakhilya_error_response_sequence::type_id::create("seq");
    if (!seq.randomize() with { num_transactions == 8; }) begin
      `uvm_fatal("TEST", "the error sequence could not be randomized")
    end
    seq.start(env.master_agt[0].sequencer);
  endtask : run_test_body

endclass : valakhilya_error_response_test

`endif // VALAKHILYA_ERROR_RESPONSE_TEST_GUARD
