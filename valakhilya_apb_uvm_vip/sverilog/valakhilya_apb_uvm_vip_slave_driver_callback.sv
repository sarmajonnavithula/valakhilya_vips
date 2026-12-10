// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_apb_uvm_vip_slave_driver_callback.sv
// Purpose : the five moments at which the answer of a slave may be changed.
// Version : 3.0.1

// SLAVE DRIVER CALLBACK
// =========================================================================
//
// These hooks describe one response: what the slave plans to do, how many wait
// states it inserts, whether it raises pslverr, what data it returns, and what
// it looks back on afterwards.  They fire in that order, once each, for every
// transfer the slave answers.
//
// Registration is the same as for the master driver:
//
//   uvm_callbacks #(valakhilya_apb_uvm_vip_slave_driver,
//                   valakhilya_apb_uvm_vip_slave_driver_callback)::add(
//       driver_handle, my_callbacks_handle);
//
// A hook here changes the answer, never the transfer.  The address, the
// direction and the byte strobes were offered by the master and are read-only
// from this side; what may be decided is only how the slave replies.  That
// separation is deliberate: it keeps it impossible for a slave-side hook to
// make the two monitors disagree about what was asked for.
//
// =========================================================================
`ifndef VALAKHILYA_APB_UVM_VIP_SLAVE_DRIVER_CALLBACK_GUARD
`define VALAKHILYA_APB_UVM_VIP_SLAVE_DRIVER_CALLBACK_GUARD

class valakhilya_apb_uvm_vip_slave_driver_callback extends uvm_callback;

  // Factory registration, so a test can create its own subclass by name.
  `uvm_object_utils(valakhilya_apb_uvm_vip_slave_driver_callback)

  // Constructor.  A callback carries no state of its own; the precedence
  // field it runs by is inherited from uvm_callback.
  function new(string name = "valakhilya_apb_uvm_vip_slave_driver_callback");
    super.new(name);
  endfunction

  // ---- 1. before_response --------------------------------------------------
  //
  // Fires after the setup phase has been latched and before the response is
  // built, so the item already carries the address, the direction and the
  // strobes of what was asked for.  This is the place to change the planned
  // answer in one step: the wait states, the error flag and the data may all be
  // set here rather than through the three hooks below.
  //
  // A change made here is what the three hooks below then start from, in the
  // order they appear, which is why this one is first.
  virtual function void before_response(valakhilya_apb_uvm_vip_slave_transaction req);
  endfunction

  // ---- 2. response_wait_cycles ---------------------------------------------
  //
  // Fires once per response, before pready is driven, and returns the number of
  // access-phase cycles the slave holds pready low.  Zero answers in the first
  // access cycle.
  //
  // The count is in cycles of pclk and never in time, so the same number gives
  // the same waveform in every simulator.  The default returns the delay the
  // item already carries, which the constraint has already drawn between the
  // configured limits, so an override that returns a value outside those limits
  // is the test's own decision and is not clamped here.
  virtual function int unsigned response_wait_cycles(valakhilya_apb_uvm_vip_slave_transaction req);
    return req.pready_delay;
  endfunction

  // ---- 3. should_drive_pslverr ---------------------------------------------
  //
  // Fires once per response, immediately before pslverr is driven, and returns
  // the error bit for this transfer.  The default returns the flag the item
  // already carries, so an error happens only when a sequence set
  // inject_error on the item, which is what keeps every error reproducible: no
  // field anywhere in the VIP makes an error random.
  //
  // The value returned here is also the value the item records, so the monitor
  // and the scoreboard see the error that was driven rather than the error that
  // was planned.  The two cannot disagree.
  virtual function bit should_drive_pslverr(valakhilya_apb_uvm_vip_slave_transaction req);
    return req.inject_error;
  endfunction

  // ---- 4. substitute_response_data -----------------------------------------
  //
  // Fires once per read response, after the data has been taken from the
  // slave's memory, and returns the value to drive on prdata.  The default
  // returns the value the item carries, so the memory is read out unchanged.
  //
  // It exists for a slave that must answer with something the memory cannot
  // hold, such as a status word that changes between two reads of the same
  // address.  Unlike the master's substitute_read_data this hook cannot hide a
  // defect from the scoreboard: the value it returns is exactly what the
  // monitor captures and what the scoreboard compares against, so a wrong
  // answer here is a wrong answer that the scoreboard will report.
  virtual function logic [31:0] substitute_response_data(valakhilya_apb_uvm_vip_slave_transaction req);
    return req.data;
  endfunction

  // ---- 5. after_response ---------------------------------------------------
  //
  // Fires after the response has been driven and the completing cycle has
  // passed, so the item now holds the wait count and the error bit that were
  // actually used.  Nothing may be changed at this point, because the pins have
  // already carried the answer.
  //
  // It is the hook for a scoreboard of the test's own, for a log line, or for
  // counting how many times a particular address was answered, and it has no
  // effect on the VIP.
  virtual function void after_response(valakhilya_apb_uvm_vip_slave_transaction req);
  endfunction

endclass

`endif // VALAKHILYA_APB_UVM_VIP_SLAVE_DRIVER_CALLBACK_GUARD
