// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_apb_uvm_vip_register_callback.sv
// Purpose : following prediction, and deciding whether a back door may be used
//           at all.
// Version : 3.0.1

// REGISTER CALLBACK
// =========================================================================
//
// The register layer keeps a mirror of every register.  The predictor updates
// that mirror from the bus, which is a front-door update, and a back-door access
// updates it without the bus ever seeing anything.
//
// The two hooks here are the two points a test needs in order to keep the mirror
// honest.  after_register_predict shows every mirror update as it happens, so a
// register whose value does not match the design can be caught at the moment it
// went wrong rather than at the end of the run.  allow_backdoor_access is asked
// before a back-door access and may refuse it, which is how a test that is
// checking the bus for real prevents a back door from quietly correcting a value
// the bus would have had to read.
//
// Registration is the same as for a driver:
//
//   uvm_callbacks #(valakhilya_apb_uvm_vip_environment,
//                   valakhilya_apb_uvm_vip_register_callback)::add(
//       environment_handle, my_callbacks_handle);
//
// =========================================================================
`ifndef VALAKHILYA_APB_UVM_VIP_REGISTER_CALLBACK_GUARD
`define VALAKHILYA_APB_UVM_VIP_REGISTER_CALLBACK_GUARD

class valakhilya_apb_uvm_vip_register_callback extends uvm_callback;

  // Factory registration, so a test can create its own subclass by name.
  `uvm_object_utils(valakhilya_apb_uvm_vip_register_callback)

  // Constructor.  A callback carries no state of its own; the precedence
  // field it runs by is inherited from uvm_callback.
  function new(string name = "valakhilya_apb_uvm_vip_register_callback");
    super.new(name);
  endfunction

  // ---- 1. after_register_predict -------------------------------------------
  //
  // Fires after the mirror of one register has been updated from one transfer,
  // with the register object and the transfer that caused the update.
  //
  // It observes only.  The mirror is already written by the time it fires, and a
  // subclass may not change it: an expectation that a test can edit is not an
  // expectation.
  virtual function void after_register_predict(uvm_reg rg, valakhilya_apb_uvm_vip_master_transaction tr);
  endfunction

  // ---- 2. allow_backdoor_access --------------------------------------------
  //
  // Fires before a back-door access to a register, and returns whether it may
  // proceed.  Returning 0 refuses it.
  //
  // The default returns 1, so a run with no handler is allowed the back door,
  // which is what a test that uses it expects.  Refusing is the stricter choice
  // and is worth making in any run whose subject is the bus: a back door that
  // writes the mirror directly hides exactly the fault the run is looking for.
  virtual function bit allow_backdoor_access(uvm_reg rg);
    return 1'b1;
  endfunction

endclass

`endif // VALAKHILYA_APB_UVM_VIP_REGISTER_CALLBACK_GUARD
