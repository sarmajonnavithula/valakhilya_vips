// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_slave_reset_during_transfer_test.sv
// Purpose : reset in the middle of a wait state drops the transfer.
// Version : 3.0.1

// Eight wait states make the access phase long enough to interrupt reliably.
// The test waits until penable is high with pready low, which is the slave
// holding the bus in a wait state, then asserts presetn for two cycles.
//
// What must happen: the slave stops answering and returns pready to idle, and
// it stores nothing, so the word keeps the value it had. The master design
// abandons the transfer, waits for reset to be released, and continues with the
// next one; the cut transfer is neither completed nor a fault, which is why the
// expected completion count is one fewer than the number requested.
// =========================================================================

`ifndef VALAKHILYA_SLAVE_RESET_DURING_TRANSFER_TEST_GUARD
`define VALAKHILYA_SLAVE_RESET_DURING_TRANSFER_TEST_GUARD

class valakhilya_slave_reset_during_transfer_test extends valakhilya_slave_base_test;

  `uvm_component_utils(valakhilya_slave_reset_during_transfer_test)

  function new(string name = "valakhilya_slave_reset_during_transfer_test",
               uvm_component parent = null);
    super.new(name, parent);
  endfunction : new

  virtual function int unsigned num_transfers();
    return 3;
  endfunction : num_transfers

  virtual function int unsigned expected_wait_states();
    return 8;
  endfunction : expected_wait_states

  virtual function int unsigned expected_completions();
    return 2;
  endfunction : expected_completions

  // A transfer of this test has eight wait states, so the access phase begins
  // within a handful of cycles of start. The search is given far more than that
  // so that a slow clock or a longer design does not trip it, but a bus that is
  // never offered is caught.
  virtual function int unsigned wait_state_search_cycles();
    return 100;
  endfunction : wait_state_search_cycles

  // Start the design, then cut the first transfer once the slave is holding it
  // in a wait state.
  virtual task run_design();
    @(negedge vip_if.pclk);
    control.start = 1'b1;
    @(negedge vip_if.pclk);
    control.start = 1'b0;

    // Enter the access phase and stay there: penable high, pready low. The wait
    // is bounded: if the slave never holds the bus, that is a failure of this
    // test's premise and must be named, not waited out.
    @(posedge vip_if.pclk);
    begin : wait_for_wait_state
      int unsigned cycles;
      cycles = 0;
      while (!(vip_if.psel === 1'b1 && vip_if.penable === 1'b1 &&
               vip_if.pready === 1'b0)) begin
        @(posedge vip_if.pclk);
        cycles++;
        if (cycles > wait_state_search_cycles()) begin
          `uvm_fatal("SLAVE_TEST",
                     $sformatf("%s: the slave did not hold the bus in a wait state within %0d cycles; the transfer to interrupt never happened",
                               get_type_name(), wait_state_search_cycles()))
        end
      end
    end

    `uvm_info("SLAVE_TEST",
              "the slave is holding the bus in a wait state; asserting reset now",
              UVM_LOW)
    @(negedge vip_if.pclk);
    vip_if.presetn = 1'b0;
    repeat (2) @(negedge vip_if.pclk);
    vip_if.presetn = 1'b1;
  endtask : run_design

endclass : valakhilya_slave_reset_during_transfer_test

`endif // VALAKHILYA_SLAVE_RESET_DURING_TRANSFER_TEST_GUARD
