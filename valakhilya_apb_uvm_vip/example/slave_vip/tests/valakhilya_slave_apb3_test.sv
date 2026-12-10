// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_slave_apb3_test.sv
// Purpose : the slave answers an APB3 master, where a write is always a word.
// Version : 3.0.1

// APB3 has no pstrb, so the configuration switches the built-in memory to
// whole-word writes. The master design writes full words, which is what an APB3
// master can do, and reads them back. This is the test that would fail if the
// slave applied a stale strobe value to an APB3 write.
// =========================================================================

`ifndef VALAKHILYA_SLAVE_APB3_TEST_GUARD
`define VALAKHILYA_SLAVE_APB3_TEST_GUARD

class valakhilya_slave_apb3_test extends valakhilya_slave_base_test;

  `uvm_component_utils(valakhilya_slave_apb3_test)

  function new(string name = "valakhilya_slave_apb3_test",
               uvm_component parent = null);
    super.new(name, parent);
  endfunction : new

  virtual function valakhilya_apb_uvm_vip_apb_version bus_version();
    return APB3;
  endfunction : bus_version

  virtual function int unsigned num_transfers();
    return 6;
  endfunction : num_transfers

  virtual function bit [31:0] base_address();
    return 32'h0000_0200;
  endfunction : base_address

endclass : valakhilya_slave_apb3_test

`endif // VALAKHILYA_SLAVE_APB3_TEST_GUARD
