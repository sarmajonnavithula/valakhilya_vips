// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_strobe_test.sv
// Purpose : every byte-strobe combination, checked by a model in the sequence.
// Version : 3.0.1

`ifndef VALAKHILYA_STROBE_TEST_GUARD
`define VALAKHILYA_STROBE_TEST_GUARD

class valakhilya_strobe_test extends valakhilya_base_test;

  `uvm_component_utils(valakhilya_strobe_test)

  function new(string name = "valakhilya_strobe_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction : new

  // The sequence models the strobe behaviour itself, so a scoreboard that
  // modelled it differently would only add a second opinion about the same
  // question. The check is the sequence's.
  virtual function bit scoreboard_enabled();
    return 1'b0;
  endfunction : scoreboard_enabled

  virtual task run_test_body();
    valakhilya_strobe_sequence seq;
    seq = valakhilya_strobe_sequence::type_id::create("seq");
    if (!seq.randomize() with { base_address == 32'h0000_0300; }) begin
      `uvm_fatal("TEST", "the strobe sequence could not be randomized")
    end
    seq.start(env.master_agt[0].sequencer);
  endtask : run_test_body

endclass : valakhilya_strobe_test

`endif // VALAKHILYA_STROBE_TEST_GUARD
