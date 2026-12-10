// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_slave_error_response_test.sv
// Purpose : the slave returns SLVERR when it was told to, and stores nothing.
// Version : 3.0.1

// Error injection is switched on in the configuration, which makes this slave
// answer every transfer with SLVERR. The master design checks two things: that
// pslverr was high on every transfer, and (indirectly) that the write was not
// stored, because it discards an errored write from its own model and would
// therefore see a read of the old word as a mismatch if the slave had kept the
// new one.
// =========================================================================

`ifndef VALAKHILYA_SLAVE_ERROR_RESPONSE_TEST_GUARD
`define VALAKHILYA_SLAVE_ERROR_RESPONSE_TEST_GUARD

class valakhilya_slave_error_response_test extends valakhilya_slave_base_test;

  `uvm_component_utils(valakhilya_slave_error_response_test)

  function new(string name = "valakhilya_slave_error_response_test",
               uvm_component parent = null);
    super.new(name, parent);
  endfunction : new

  virtual function int unsigned num_transfers();
    return 4;
  endfunction : num_transfers

  virtual function bit expect_error();
    return 1'b1;
  endfunction : expect_error

endclass : valakhilya_slave_error_response_test

`endif // VALAKHILYA_SLAVE_ERROR_RESPONSE_TEST_GUARD
