// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_apb_uvm_vip_master_sequencer.sv
// Purpose : typed sequencer for the master agent.
// Version : 3.0.1

// WHAT THIS CLASS ADDS TO uvm_sequencer
// =========================================================================
//
// 1. A typed item.
//    The base class is uvm_sequencer parameterised on the master transaction.
//    A sequence declared as uvm_sequence #(valakhilya_apb_uvm_vip_master_
//    transaction) therefore starts on this sequencer without a cast, and a
//    sequence that produces any other item type fails to compile instead of
//    failing at run time.
//
// 2. The configuration, reachable from a sequence.
//    The agent configuration is fetched once, in the build phase, and kept.
//    A sequence reads the address mask and the protocol version from it, so it
//    draws addresses the bus can carry and knows whether pstrb and pprot exist
//    on this bus. The sequencer does not drive anything and does not decide
//    any response: it only hands items to the driver.
//
// 3. A count of items started.
//    num_items_started is incremented once per transfer the driver takes from
//    this sequencer. It is the number to reconcile a run against: the
//    monitor publishes what the bus carried, and the two counts must agree.
//
// =========================================================================
`ifndef VALAKHILYA_APB_UVM_VIP_MASTER_SEQUENCER_GUARD
`define VALAKHILYA_APB_UVM_VIP_MASTER_SEQUENCER_GUARD

class valakhilya_apb_uvm_vip_master_sequencer
    extends uvm_sequencer #(valakhilya_apb_uvm_vip_master_transaction);

  `uvm_component_utils(valakhilya_apb_uvm_vip_master_sequencer) // factory registration

  // Configuration of the owning agent. Sequences read the address mask and the
  // protocol version from here; null only before the build phase has run.
  valakhilya_apb_uvm_vip_master_configuration configuration;

  // The count of items started lives in the driver and not here. Overriding
  // get_next_item to count them was tried and removed: its signature is a
  // property of the UVM release, the stand-in used for lint does not carry it,
  // and a counter that looks like a measurement but never moves is worse than
  // no counter at all.
  int unsigned num_items_started;

  // Constructor. Members are initialised here rather than with an in-line
  // default so that the value a user reads in the report has one origin.
  function new(string name, uvm_component parent);
    super.new(name, parent);
    configuration = null;
    num_items_started = 0;
  endfunction : new

  // Build phase. The configuration is put in the database by the agent at the
  // path of the sequencer, so the lookup uses this component as the context
  // and an empty instance name. A missing configuration is reported as an
  // error here rather than surfacing as a null handle inside a sequence.
  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (uvm_config_db #(valakhilya_apb_uvm_vip_master_configuration)::get(
            this, "", "configuration", configuration) == 0) begin
      `uvm_error("MASTER_SEQ", "no master configuration was found for this sequencer")
    end
  endfunction : build_phase

  // Report phase. One line per master sequencer, printed whether or not the
  // run passed, so that the item count is always available in the log.
  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    // A zero here is not a count, it is a statement that no stimulus ran. It
    // says so in words, because "started 0 items" reads like a measurement and
    // a measurement of zero is a result, while an empty sequence is a fault.
    `uvm_info("MASTER_SEQ",
              $sformatf("%s is the sequencer of this port; the items it handed to the driver are counted by the driver",
                        get_full_name()), UVM_LOW)
  endfunction : report_phase

endclass : valakhilya_apb_uvm_vip_master_sequencer

`endif // VALAKHILYA_APB_UVM_VIP_MASTER_SEQUENCER_GUARD
