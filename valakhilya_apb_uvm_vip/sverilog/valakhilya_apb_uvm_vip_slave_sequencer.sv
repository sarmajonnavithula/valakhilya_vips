// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_apb_uvm_vip_slave_sequencer.sv
// Purpose : typed sequencer for the reactive slave agent.
// Version : 3.0.1

// WHAT THIS CLASS ADDS TO uvm_sequencer
// =========================================================================
//
// 1. A typed item.
//    The base class is parameterised on the slave transaction, so a response
//    sequence produces an answer item and nothing else. A wrong item type is a
//    compile error, not a run-time surprise.
//
// 2. Created only when it is needed.
//    The slave agent creates this sequencer only when the configuration sets
//    reactive_mode. In autonomous mode the slave driver answers from its own
//    memory and no response sequence exists, so an unused sequencer would be a
//    component that appears in the hierarchy, in the report and in every class
//    diagram, and does nothing. The class exists either way, because a test must
//    be able to name the type of the sequencer it will run on.
//
// 3. The configuration, reachable from a response sequence.
//    A response sequence reads the wait-state range and the error rules from
//    the agent configuration instead of repeating them, so a test changes its
//    timing in one place.
//
// =========================================================================
`ifndef VALAKHILYA_APB_UVM_VIP_SLAVE_SEQUENCER_GUARD
`define VALAKHILYA_APB_UVM_VIP_SLAVE_SEQUENCER_GUARD

class valakhilya_apb_uvm_vip_slave_sequencer
    extends uvm_sequencer #(valakhilya_apb_uvm_vip_slave_transaction);

  `uvm_component_utils(valakhilya_apb_uvm_vip_slave_sequencer) // factory registration

  // Configuration of the owning slave agent, fetched in the build phase.
  valakhilya_apb_uvm_vip_slave_configuration configuration;

  // Constructor.
  function new(string name, uvm_component parent);
    super.new(name, parent);
    configuration = null;
  endfunction : new

  // Build phase. The lookup is made at the path of this sequencer, as on the
  // master side, and a missing configuration is an error rather than a null
  // handle discovered later inside a response sequence.
  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (uvm_config_db #(valakhilya_apb_uvm_vip_slave_configuration)::get(
            this, "", "configuration", configuration) == 0) begin
      `uvm_error("SLAVE_SEQ", "no slave configuration was found for this sequencer")
    end
  endfunction : build_phase

endclass : valakhilya_apb_uvm_vip_slave_sequencer

`endif // VALAKHILYA_APB_UVM_VIP_SLAVE_SEQUENCER_GUARD
