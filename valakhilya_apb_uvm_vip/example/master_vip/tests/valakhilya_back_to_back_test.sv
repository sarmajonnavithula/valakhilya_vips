// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_back_to_back_test.sv
// Purpose : transfers with no idle cycle between them, written and read back.
// Version : 3.0.1

`ifndef VALAKHILYA_BACK_TO_BACK_TEST_GUARD
`define VALAKHILYA_BACK_TO_BACK_TEST_GUARD

class valakhilya_back_to_back_test extends valakhilya_base_test;

  `uvm_component_utils(valakhilya_back_to_back_test)

  function new(string name = "valakhilya_back_to_back_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction : new

  virtual function void configure();
    master_cfg.min_idle_cycles = 0;
    master_cfg.max_idle_cycles = 0;
  endfunction : configure

  virtual task run_test_body();
    valakhilya_back_to_back_sequence seq;
    seq = valakhilya_back_to_back_sequence::type_id::create("seq");
    if (!seq.randomize() with { base_address inside {[32'h0000_0400 : 32'h0000_0500]};
                                 num_words == 24; }) begin
      `uvm_fatal("TEST", "the back-to-back sequence could not be randomized")
    end
    seq.start(env.master_agt[0].sequencer);
  endtask : run_test_body

endclass : valakhilya_back_to_back_test

`endif // VALAKHILYA_BACK_TO_BACK_TEST_GUARD
