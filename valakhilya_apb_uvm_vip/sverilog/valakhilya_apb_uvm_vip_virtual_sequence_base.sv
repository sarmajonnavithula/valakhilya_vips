// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_apb_uvm_vip_virtual_sequence_base.sv
// Purpose : the base of a virtual sequence: no pin knowledge, only handles.
// Version : 3.0.1
`ifndef VALAKHILYA_APB_UVM_VIP_VIRTUAL_SEQUENCE_BASE_GUARD
`define VALAKHILYA_APB_UVM_VIP_VIRTUAL_SEQUENCE_BASE_GUARD

class valakhilya_apb_uvm_vip_virtual_sequence_base
    extends uvm_sequence #(uvm_sequence_item);

  `uvm_object_utils(valakhilya_apb_uvm_vip_virtual_sequence_base)

  valakhilya_apb_uvm_vip_environment_configuration environment_configuration;
  uvm_reg_block ral;

  `uvm_declare_p_sequencer(valakhilya_apb_uvm_vip_virtual_sequencer)

  function new(string name = "virtual_sequence_base");
    super.new(name);
    environment_configuration = null;
    ral                       = null;
  endfunction : new

  virtual task pre_body();
    super.pre_body();
    if (p_sequencer != null) begin
      environment_configuration = p_sequencer.configuration;
      ral                       = p_sequencer.ral;
    end
  endtask : pre_body

  virtual task run_master_sequence(
      uvm_sequence #(valakhilya_apb_uvm_vip_master_transaction) seq,
      int unsigned idx = 0);
    if (p_sequencer == null || p_sequencer.master_sqr.size() <= idx) begin
      `uvm_fatal("VIRT_SEQ",
                 $sformatf("no master sequencer at index %0d", idx))
      return;
    end
    seq.start(p_sequencer.master_sqr[idx]);
  endtask : run_master_sequence

  // Reset is driven through the interface of the first master agent, because
  // the bus has one reset line and every agent sees the same one. The wait
  // afterwards gives the scoreboard and the monitors a chance to see the edge
  // before traffic resumes.
  virtual task reset_bus();
    virtual valakhilya_apb_uvm_vip_interface vif;
    vif = null;
    if (environment_configuration != null && environment_configuration.masters.size() != 0) begin
      vif = environment_configuration.masters[0].vif;
    end
    if (vif == null) begin
      `uvm_error("VIRT_SEQ", "reset_bus was called with no interface to drive")
      return;
    end
    vif.presetn = 1'b0;
    repeat (3) @(posedge vif.pclk);
    vif.presetn = 1'b1;
    repeat (2) @(posedge vif.pclk);
  endtask : reset_bus

endclass : valakhilya_apb_uvm_vip_virtual_sequence_base

`endif // VALAKHILYA_APB_UVM_VIP_VIRTUAL_SEQUENCE_BASE_GUARD
