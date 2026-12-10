// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_apb3_test.sv
// Purpose : the same traffic as the APB4 test, on an APB3 bus.
// Version : 3.0.1

`ifndef VALAKHILYA_APB3_TEST_GUARD
`define VALAKHILYA_APB3_TEST_GUARD

class valakhilya_apb3_test extends valakhilya_base_test;

  `uvm_component_utils(valakhilya_apb3_test)

  function new(string name = "valakhilya_apb3_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction : new

  virtual function valakhilya_apb_uvm_vip_apb_version bus_version();
    return APB3;
  endfunction : bus_version

  virtual task run_test_body();
    valakhilya_back_to_back_sequence seq;
    seq = valakhilya_back_to_back_sequence::type_id::create("seq");
    if (!seq.randomize() with { base_address == 32'h0000_0500; num_words == 16; }) begin
      `uvm_fatal("TEST", "the sequence could not be randomized")
    end
    seq.start(env.master_agt[0].sequencer);
  endtask : run_test_body

endclass : valakhilya_apb3_test

`endif // VALAKHILYA_APB3_TEST_GUARD
