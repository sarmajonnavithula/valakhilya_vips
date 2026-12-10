// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_slave_single_transfer_test.sv
// Purpose : the smallest proof of the slave: one write, one read, no wait states.
// Version : 3.0.1

// One transfer is enough to prove the whole path: the slave latches the setup
// phase, answers in the first access cycle with pready already high, stores the
// word, and returns it on the read. A slave that answered one cycle late, or
// one byte lane off, fails here before any other test is worth reading.
// =========================================================================

`ifndef VALAKHILYA_SLAVE_SINGLE_TRANSFER_TEST_GUARD
`define VALAKHILYA_SLAVE_SINGLE_TRANSFER_TEST_GUARD

class valakhilya_slave_single_transfer_test extends valakhilya_slave_base_test;

  `uvm_component_utils(valakhilya_slave_single_transfer_test)

  function new(string name = "valakhilya_slave_single_transfer_test",
               uvm_component parent = null);
    super.new(name, parent);
  endfunction : new

  virtual function int unsigned num_transfers();
    return 1;
  endfunction : num_transfers

  virtual function int unsigned expected_wait_states();
    return 0;
  endfunction : expected_wait_states

endclass : valakhilya_slave_single_transfer_test

`endif // VALAKHILYA_SLAVE_SINGLE_TRANSFER_TEST_GUARD
