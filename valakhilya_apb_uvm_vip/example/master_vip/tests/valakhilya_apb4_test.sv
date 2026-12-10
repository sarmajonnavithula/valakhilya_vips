// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_apb4_test.sv
// Purpose : APB4 traffic on the bus the design is built for.
// Version : 3.0.1

`ifndef VALAKHILYA_APB4_TEST_GUARD
`define VALAKHILYA_APB4_TEST_GUARD

class valakhilya_apb4_test extends valakhilya_base_test;

  `uvm_component_utils(valakhilya_apb4_test)

  function new(string name = "valakhilya_apb4_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction : new

  virtual function valakhilya_apb_uvm_vip_apb_version bus_version();
    return APB4;
  endfunction : bus_version

  virtual function void configure();
    master_cfg.min_idle_cycles = 0;
    master_cfg.max_idle_cycles = 5;
  endfunction : configure

  virtual task run_test_body();
    valakhilya_strobe_sequence seq;
    // The scoreboard is on in this test: the strobes are modelled by both the
    // sequence and the scoreboard, and the two models must agree with the
    // design and with each other.
    seq = valakhilya_strobe_sequence::type_id::create("seq");
    if (!seq.randomize() with { base_address == 32'h0000_0200; }) begin
      `uvm_fatal("TEST", "the strobe sequence could not be randomized")
    end
    seq.start(env.master_agt[0].sequencer);
  endtask : run_test_body

endclass : valakhilya_apb4_test

`endif // VALAKHILYA_APB4_TEST_GUARD
