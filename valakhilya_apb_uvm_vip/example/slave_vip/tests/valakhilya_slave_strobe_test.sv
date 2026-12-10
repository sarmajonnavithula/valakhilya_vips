// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_slave_strobe_test.sv
// Purpose : APB4 strobes select the byte lanes a write changes.
// Version : 3.0.1

// The master writes the low half of each word, then the high half, alternating:
// index 0 strobes 0011, index 1 strobes 1100, and so on, each index writing its
// own address. The read back is compared with the master's own merged model, so
// a slave that ignored pstrb would return the whole new word and fail, and a
// slave that wrote every lane would fail on the neighbouring half as well.
// =========================================================================

`ifndef VALAKHILYA_SLAVE_STROBE_TEST_GUARD
`define VALAKHILYA_SLAVE_STROBE_TEST_GUARD

class valakhilya_slave_strobe_test extends valakhilya_slave_base_test;

  `uvm_component_utils(valakhilya_slave_strobe_test)

  function new(string name = "valakhilya_slave_strobe_test",
               uvm_component parent = null);
    super.new(name, parent);
  endfunction : new

  virtual function int unsigned num_transfers();
    return 8;
  endfunction : num_transfers

  virtual function bit partial_writes();
    return 1'b1;
  endfunction : partial_writes

endclass : valakhilya_slave_strobe_test

`endif // VALAKHILYA_SLAVE_STROBE_TEST_GUARD
