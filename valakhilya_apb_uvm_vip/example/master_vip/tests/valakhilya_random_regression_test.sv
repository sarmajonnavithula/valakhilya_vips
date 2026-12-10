// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_random_regression_test.sv
// Purpose : seeded random traffic, the coverage vehicle of the regression.
// Version : 3.0.1

`ifndef VALAKHILYA_RANDOM_REGRESSION_TEST_GUARD
`define VALAKHILYA_RANDOM_REGRESSION_TEST_GUARD

class valakhilya_random_regression_test extends valakhilya_base_test;

  `uvm_component_utils(valakhilya_random_regression_test)

  rand int unsigned num_writes;

  constraint c_size { num_writes inside {[16 : 120]}; }

  function new(string name = "valakhilya_random_regression_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction : new

  virtual function void configure();
    master_cfg.min_idle_cycles = 0;
    master_cfg.max_idle_cycles = 8;
  endfunction : configure

  virtual task run_test_body();
    valakhilya_random_sequence seq;
    seq = valakhilya_random_sequence::type_id::create("seq");
    if (!seq.randomize() with { num_writes inside {[32 : 96]}; }) begin
      `uvm_fatal("TEST", "the random sequence could not be randomized")
    end
    `uvm_info("TEST", $sformatf("random traffic: %0d writes", seq.num_writes), UVM_MEDIUM)
    seq.start(env.master_agt[0].sequencer);
  endtask : run_test_body

endclass : valakhilya_random_regression_test

`endif // VALAKHILYA_RANDOM_REGRESSION_TEST_GUARD
