// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_slave_wait_state_test.sv
// Purpose : the slave inserts the wait states it was configured to insert.
// Version : 3.0.1

// Six transfers, three wait states each. The master design counts the access
// cycles that carried penable high with pready low and compares the count with
// the number the test configured; a slave that answered a cycle early or late
// is a mismatch on every transfer. Three is chosen because it is neither zero
// nor one: a slave that simply delayed the answer by one cycle would pass a
// one-wait-state test by accident.
// =========================================================================

`ifndef VALAKHILYA_SLAVE_WAIT_STATE_TEST_GUARD
`define VALAKHILYA_SLAVE_WAIT_STATE_TEST_GUARD

class valakhilya_slave_wait_state_test extends valakhilya_slave_base_test;

  `uvm_component_utils(valakhilya_slave_wait_state_test)

  function new(string name = "valakhilya_slave_wait_state_test",
               uvm_component parent = null);
    super.new(name, parent);
  endfunction : new

  virtual function int unsigned num_transfers();
    return 6;
  endfunction : num_transfers

  virtual function int unsigned expected_wait_states();
    return 3;
  endfunction : expected_wait_states

endclass : valakhilya_slave_wait_state_test

`endif // VALAKHILYA_SLAVE_WAIT_STATE_TEST_GUARD
