// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_apb_uvm_vip_environment.sv
// Purpose : the whole verification environment for one APB bus.
// Version : 3.0.1

// The environment assembles everything: one master agent and one slave agent
// per entry in the configuration, the scoreboard, the optional coverage
// subscriber, the virtual sequencer, and the register layer when it is
// enabled. It also owns the single reset watcher of the environment, so reset
// handling has one owner instead of one per agent.
//
// Contents are decided by the configuration and never by a plusarg, so two runs
// of the same test differ only in their random seed. An absent configuration is
// an error rather than a default, because every other choice in this file
// follows from it and a guessed default would hide a missing set() call.
`ifndef VALAKHILYA_APB_UVM_VIP_ENVIRONMENT_GUARD
`define VALAKHILYA_APB_UVM_VIP_ENVIRONMENT_GUARD

class valakhilya_apb_uvm_vip_environment extends uvm_env;

  `uvm_component_utils(valakhilya_apb_uvm_vip_environment)

  valakhilya_apb_uvm_vip_environment_configuration configuration;
  valakhilya_apb_uvm_vip_master_agent              master_agt[$];
  valakhilya_apb_uvm_vip_slave_agent               slave_agt[$];
  valakhilya_apb_uvm_vip_scoreboard                scoreboard;
  valakhilya_apb_uvm_vip_coverage                  cov;
  valakhilya_apb_uvm_vip_coverage_report           coverage_report;
  valakhilya_apb_uvm_vip_virtual_sequencer         vseqr;
  valakhilya_apb_uvm_vip_register_adapter          register_adapter;
  uvm_reg_predictor #(valakhilya_apb_uvm_vip_master_transaction) reg_predictor;

  function new(string name, uvm_component parent);
    super.new(name, parent);
    configuration    = null;
    scoreboard       = null;
    cov              = null;
    coverage_report  = null;
    vseqr            = null;
    register_adapter = null;
    reg_predictor    = null;
  endfunction : new

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db #(valakhilya_apb_uvm_vip_environment_configuration)::get(
            this, "", "configuration", configuration) || configuration == null) begin
      `uvm_fatal("ENV", "no environment configuration was found; set one with uvm_config_db before build")
      return;
    end

    for (int unsigned i = 0; i < configuration.num_masters; i++) begin
      valakhilya_apb_uvm_vip_master_agent agent;
      string path;
      path  = $sformatf("master_agt%0d", i);
      agent = valakhilya_apb_uvm_vip_master_agent::type_id::create(path, this);
      uvm_config_db #(valakhilya_apb_uvm_vip_master_configuration)::set(
          this, path, "configuration", configuration.masters[i]);
      master_agt.push_back(agent);
    end

    for (int unsigned i = 0; i < configuration.num_slaves; i++) begin
      valakhilya_apb_uvm_vip_slave_agent agent;
      string path;
      path  = $sformatf("slave_agt%0d", i);
      agent = valakhilya_apb_uvm_vip_slave_agent::type_id::create(path, this);
      uvm_config_db #(valakhilya_apb_uvm_vip_slave_configuration)::set(
          this, path, "configuration", configuration.slaves[i]);
      slave_agt.push_back(agent);
    end

    if (configuration.enable_scoreboard) begin
      scoreboard = valakhilya_apb_uvm_vip_scoreboard::type_id::create("scoreboard", this);
      uvm_config_db #(uvm_reg_block)::set(this, "scoreboard", "ral", configuration.ral);
      uvm_config_db #(bit)::set(this, "scoreboard", "report_only",
                                configuration.scoreboard_report_only);
    end

    if (configuration.enable_coverage) begin
      coverage_report = valakhilya_apb_uvm_vip_coverage_report::type_id::create("coverage_report", this);
      if (master_agt.size() != 0) begin
        cov = valakhilya_apb_uvm_vip_master_coverage::type_id::create("master_coverage", this);
      end
      else if (slave_agt.size() != 0) begin
        cov = valakhilya_apb_uvm_vip_slave_coverage::type_id::create("slave_coverage", this);
      end
      if (master_agt.size() != 0) begin
        uvm_config_db #(valakhilya_apb_uvm_vip_master_configuration)::set(
            this, "master_coverage", "master_configuration", configuration.masters[0]);
      end
      if (slave_agt.size() != 0) begin
        valakhilya_apb_uvm_vip_slave_coverage slave_cov;
        if (cov != null && $cast(slave_cov, cov)) begin
          uvm_config_db #(valakhilya_apb_uvm_vip_slave_configuration)::set(
              this, "slave_coverage", "slave_configuration", configuration.slaves[0]);
        end
      end
      uvm_config_db #(uvm_reg_block)::set(this, "master_coverage", "ral", configuration.ral);
    end

    vseqr = valakhilya_apb_uvm_vip_virtual_sequencer::type_id::create("vseqr", this);
    uvm_config_db #(valakhilya_apb_uvm_vip_environment_configuration)::set(
        this, "vseqr", "configuration", configuration);
    uvm_config_db #(uvm_reg_block)::set(this, "vseqr", "ral", configuration.ral);

    if (configuration.enable_register_abstraction_layer) begin
      if (configuration.ral == null) begin
        `uvm_error("ENV", "the register layer is enabled and no register model was supplied")
      end
      else begin
        register_adapter = valakhilya_apb_uvm_vip_register_adapter::type_id::create("register_adapter");
        reg_predictor    = new("reg_predictor", this);
        reg_predictor.map     = configuration.ral.default_map;
        reg_predictor.adapter = register_adapter;
      end
    end

    check_register_model_paths();
  endfunction : build_phase

  // The sequencer handles are queued in the virtual sequencer here, where they
  // exist, rather than being searched for by name in a sequence.
  virtual function void end_of_elaboration_phase(uvm_phase phase);
    super.end_of_elaboration_phase(phase);
    // The map is given its bus sequencer here and not in the build phase. A
    // component's children are built after its own build_phase returns, so in
    // build_phase the agent's sequencer handle is still null, and handing null
    // to set_sequencer is the REG_NULL_SQR error that stopped every front-door
    // register access at time zero.
    if (register_adapter != null && configuration != null &&
        configuration.ral != null && master_agt.size() != 0) begin
      configuration.ral.default_map.set_sequencer(master_agt[0].sequencer,
                                                  register_adapter);
    end
    if (vseqr != null) begin
      foreach (master_agt[i]) vseqr.master_sqr.push_back(master_agt[i].sequencer);
      foreach (slave_agt[i])  vseqr.slave_sqr.push_back(slave_agt[i].sequencer);
    end
  endfunction : end_of_elaboration_phase

  virtual function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    foreach (master_agt[i]) begin
      if (scoreboard != null) begin
        master_agt[i].master_analysis_port.connect(scoreboard.master_implementation);
      end
      if (coverage_report != null) begin
        master_agt[i].master_analysis_port.connect(coverage_report.master_export);
      end
      if (reg_predictor != null) begin
        master_agt[i].master_analysis_port.connect(reg_predictor.bus_in);
      end
    end
    foreach (slave_agt[i]) begin
      if (scoreboard != null) begin
        slave_agt[i].slave_analysis_port.connect(scoreboard.slave_implementation);
      end
      if (coverage_report != null) begin
        slave_agt[i].slave_analysis_port.connect(coverage_report.slave_export);
      end
    end
  endfunction : connect_phase

  // 4 of the environment notes: the reset watcher is owned here, once, and it
  // samples the same clocking block the monitors do, so the scoreboard cannot
  // be told about a reset the monitors have not seen.
  virtual task run_phase(uvm_phase phase);
    virtual valakhilya_apb_uvm_vip_interface vif;
    vif = reset_watch_interface();
    `uvm_info("ENV",
              $sformatf("%s running with %0d master agents and %0d slave agents",
                        get_full_name(), master_agt.size(), slave_agt.size()),
              UVM_LOW)
    if (vif == null) begin
      `uvm_error("ENV", "no interface is available to the reset watcher: neither a master agent nor a slave agent was given one")
      return;
    end
    fork
      watch_reset();
    join_none
  endtask : run_phase

  // The reset is one signal on one bus, and either kind of agent can be the one
  // that owns the interface carrying it. A bench with no master agent (a slave
  // VIP answering a design that is the master) is a legitimate bench, so the
  // watcher takes the first interface any agent was given rather than
  // requiring a master. A bench with neither agent has no interface at all and
  // is the only case that is an error.
  virtual function virtual valakhilya_apb_uvm_vip_interface reset_watch_interface();
    if (configuration.masters.size() != 0) begin
      if (configuration.masters[0].vif != null) return configuration.masters[0].vif;
    end
    if (configuration.slaves.size() != 0) begin
      if (configuration.slaves[0].vif != null) return configuration.slaves[0].vif;
    end
    return null;
  endfunction : reset_watch_interface

  virtual task watch_reset();
    virtual valakhilya_apb_uvm_vip_interface vif;
    vif = reset_watch_interface();
    if (vif == null) return;
    forever begin
      @(vif.monitor_clocking_block);
      if (!vif.monitor_clocking_block.presetn) begin
        if (scoreboard != null) scoreboard.reset_notify();
      end
    end
  endtask : watch_reset

  // A model without hierarchical paths is legitimate; a model that needs the
  // back door without paths is not. The two are separated here, at build, where
  // the cause can still be fixed.
  virtual function void check_register_model_paths();
    uvm_reg regs[$];
    int unsigned without_paths;
    if (!configuration.enable_register_abstraction_layer) return;
    if (configuration.ral == null) return;
    without_paths = 0;
    configuration.ral.get_registers(regs);
    foreach (regs[i]) begin
      if (!regs[i].has_hdl_path()) without_paths++;
    end
    if (without_paths == 0) begin
      `uvm_info("ENV",
                $sformatf("every register in %s carries a hierarchical path",
                          configuration.ral.get_name()),
                UVM_HIGH)
    end
    else if (configuration.register_model_requires_backdoor) begin
      `uvm_error("ENV",
                 $sformatf("%0d registers have no hierarchical path and the test declared the back door is required; a back-door access would fail at its first use",
                           without_paths))
    end
    else begin
      `uvm_info("ENV",
                $sformatf("%0d registers have no hierarchical path; the front door needs none, and no back-door access was declared as required",
                          without_paths),
                UVM_MEDIUM)
    end
  endfunction : check_register_model_paths

  virtual function void check_phase(uvm_phase phase);
    super.check_phase(phase);
    foreach (master_agt[i]) begin
      if (master_agt[i].monitor == null) begin
        `uvm_error("ENV",
                   $sformatf("%s has no monitor", master_agt[i].get_full_name()))
      end
    end
    foreach (slave_agt[i]) begin
      if (slave_agt[i].monitor == null) begin
        `uvm_error("ENV",
                   $sformatf("%s has no monitor", slave_agt[i].get_full_name()))
      end
    end
    if (configuration.enable_scoreboard && scoreboard == null) begin
      `uvm_error("ENV", "the scoreboard is enabled and was not created")
    end
  endfunction : check_phase

  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    `uvm_info("ENV",
              $sformatf("%s masters %0d, slaves %0d, scoreboard %s, coverage %s, register layer %s",
                        get_full_name(),
                        master_agt.size(), slave_agt.size(),
                        (scoreboard != null) ? "present" : "absent",
                        (coverage_report != null) ? "present" : "absent",
                        (configuration.enable_register_abstraction_layer) ? "enabled" : "disabled"),
              UVM_LOW)
  endfunction : report_phase

endclass : valakhilya_apb_uvm_vip_environment

`endif // VALAKHILYA_APB_UVM_VIP_ENVIRONMENT_GUARD
