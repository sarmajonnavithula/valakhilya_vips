// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_apb_uvm_vip_master_driver_callback.sv
// Purpose : the five moments at which a master transfer may be changed before
//           or while it reaches the pins.
// Version : 3.0.1

// MASTER DRIVER CALLBACK
// =========================================================================
//
// Every method here is empty in this class and does nothing when nobody
// overrides it.  The driver calls each one unconditionally, so a test pays for
// a hook only when it overrides it, and pays nothing at all when callbacks are
// switched off at compile time.
//
// A test overrides a method in a subclass of this class, creates one object of
// that subclass, and registers the object with the driver instance:
//
//   uvm_callbacks #(valakhilya_apb_uvm_vip_master_driver,
//                   valakhilya_apb_uvm_vip_master_driver_callback)::add(
//       driver_handle, my_callbacks_handle);
//
// Registration by type instead of by instance is the same call with null as the
// component handle, which registers the callback with the type: every driver in
// the run then calls it.  Several callbacks may be registered on one component;
// they run in order of precedence, highest first, and in registration order
// among equals.
//
// The five hooks cover the whole life of one transfer.  prepare_request and
// before_setup_phase change what is about to be driven; wait_state_count
// decides how long the access phase lasts; on_reset_during_transfer is told
// that a transfer was cut short; and substitute_read_data can replace the value
// a completed read returned.  The last of these is the only hook that can hide
// a defect from the scoreboard, and the warning is on the callbacks page of the
// documentation and repeated in the method itself.
//
// =========================================================================
`ifndef VALAKHILYA_APB_UVM_VIP_MASTER_DRIVER_CALLBACK_GUARD
`define VALAKHILYA_APB_UVM_VIP_MASTER_DRIVER_CALLBACK_GUARD

class valakhilya_apb_uvm_vip_master_driver_callback extends uvm_callback;

  // Factory registration, so a test can create its own subclass by name.
  `uvm_object_utils(valakhilya_apb_uvm_vip_master_driver_callback)

  // Constructor.  A callback object carries no state of its own; anything the
  // test needs to remember belongs in the subclass.
  function new(string name = "valakhilya_apb_uvm_vip_master_driver_callback");
    super.new(name);
  endfunction

  // ---- 1. prepare_request --------------------------------------------------
  //
  // Fires once, after the driver has taken the item from the sequencer and
  // before any pin moves.  This is the place to rewrite the address, the data,
  // the byte strobes or the protection attributes.
  //
  // The item is written in place, so a subclass changes it and returns nothing.
  // A change made here is visible to everything downstream: the driver drives
  // it, the monitor observes it, and the item the sequence holds is the item
  // that was driven.
  virtual function void prepare_request(valakhilya_apb_uvm_vip_master_transaction req);
  endfunction

  // ---- 2. before_setup_phase -----------------------------------------------
  //
  // Fires immediately before psel is raised, after the idle gap.  It can change
  // the item in the same way as prepare_request, and it can also stop the
  // transfer: returning 0 means the transfer is not driven at all, and the
  // driver completes the item so that the sequence does not wait for it.
  //
  // Returning 0 is a decision about the stimulus, not an error, and it is
  // reported at the information level so that a run which quietly dropped
  // transfers can still be explained afterwards.  The default returns 1, which
  // means "drive it", so a subclass that overrides nothing changes nothing.
  virtual function bit before_setup_phase(valakhilya_apb_uvm_vip_master_transaction req);
    return 1'b1;
  endfunction

  // ---- 3. wait_state_count -------------------------------------------------
  //
  // Fires once per transfer, during the setup phase, and returns the number of
  // access-phase cycles the master should hold penable high with pready still
  // low before it gives up waiting on the slave.
  //
  // This is a property of the master's impatience, not of the slave's speed, so
  // it belongs here rather than in the configuration: a test may want one
  // transfer to wait a long time and the next to fail early.  The default
  // returns the value the item already carries in pready_timeout_cycles, so an
  // override that returns something else must say why.  A return of 0 means no
  // bound, which is the default of the item as well.
  virtual function int unsigned wait_state_count(valakhilya_apb_uvm_vip_master_transaction req);
    return req.pready_timeout_cycles;
  endfunction

  // ---- 4. on_reset_during_transfer -----------------------------------------
  //
  // Fires when presetn was seen low in the middle of a transfer, after the
  // driver has returned the pins to their idle values and abandoned the item.
  // The transfer is never published to the analysis port, so this hook is the
  // only notification a test gets that it happened.
  //
  // It is information, not a veto: the transfer is already over by the time it
  // fires.  There is nothing to return.
  virtual function void on_reset_during_transfer(valakhilya_apb_uvm_vip_master_transaction req);
  endfunction

  // ---- 5. substitute_read_data ---------------------------------------------
  //
  // Fires once, on a completed read, before the value is copied into the item
  // and therefore before the monitor sees it and before the scoreboard compares
  // it.  It returns the value that will be published.
  //
  // WARNING.  This is the only hook in the VIP that can make a failing read look
  // like a passing one: whatever it returns is what the scoreboard compares
  // against, so a subclass that returns a value other than the one it was given
  // hides the design's answer from every check in the environment.  It exists
  // for the case where the pins cannot carry what the scoreboard needs, such as
  // a design that legitimately returns a checksum instead of data.  Using it to
  // make a test pass is not a supported use, and the documentation says so in
  // the same words.  The default returns the value unchanged.
  virtual function logic [31:0] substitute_read_data(logic [31:0] rdata);
    return rdata;
  endfunction

endclass

`endif // VALAKHILYA_APB_UVM_VIP_MASTER_DRIVER_CALLBACK_GUARD
