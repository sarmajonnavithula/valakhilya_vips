// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_slave_base_test.sv
// Purpose : the skeleton every test of the slave example extends.
// Version : 3.0.1

// THE SLAVE EXAMPLE SKELETON
// =========================================================================
//
// The design under test is the master; the VIP is the slave that answers it.
// There is no master agent in the environment, and that is deliberate: the
// environment is configured with num_masters = 0 and one active slave, so
// every pin of the request side belongs to the design and every pin of the
// response side belongs to the VIP. Nothing in the testbench can move a
// request pin, so what the slave answers is an answer to the design's own bus
// and to nothing else.
//
// A test overrides four things and nothing else:
//
//   bus_version()          APB3 or APB4
//   expected_wait_states() how many access cycles the slave is told to insert
//   expect_error()         whether the slave is told to answer with SLVERR
//   partial_writes()       whether the master writes with strobes
//
// and may override num_transfers(), base_address() and expected_completions()
// when it deliberately cuts a transfer short.
//
// The judge is valakhilya_slave_checker, which reads the master's own counters
// after the run. The scoreboard of the VIP is not used here: it compares a
// master's request with a slave's answer, and there is no VIP master to compare
// with. Judging the slave is this example's job, and it is done against what
// the slave was configured to do, not against a second model of the bus.
//
// =========================================================================

`ifndef VALAKHILYA_SLAVE_BASE_TEST_GUARD
`define VALAKHILYA_SLAVE_BASE_TEST_GUARD

class valakhilya_slave_base_test extends uvm_test;

  `uvm_component_utils(valakhilya_slave_base_test)

  valakhilya_apb_uvm_vip_environment                env;
  valakhilya_apb_uvm_vip_environment_configuration  cfg;
  valakhilya_apb_uvm_vip_slave_configuration        slave_cfg;
  valakhilya_slave_checker                          checker_inst;

  virtual valakhilya_apb_uvm_vip_interface vip_if;
  virtual valakhilya_slave_control_if      control;

  // The design runs one transfer in a few dozen cycles, so this is generous
  // by two orders of magnitude and still short enough to fail fast.
  int unsigned run_timeout_ns = 200_000;

  function new(string name = "valakhilya_slave_base_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction : new

  // ---- what a derived test overrides -----------------------------------

  virtual function valakhilya_apb_uvm_vip_apb_version bus_version();
    return APB4;
  endfunction : bus_version

  virtual function int unsigned expected_wait_states();
    return 0;
  endfunction : expected_wait_states

  virtual function bit expect_error();
    return 1'b0;
  endfunction : expect_error

  virtual function bit partial_writes();
    return 1'b0;
  endfunction : partial_writes

  virtual function int unsigned num_transfers();
    return 8;
  endfunction : num_transfers

  virtual function bit [31:0] base_address();
    return 32'h0000_0100;
  endfunction : base_address

  // How many transfers the design should report as completed. A test that cuts
  // a transfer with reset overrides this, because the cut transfer is neither
  // completed nor a fault.
  virtual function int unsigned expected_completions();
    return num_transfers();
  endfunction : expected_completions

  // ---- the skeleton -----------------------------------------------------

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);

    if (!uvm_config_db #(virtual valakhilya_apb_uvm_vip_interface)::get(
            this, "", "vif", vip_if)) begin
      `uvm_fatal("SLAVE_TEST", "no virtual interface was found; tb_top sets it before run_test")
    end
    if (!uvm_config_db #(virtual valakhilya_slave_control_if)::get(
            this, "", "tb_control", control)) begin
      `uvm_fatal("SLAVE_TEST", "no control interface was found; tb_top sets it before run_test")
    end

    // What the design is told to run. Set here rather than in run_phase so
    // that the very first edge after start carries the intended values.
    control.start                = 1'b0;
    control.num_transfers        = num_transfers();
    control.base_address         = base_address();
    control.expected_wait_states = expected_wait_states();
    control.expect_error         = expect_error();
    control.partial_writes       = partial_writes();

    cfg = valakhilya_apb_uvm_vip_environment_configuration::type_id::create("cfg");
    // No master agent: the design is the master. One active slave: the VIP.
    cfg.num_masters = 0;
    cfg.num_slaves  = 1;
    cfg.report_id   = "SLAVE_TEST";

    slave_cfg = cfg.get_slave(0);
    slave_cfg.is_active              = UVM_ACTIVE;
    slave_cfg.apb_version            = bus_version();
    slave_cfg.address_bits           = 12;
    slave_cfg.min_pready_delay       = expected_wait_states();
    slave_cfg.max_pready_delay       = expected_wait_states();
    slave_cfg.error_injection_enable = expect_error();
    slave_cfg.reactive_mode          = 1'b0;
    slave_cfg.mem_init_value         = 32'h0000_0000;
    // APB3 has no strobes: a write is always a whole word. On APB4 the
    // strobes are honoured, which is what makes the partial-write test mean
    // anything.
    slave_cfg.use_strobes            = (bus_version() == APB4) ? 1'b1 : 1'b0;
    slave_cfg.vif                    = vip_if;
    slave_cfg.report_id              = "SLAVE0";

    // The VIP scoreboard compares a VIP master with a VIP slave, and there is
    // no VIP master here. The judge of this example is the checker below.
    cfg.enable_scoreboard = 1'b0;
    cfg.enable_coverage   = 1'b0;
    cfg.ral               = null;
    cfg.enable_register_abstraction_layer = 1'b0;

    cfg.check_config();

    uvm_config_db #(valakhilya_apb_uvm_vip_environment_configuration)::set(
        this, "env", "configuration", cfg);
    uvm_config_db #(uvm_bitstream_t)::set(this, "*", "recording_detail", UVM_FULL);

    env     = valakhilya_apb_uvm_vip_environment::type_id::create("env", this);
    checker_inst = valakhilya_slave_checker::type_id::create("checker_inst", this);

    `uvm_info("SLAVE_TEST",
              $sformatf("%s: %0d transfers of %s over 0x%08h..0x%08h, %0d wait states, %s expected",
                        get_type_name(), num_transfers(), bus_version().name(),
                        base_address(), base_address() + (num_transfers() * 4) - 4,
                        expected_wait_states(), expect_error() ? "SLVERR" : "OKAY"),
              UVM_LOW)
  endfunction : build_phase

  virtual function void end_of_elaboration_phase(uvm_phase phase);
    string verbosity;
    super.end_of_elaboration_phase(phase);
    // The log carries what a waveform would: UVM_HIGH by default, because the
    // machine that runs the regression cannot show a waveform. +VERBOSITY=
    // medium turns it back down.
    if ($value$plusargs("VERBOSITY=%s", verbosity) && verbosity == "medium") begin
      uvm_top.set_report_verbosity_level_hier(UVM_MEDIUM);
    end
    else begin
      uvm_top.set_report_verbosity_level_hier(UVM_HIGH);
    end
    uvm_top.print_topology();
  endfunction : end_of_elaboration_phase

  // Waits for the design to finish, with a bound. A design that never
  // finishes is the most expensive failure there is, so it is named.
  virtual task wait_for_design_done();
    fork
      begin
        @(posedge control.done);
      end
      begin
        #(run_timeout_ns * 1ns);
        `uvm_fatal("SLAVE_TEST_TIMEOUT",
                   $sformatf("%s: the design did not finish within %0d ns",
                             get_type_name(), run_timeout_ns))
      end
    join_any
    disable fork;
  endtask : wait_for_design_done

  // The reset is released by tb_top after RESET_CYCLES edges, and a test cannot
  // know that number: it is a parameter of the top, and a test that counted
  // cycles would pulse start before the design was out of reset, where the
  // design would not see it and would wait for a run that never began. The test
  // therefore waits on presetn itself, which is the condition that matters.
  virtual task wait_for_reset_release();
    if (vip_if.presetn !== 1'b1) begin
      `uvm_info("SLAVE_TEST", "waiting for the design to come out of reset", UVM_HIGH)
      @(posedge vip_if.pclk iff vip_if.presetn === 1'b1);
    end
    @(posedge vip_if.pclk);
    @(posedge vip_if.pclk);
  endtask : wait_for_reset_release

  // A bound on the whole test body. run_design() may wait on a condition that
  // never occurs, and a test that hangs without a message is the most expensive
  // failure there is: it costs a simulator run and says nothing. The watchdog
  // covers the body, not the last step of it, so no wait inside can hang
  // silently.
  virtual task run_body_with_bound();
    fork
      begin
        run_design();
        wait_for_design_done();
      end
      begin
        #(run_timeout_ns * 1ns);
        `uvm_fatal("SLAVE_TEST_TIMEOUT",
                   $sformatf("%s: the test body did not complete within %0d ns",
                             get_type_name(), run_timeout_ns))
      end
    join_any
    disable fork;
  endtask : run_body_with_bound

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this, "slave example test body");

    wait_for_reset_release();
    run_body_with_bound();
    #100ns;   // let the last monitor sample and the checker's phase settle

    checker_inst.record_request(expected_completions(), expected_wait_states(),
                           expect_error());

    phase.drop_objection(this, "slave example test body");
  endtask : run_phase

  // Starts the design and lets it run to completion. A test that interferes
  // with the run, which is what the reset test does, overrides this.
  virtual task run_design();
    // The pulse is applied between edges so that the design samples it at
    // exactly one edge, whatever the simulator's ordering.
    @(negedge vip_if.pclk);
    control.start = 1'b1;
    @(negedge vip_if.pclk);
    control.start = 1'b0;
  endtask : run_design

endclass : valakhilya_slave_base_test

`endif // VALAKHILYA_SLAVE_BASE_TEST_GUARD
