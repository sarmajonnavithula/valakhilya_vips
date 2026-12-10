// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_pready_timeout_sequence.sv
// Purpose : one transfer to a design that never answers, with a timeout the design cannot meet.
// Version : 3.0.1

// TIMEOUT
// =========================================================================
//
// The testbench sets never_ready on the design, so pready never rises. One
// transfer is issued carrying pready_timeout_cycles = timeout_cycles; the
// monitor reads that field, counts the access-phase cycles, and raises
// UVM_FATAL when it is exceeded. That fatal is the expected result of this
// test, not a failure of it: the pass condition is that the fatal arrives with
// the identifier and the cycle count of the timeout, which the log carries.
//
// =========================================================================

`ifndef VALAKHILYA_PREADY_TIMEOUT_SEQUENCE_GUARD
`define VALAKHILYA_PREADY_TIMEOUT_SEQUENCE_GUARD

class valakhilya_pready_timeout_sequence extends valakhilya_apb_uvm_vip_base_sequence;

  `uvm_object_utils(valakhilya_pready_timeout_sequence)

  rand int unsigned timeout_cycles;

  constraint c_timeout { timeout_cycles inside {[1 : 64]}; }

  function new(string name = "valakhilya_pready_timeout_sequence");
    super.new(name);
    max_waits = 256;
  endfunction : new

  virtual task body();
    valakhilya_apb_uvm_vip_master_transaction transfer;
    transfer = build_item(32'h0000_0100, 32'hCAFE_F00D, 1'b1);
    transfer.pready_timeout_cycles = timeout_cycles;
    start_item(transfer);
    finish_item(transfer);
  endtask : body

endclass : valakhilya_pready_timeout_sequence

`endif // VALAKHILYA_PREADY_TIMEOUT_SEQUENCE_GUARD
