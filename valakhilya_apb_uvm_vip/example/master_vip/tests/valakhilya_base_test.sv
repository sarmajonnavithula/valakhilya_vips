// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_base_test.sv
// Purpose : the skeleton every test of this example extends.
// Version : 3.0.1

// THE SKELETON
// =========================================================================
//
// One active master drives the design under test. One passive slave agent
// watches the same pins, so the scoreboard compares what the master asked for
// with what the design actually answered; a passive agent has no driver and
// cannot alter the bus it is judging.
//
// A test overrides four things and nothing else:
//
//   bus_version()      APB3 or APB4, which sets the configurations and the
//                      design's strobe mode together
//   configure()        the configuration, after the defaults are built
//   run_test_body()    the stimulus
//   scoreboard_enabled() and coverage_enabled(), when a test cannot be judged
//                      by the scoreboard at all
//
// Every test is bounded in time by run_timeout. A test that hangs without a
// waveform is the most expensive failure there is, so the timeout is raised
// as a UVM fatal naming the test, and the run then ends with a log that says
// which test it was.
//
// =========================================================================

`ifndef VALAKHILYA_BASE_TEST_GUARD
`define VALAKHILYA_BASE_TEST_GUARD

class valakhilya_base_test extends uvm_test;

  `uvm_component_utils(valakhilya_base_test)

  valakhilya_apb_uvm_vip_environment                env;
  valakhilya_apb_uvm_vip_environment_configuration  cfg;
  valakhilya_apb_uvm_vip_master_configuration       master_cfg;
  valakhilya_apb_uvm_vip_slave_configuration        slave_cfg;
  valakhilya_example_ral_block                      ral_model;

  virtual valakhilya_apb_uvm_vip_interface vif;
  virtual valakhilya_tb_control_if         control;

  // Bounds of one test run. A transfer of the design takes at most a few
  // hundred cycles, so ten thousand cycles of 20 ns is generous by two orders
  // of magnitude and still short enough to fail fast.
  int unsigned run_timeout_ns = 200_000;

  function new(string name = "valakhilya_base_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction : new

  // ---- what a derived test overrides -----------------------------------

  virtual function valakhilya_apb_uvm_vip_apb_version bus_version();
    return APB4;
  endfunction : bus_version

  virtual function bit scoreboard_enabled();
    return 1'b1;
  endfunction : scoreboard_enabled

  // Coverage is off for this example (D-86). XSim 2022.2 does not support
  // covergroup collection: it ignores the interface's cover properties and
  // cannot place the bins, so a run would report coverage that was never
  // collected. Returning one here is the whole of switching it back on, and
  // should be done when the project moves to a simulator that collects it.
  // The coverage classes themselves are compiled either way: nothing about
  // them is removed, and no test is deleted.
  // The register model is built for every test but switched on only where a
  // test asks for it. Two reasons: the front-door path through the adapter and
  // the predictor is itself under test, and it should be proved by a test that
  // says so rather than exercised incidentally by the other ten; and a test
  // whose stimulus is written directly on the bus must not have a second,
  // silently different view of the same registers.
  virtual function bit ral_enabled();
    return 1'b0;
  endfunction : ral_enabled

  virtual function bit coverage_enabled();
    return 1'b0;
  endfunction : coverage_enabled

  virtual function void configure();
  endfunction : configure

  virtual task run_test_body();
  endtask : run_test_body

  // ---- the skeleton -----------------------------------------------------

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);

    if (!uvm_config_db #(virtual valakhilya_apb_uvm_vip_interface)::get(
            this, "", "vif", vif)) begin
      `uvm_fatal("TEST", "no virtual interface was found; tb_top sets it before run_test")
    end
    if (!uvm_config_db #(virtual valakhilya_tb_control_if)::get(
            this, "", "tb_control", control)) begin
      `uvm_fatal("TEST", "no testbench control interface was found; tb_top sets it before run_test")
    end

    control.wait_states    = 4'd0;
    control.never_ready    = 1'b0;
    control.strobes_enable = (bus_version() == APB4) ? 1'b1 : 1'b0;

    cfg = valakhilya_apb_uvm_vip_environment_configuration::type_id::create("cfg");
    cfg.num_masters = 1;
    cfg.num_slaves  = 1;
    cfg.report_id   = "TEST";

    master_cfg = cfg.get_master(0);
    master_cfg.is_active       = UVM_ACTIVE;
    master_cfg.apb_version      = bus_version();
    master_cfg.address_bits     = 12;
    master_cfg.min_idle_cycles  = 0;
    master_cfg.max_idle_cycles  = 3;
    master_cfg.coverage_enable  = coverage_enabled();
    master_cfg.check_protocol   = 1'b1;
    master_cfg.vif              = vif;
    master_cfg.report_id        = "MASTER0";

    slave_cfg = cfg.get_slave(0);
    slave_cfg.is_active     = UVM_PASSIVE;
    slave_cfg.apb_version   = bus_version();
    slave_cfg.address_bits  = 12;
    slave_cfg.vif           = vif;
    slave_cfg.report_id     = "SLAVE0";

    if (ral_enabled()) begin
      ral_model = valakhilya_example_ral_block::type_id::create("ral_model");
      ral_model.build();
      ral_model.reset();
      cfg.ral      = ral_model;
      cfg.enable_register_abstraction_layer = 1'b1;
      `uvm_info("TEST",
                $sformatf("register layer enabled: %0d registers over the map described by %s",
                          ral_model.num_regs, ral_model.get_name()), UVM_LOW)
    end
    else begin
      cfg.ral      = null;
      cfg.enable_register_abstraction_layer = 1'b0;
    end

    cfg.enable_scoreboard = scoreboard_enabled();
    cfg.enable_coverage   = coverage_enabled();
    cfg.check_config();

    // The design clears its memory at reset, so a word that has never been
    // written reads as zero. The scoreboard's model starts unknown, and a read
    // of a word it has never seen written is therefore not evidence either way:
    // it is reported as uninitialised, not as a mismatch.
    uvm_config_db #(bit)::set(this, "env.scoreboard", "report_uninitialised_read", 1'b0);

    // Every transaction is recorded, so the waveform carries the transactions
    // and not only the pins.
    uvm_config_db #(uvm_bitstream_t)::set(this, "*", "recording_detail", UVM_FULL);

    uvm_config_db #(valakhilya_apb_uvm_vip_environment_configuration)::set(
        this, "env", "configuration", cfg);

    env = valakhilya_apb_uvm_vip_environment::type_id::create("env", this);

    configure();
  endfunction : build_phase

  virtual function void end_of_elaboration_phase(uvm_phase phase);
    string verbosity;
    super.end_of_elaboration_phase(phase);

    // Two levels, and only two, so that a log is readable without a viewer.
    // UVM_HIGH is the default for the example: it prints every item the driver
    // is handed, every setup phase it drives and every transaction the
    // monitors observe. The author of the VIP cannot see a waveform on the
    // machine that runs the regression, so the log has to carry what a
    // waveform would. +VERBOSITY=medium turns it back down.
    if ($value$plusargs("VERBOSITY=%s", verbosity) && verbosity == "medium") begin
      uvm_top.set_report_verbosity_level_hier(UVM_MEDIUM);
    end
    else begin
      uvm_top.set_report_verbosity_level_hier(UVM_HIGH);
    end

    uvm_top.print_topology();
  endfunction : end_of_elaboration_phase

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this, "test body");

    fork
      run_test_body();
      begin
        #(run_timeout_ns * 1ns);
        `uvm_fatal("TEST_TIMEOUT",
                   $sformatf("%s did not finish within %0d ns; the run was stopped",
                             get_type_name(), run_timeout_ns))
      end
    join_any
    disable fork;

    // One cycle of grace so that the last monitor sample and the scoreboard's
    // check_phase see a settled bus.
    #100ns;

    phase.drop_objection(this, "test body");
  endtask : run_phase

  // ---- helpers used by the tests ---------------------------------------

  // Runs a master sequence on the single active master.
  virtual task run_master_seq(valakhilya_apb_uvm_vip_base_sequence seq,
                              int unsigned num_transactions = 10,
                              bit [31:0] addr_min = 32'h0000_0000,
                              bit [31:0] addr_max = 32'h0000_0700);
    // Assigned, not randomized through a `local::` inline block: XSim 2022.2
    // returns success from that block and applies none of it, so every test
    // used to run with the sequence's constructor defaults (ten transfers over
    // the whole window) whatever it asked for. See D-105.
    seq.num_transactions = num_transactions;
    seq.addr_min         = addr_min;
    seq.addr_max         = addr_max;
    seq.start(env.master_agt[0].sequencer);
  endtask : run_master_seq

  // Runs a virtual sequence, which owns the reset line and the master handle.
  virtual task run_virtual_seq(valakhilya_apb_uvm_vip_virtual_sequence_base seq);
    seq.environment_configuration = cfg;
    seq.ral = cfg.ral;
    seq.start(env.vseqr);
  endtask : run_virtual_seq

endclass : valakhilya_base_test

`endif // VALAKHILYA_BASE_TEST_GUARD
