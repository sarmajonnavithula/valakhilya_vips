// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_apb_uvm_vip_master_agent.sv
// Purpose : driver, sequencer and monitor of one master port.
// Version : 3.0.1

// The agent is the unit a test instantiates. In active mode it drives and
// observes; in passive mode the driver and the sequencer are not created at
// all, so a passive agent cannot be started by accident and costs nothing in
// the run phase. The monitor is always created, because observation is the
// point of a passive agent.
//
// A configuration is created here when the test has supplied none, so that an
// agent can be instantiated before its configuration exists without a null
// handle anywhere downstream. The configuration is then put in the database at
// the path of each child, which is how a driver, a sequencer and a monitor find
// the one they belong to.
`ifndef VALAKHILYA_APB_UVM_VIP_MASTER_AGENT_GUARD
`define VALAKHILYA_APB_UVM_VIP_MASTER_AGENT_GUARD

class valakhilya_apb_uvm_vip_master_agent extends uvm_agent;

  `uvm_component_utils(valakhilya_apb_uvm_vip_master_agent)

  valakhilya_apb_uvm_vip_master_configuration configuration;
  valakhilya_apb_uvm_vip_master_driver         driver;
  valakhilya_apb_uvm_vip_master_sequencer      sequencer;
  valakhilya_apb_uvm_vip_master_monitor        monitor;
  uvm_analysis_port #(valakhilya_apb_uvm_vip_master_transaction) master_analysis_port;

  function new(string name, uvm_component parent);
    super.new(name, parent);
    configuration        = null;
    driver               = null;
    sequencer            = null;
    monitor              = null;
    master_analysis_port = null;
  endfunction : new

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db #(valakhilya_apb_uvm_vip_master_configuration)::get(
            this, "", "configuration", configuration)) begin
      configuration = valakhilya_apb_uvm_vip_master_configuration::type_id::create("configuration");
      `uvm_info("MASTER_AGT",
                $sformatf("%s created a default configuration", get_full_name()), UVM_MEDIUM)
    end
    uvm_config_db #(valakhilya_apb_uvm_vip_master_configuration)::set(
        this, "*", "configuration", configuration);

    monitor = valakhilya_apb_uvm_vip_master_monitor::type_id::create("monitor", this);
    if (configuration.is_active == UVM_ACTIVE) begin
      driver    = valakhilya_apb_uvm_vip_master_driver::type_id::create("driver", this);
      sequencer = valakhilya_apb_uvm_vip_master_sequencer::type_id::create("sequencer", this);
    end
  endfunction : build_phase

  virtual function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    if (driver != null && sequencer != null) begin
      driver.seq_item_port.connect(sequencer.seq_item_export);
    end
    master_analysis_port = monitor.master_analysis_port;
  endfunction : connect_phase

  virtual function valakhilya_apb_uvm_vip_master_configuration get_configuration();
    return configuration;
  endfunction : get_configuration

endclass : valakhilya_apb_uvm_vip_master_agent

`endif // VALAKHILYA_APB_UVM_VIP_MASTER_AGENT_GUARD
