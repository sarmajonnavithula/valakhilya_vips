// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_apb_uvm_vip_master_monitor_callback.sv
// Purpose : three moments at which a test may watch what the monitor already
//           decided, or change how loudly it says it.
// Version : 3.0.1

// MASTER MONITOR CALLBACK
// =========================================================================
//
// A monitor is an observer, so its hooks observe.  None of them can change a
// transfer, stop one from being published, or alter the value that was sampled:
// the transaction handed to every hook here is the transaction the scoreboard
// will compare, already finished.
//
// What they can change is the report.  on_protocol_violation fires at the
// moment the monitor has decided that a rule was broken, and a subclass may
// downgrade a fault the test knows about rather than silencing it everywhere.
//
// Registration is the same as for a driver:
//
//   uvm_callbacks #(valakhilya_apb_uvm_vip_master_monitor,
//                   valakhilya_apb_uvm_vip_master_monitor_callback)::add(
//       monitor_handle, my_callbacks_handle);
//
// =========================================================================
`ifndef VALAKHILYA_APB_UVM_VIP_MASTER_MONITOR_CALLBACK_GUARD
`define VALAKHILYA_APB_UVM_VIP_MASTER_MONITOR_CALLBACK_GUARD

class valakhilya_apb_uvm_vip_master_monitor_callback extends uvm_callback;

  // Factory registration, so a test can create its own subclass by name.
  `uvm_object_utils(valakhilya_apb_uvm_vip_master_monitor_callback)

  // Constructor.  A callback carries no state of its own; the precedence
  // field it runs by is inherited from uvm_callback.
  function new(string name = "valakhilya_apb_uvm_vip_master_monitor_callback");
    super.new(name);
  endfunction

  // ---- 1. after_publish ----------------------------------------------------
  //
  // Fires immediately after a completed transfer has been written on the
  // analysis port, so the scoreboard and the coverage subscriber have already
  // seen it.  This is the only point in the VIP at which a test sees every
  // transfer in order, including the ones it did not issue through a sequence,
  // such as a transfer driven by a register model.
  //
  // It cannot change anything.  It is for a log of the traffic, for a second
  // scoreboard of the test's own, or for a check the VIP does not make.
  virtual function void after_publish(valakhilya_apb_uvm_vip_master_transaction tr);
  endfunction

  // ---- 2. on_protocol_violation --------------------------------------------
  //
  // Fires when the monitor has established that the pins broke one of the rules
  // the VIP checks, and before the monitor reports it.  The string names the
  // rule, in the same words the message uses, so a subclass may match on it.
  //
  // The transaction is whatever the monitor had captured at that moment.  It
  // may be incomplete, and a field that the violation concerns is the field
  // worth reading; the rest is context.
  //
  // A subclass may report the violation at a severity of its own instead of
  // letting the monitor report it.  It should not be used to silence a fault
  // everywhere: a test that needs a broken rule should say which rule and in
  // which window, and the string allows exactly that.
  virtual function void on_protocol_violation(string kind, valakhilya_apb_uvm_vip_master_transaction tr);
  endfunction

  // ---- 3. on_reset_truncation ----------------------------------------------
  //
  // Fires when presetn fell in the middle of a transfer and the monitor dropped
  // it.  The transfer is not published, so this is the only notification that
  // the observation ended early.
  //
  // It takes no argument because there is no complete transfer to describe: the
  // half-captured fields belong to the monitor and are not part of the contract.
  // A test that needs to know where the reset fell reads it from the run rather
  // than from here.
  virtual function void on_reset_truncation();
  endfunction

endclass

`endif // VALAKHILYA_APB_UVM_VIP_MASTER_MONITOR_CALLBACK_GUARD
