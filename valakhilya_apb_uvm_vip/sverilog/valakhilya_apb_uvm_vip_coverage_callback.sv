// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_apb_uvm_vip_coverage_callback.sv
// Purpose : a view of what coverage has just sampled, and of the stimulus that
//           reached a bin.
// Version : 3.0.1

// COVERAGE CALLBACK
// =========================================================================
//
// Coverage is where a run answers the question "was this exercised at all".  The
// two hooks here let a test watch that answer while the run is going on, instead
// of reading it in a report at the end and finding out too late.
//
// The argument of both hooks is a uvm_sequence_item rather than a master or a
// slave transaction, because the coverage class is written once and used for
// both sides of the bus.  A subclass that needs a field casts it:
//
//   function void after_coverage_sample(uvm_sequence_item tr);
//     valakhilya_apb_uvm_vip_master_transaction m;
//     if ($cast(m, tr)) ... // this sample came from the master side
//   endfunction
//
// Registration is the same as for a driver:
//
//   uvm_callbacks #(valakhilya_apb_uvm_vip_coverage,
//                   valakhilya_apb_uvm_vip_coverage_callback)::add(
//       subscriber_handle, my_callbacks_handle);
//
// =========================================================================
`ifndef VALAKHILYA_APB_UVM_VIP_COVERAGE_CALLBACK_GUARD
`define VALAKHILYA_APB_UVM_VIP_COVERAGE_CALLBACK_GUARD

class valakhilya_apb_uvm_vip_coverage_callback extends uvm_callback;

  // Factory registration, so a test can create its own subclass by name.
  `uvm_object_utils(valakhilya_apb_uvm_vip_coverage_callback)

  // Constructor.  A callback carries no state of its own; the precedence
  // field it runs by is inherited from uvm_callback.
  function new(string name = "valakhilya_apb_uvm_vip_coverage_callback");
    super.new(name);
  endfunction

  // ---- 1. after_coverage_sample --------------------------------------------
  //
  // Fires after every covergroup has been sampled for one transfer, so the
  // sample is already counted.  It cannot change a sample that has been taken.
  //
  // It is the place to print the stimulus that produced an interesting sample,
  // or to stop a long run as soon as a bin has been hit rather than waiting for
  // the report.
  virtual function void after_coverage_sample(uvm_sequence_item tr);
  endfunction

  // ---- 2. on_coverpoint_bin_hit --------------------------------------------
  //
  // Fires when a named bin of a coverpoint is hit for the first time, with the
  // name of the bin and the transfer that reached it.  A bin that is hit again
  // does not fire again, because the point of the hook is to learn which
  // stimulus reached a bin that had not been reached before.
  //
  // A subclass may use it to log the first write that carried partial strobes,
  // or the first transfer with a long wait, which is often the fastest way to
  // turn a coverage gap into a directed test.
  virtual function void on_coverpoint_bin_hit(string name, uvm_sequence_item tr);
  endfunction

endclass

`endif // VALAKHILYA_APB_UVM_VIP_COVERAGE_CALLBACK_GUARD
