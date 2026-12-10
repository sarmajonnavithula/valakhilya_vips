// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_apb_uvm_vip_virtual_sequencer.sv
// Purpose : sequencer that holds a handle to every agent sequencer.
// Version : 3.0.1

// WHAT THIS CLASS IS FOR
// =========================================================================
//
// 1. One handle per agent, no path strings.
//    A virtual sequence has to reach several agents at once: write through one
//    master while a slave answers with a wait state. It reaches them through
//    the queues kept here, filled by the environment at connect time, so the
//    sequence never builds a hierarchical path out of strings. A path written
//    as a string is checked by nobody and breaks silently when an instance is
//    renamed; a handle either points at a live sequencer or is null.
//
// 2. It drives nothing.
//    The item type is uvm_sequence_item, the still type, because this sequencer
//    is never the destination of an item. Items go to master_sqr[i] and
//    slave_sqr[i]. The class exists to hold pointers, and that is all it does.
//
// 3. Queues, because the count is a configuration value.
//    How many masters and slaves a run has is decided by the environment
//    configuration, at build time. One named handle per agent would fix that
//    count in the source; queues let the environment add one entry per agent
//    and the virtual sequence walk them by index.
//
// =========================================================================
`ifndef VALAKHILYA_APB_UVM_VIP_VIRTUAL_SEQUENCER_GUARD
`define VALAKHILYA_APB_UVM_VIP_VIRTUAL_SEQUENCER_GUARD

class valakhilya_apb_uvm_vip_virtual_sequencer extends uvm_sequencer #(uvm_sequence_item);

  `uvm_component_utils(valakhilya_apb_uvm_vip_virtual_sequencer) // factory registration

  // Handles of the master sequencers, in the order the environment created the
  // master agents.
  valakhilya_apb_uvm_vip_master_sequencer master_sqr[$];

  // Handles of the slave sequencers, present only for slave agents in reactive
  // mode; an autonomous slave contributes no entry.
  valakhilya_apb_uvm_vip_slave_sequencer slave_sqr[$];

  // Environment configuration, so a virtual sequence can read the protocol
  // version and the agent counts without a second database lookup.
  valakhilya_apb_uvm_vip_environment_configuration configuration;

  // Register model, when the register layer is enabled. A virtual sequence
  // that reads or writes registers needs the model itself, not a bus item.
  uvm_reg_block ral;

  // Constructor. The queues start empty by their own declaration; the handles
  // are cleared here so that the state after construction is fully described.
  function new(string name, uvm_component parent);
    super.new(name, parent);
    configuration = null;
    ral = null;
  endfunction : new

  // Build phase. Only the configuration is fetched: the sequencer handles do
  // not exist yet when the environment is building, so they are added at
  // connect time by add_master and add_slave.
  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (uvm_config_db #(valakhilya_apb_uvm_vip_environment_configuration)::get(
            this, "", "configuration", configuration) == 0) begin
      `uvm_error("VIRTUAL_SEQ", "no environment configuration was found for the virtual sequencer")
    end
  endfunction : build_phase

  // Registers one master sequencer. Called once per master agent, in
  // environment order, so that index i of master_sqr is master agent i.
  function void add_master(valakhilya_apb_uvm_vip_master_sequencer sqr);
    if (sqr == null) begin
      `uvm_error("VIRTUAL_SEQ", "add_master was called with a null handle")
      return;
    end
    master_sqr.push_back(sqr);
  endfunction : add_master

  // Registers one slave sequencer. Only a slave agent in reactive mode has
  // one, so the queue and the slave agents are not necessarily the same
  // length; a virtual sequence that needs to tell them apart reads the
  // configuration.
  function void add_slave(valakhilya_apb_uvm_vip_slave_sequencer sqr);
    if (sqr == null) begin
      `uvm_error("VIRTUAL_SEQ", "add_slave was called with a null handle")
      return;
    end
    slave_sqr.push_back(sqr);
  endfunction : add_slave

endclass : valakhilya_apb_uvm_vip_virtual_sequencer

`endif // VALAKHILYA_APB_UVM_VIP_VIRTUAL_SEQUENCER_GUARD
