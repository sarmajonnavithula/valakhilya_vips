// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_apb_uvm_vip_slave_agent.sv
// Purpose : driver, response sequencer and monitor of one slave port.
// Version : 3.0.1

// A slave agent has two active modes. In autonomous mode the driver answers
// every transfer from its own memory and no sequencer exists. In reactive mode
// a sequencer is created and the driver asks a sequence for each response, so a
// test can decide the data and the error flag transfer by transfer. The monitor
// is created in both, and in passive mode the agent is the same three lines
// shorter: no driver, no sequencer, observation only.
`ifndef VALAKHILYA_APB_UVM_VIP_SLAVE_AGENT_GUARD
`define VALAKHILYA_APB_UVM_VIP_SLAVE_AGENT_GUARD

class valakhilya_apb_uvm_vip_slave_agent extends uvm_agent;

  `uvm_component_utils(valakhilya_apb_uvm_vip_slave_agent)

  valakhilya_apb_uvm_vip_slave_configuration configuration;
  valakhilya_apb_uvm_vip_slave_driver        driver;
  valakhilya_apb_uvm_vip_slave_sequencer     sequencer;
  valakhilya_apb_uvm_vip_slave_monitor       monitor;
  uvm_analysis_port #(valakhilya_apb_uvm_vip_slave_transaction) slave_analysis_port;

  function new(string name, uvm_component parent);
    super.new(name, parent);
    configuration       = null;
    driver              = null;
    sequencer           = null;
    monitor             = null;
    slave_analysis_port = null;
  endfunction : new

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db #(valakhilya_apb_uvm_vip_slave_configuration)::get(
            this, "", "configuration", configuration)) begin
      configuration = valakhilya_apb_uvm_vip_slave_configuration::type_id::create("configuration");
      `uvm_info("SLAVE_AGT",
                $sformatf("%s created a default configuration", get_full_name()), UVM_MEDIUM)
    end
    uvm_config_db #(valakhilya_apb_uvm_vip_slave_configuration)::set(
        this, "*", "configuration", configuration);

    monitor = valakhilya_apb_uvm_vip_slave_monitor::type_id::create("monitor", this);
    if (configuration.is_active == UVM_ACTIVE) begin
      driver = valakhilya_apb_uvm_vip_slave_driver::type_id::create("driver", this);
      if (configuration.reactive_mode) begin
        sequencer = valakhilya_apb_uvm_vip_slave_sequencer::type_id::create("sequencer", this);
      end
    end
  endfunction : build_phase

  virtual function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    if (driver != null && sequencer != null) begin
      driver.seq_item_port.connect(sequencer.seq_item_export);
    end
    slave_analysis_port = monitor.slave_analysis_port;
  endfunction : connect_phase

  // The built-in memory of the driver, printed on request. The driver owns the
  // store, so the agent only forwards the question.
  virtual function void dump_memory();
    bit [31:0] store[$];
    if (driver == null) begin
      `uvm_info("SLAVE_AGT", "no active driver, so there is no built-in memory", UVM_LOW)
      return;
    end
    driver.mem_addresses(store);
    foreach (store[i]) begin
      `uvm_info("SLAVE_AGT",
                $sformatf("memory 0x%08h = 0x%08h", store[i], driver.mem_read(store[i])),
                UVM_LOW)
    end
  endfunction : dump_memory

endclass : valakhilya_apb_uvm_vip_slave_agent

`endif // VALAKHILYA_APB_UVM_VIP_SLAVE_AGENT_GUARD
