// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_apb_uvm_vip_environment_callback.sv
// Purpose : the last moment before the components exist, and the notification
//           that the register model cannot be reached by a back door.
// Version : 3.0.1

// ENVIRONMENT CALLBACK
// =========================================================================
//
// The environment builds everything else, so a hook here runs earliest of all.
// That makes before_build_phase the only place where a test may adjust the
// environment configuration after the configuration has been set by the test
// and before any agent has read it, which is what a randomised environment
// needs in order to decide its own size.
//
// Registration is the same as for a driver:
//
//   uvm_callbacks #(valakhilya_apb_uvm_vip_environment,
//                   valakhilya_apb_uvm_vip_environment_callback)::add(
//       environment_handle, my_callbacks_handle);
//
// =========================================================================
`ifndef VALAKHILYA_APB_UVM_VIP_ENVIRONMENT_CALLBACK_GUARD
`define VALAKHILYA_APB_UVM_VIP_ENVIRONMENT_CALLBACK_GUARD

class valakhilya_apb_uvm_vip_environment_callback extends uvm_callback;

  // Factory registration, so a test can create its own subclass by name.
  `uvm_object_utils(valakhilya_apb_uvm_vip_environment_callback)

  // Constructor.  A callback carries no state of its own; the precedence
  // field it runs by is inherited from uvm_callback.
  function new(string name = "valakhilya_apb_uvm_vip_environment_callback");
    super.new(name);
  endfunction

  // ---- 1. before_build_phase -----------------------------------------------
  //
  // Fires at the very start of the environment's build phase, before the
  // configuration has been checked and before any agent exists.  A subclass may
  // change fields of the environment configuration here: the number of agents,
  // the coverage switch, the scoreboard switch.
  //
  // It takes no argument because the environment configuration is reachable
  // through the component that holds the callback, and passing the object would
  // suggest that a different one could be substituted, which it cannot.
  //
  // Whatever is changed here is still checked afterwards: check_config runs
  // after this hook returns, so a change that breaks a rule is refused rather
  // than accepted because it was made late.
  virtual function void before_build_phase();
  endfunction

  // ---- 2. on_register_model_without_paths ----------------------------------
  //
  // Fires after the environment has found that the register model carries no
  // hierarchical paths, and before it reports that finding.  A model without
  // paths works for front-door access, which goes through the bus, and cannot
  // work for back-door access, which needs a path into the design.
  //
  // The environment reports this as information by default and as an error when
  // the test declared that it needs the back door.  A subclass may escalate the
  // information to an error of its own when the test knows it will use the back
  // door without having declared it, or observe the fact for a log.
  //
  // It takes no argument: the model is the one in the environment
  // configuration, and passing it would suggest it could be replaced here,
  // after the predictor has already been connected to it.
  virtual function void on_register_model_without_paths();
  endfunction

endclass

`endif // VALAKHILYA_APB_UVM_VIP_ENVIRONMENT_CALLBACK_GUARD
