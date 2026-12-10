// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_apb_uvm_vip_environment_configuration.sv
// Purpose : how many agents there are, how each is configured, and what the
//           environment builds around them.
// Version : 3.0.1

// THE WHOLE TESTBENCH IN ONE OBJECT
// =========================================================================
//
// A test randomizes or edits this object and hands it to the environment in
// the build phase. Everything the environment decides comes from here, so a
// reader of one file knows what the run will build.
//
// Two lists and two counts
// ------------------------
// num_masters and num_slaves say how many agents exist. masters[] and
// slaves[] hold their configurations. The counts are the authority and the
// lists are filled to match: get_master() and get_slave() create a default
// configuration on first use, so a test that only needs one master sets
// nothing at all, while a test with four ports sets four entries and leaves
// the counts alone.
//
// The register model sits here, not in an agent
// ---------------------------------------------
// The model belongs to the environment because it describes the address
// space, and the address space is shared by every agent on the bus. It may
// cover only part of that space: the scoreboard models the space itself and
// consults the model where the model reaches.
//
// A model without hierarchical paths is supported
// -----------------------------------------------
// Every check in this VIP runs through the front door: the map, the adapter
// and the bus. None of them needs an HDL path, and the seed of the expected
// memory is taken from get_reset(), which is model metadata and not a
// hardware peek. What does not work is the back door: UVM_BACKDOOR,
// uvm_hdl_read, peek and poke resolve get_full_hdl_path(), get an empty
// string and fail at the first use.
//
// That failure is a UVM fatal raised inside the register layer, usually
// before any stimulus, and the message names the register but never says that
// the cause is a model built without paths. check_register_model_paths()
// therefore reports the situation once, as information, at the end of the
// build phase; and when the test has declared that it needs the back door, by
// setting register_model_requires_backdoor, the same situation is an error.
// The distinction is the point: most register tests use the front door only,
// and a message that fires for all of them would teach users to ignore it.
//
// =========================================================================
`ifndef VALAKHILYA_APB_UVM_VIP_ENVIRONMENT_CONFIGURATION_GUARD
`define VALAKHILYA_APB_UVM_VIP_ENVIRONMENT_CONFIGURATION_GUARD

class valakhilya_apb_uvm_vip_environment_configuration extends uvm_object;

  // ---- how many agents ---------------------------------------------------

  // Number of master agents, 1 up to VALAKHILYA_APB_UVM_VIP_MAX_MASTERS. A
  // bus with no master has nothing to drive it, so zero is not offered.
  int unsigned num_masters;

  // Number of slave agents, 0 up to VALAKHILYA_APB_UVM_VIP_MAX_SLAVES. Zero is
  // legal: a master-only environment driving a design whose slave is the
  // design under test is the ordinary shape of a verification bench.
  int unsigned num_slaves;

  // ---- the agents themselves ---------------------------------------------

  // One entry per master agent, created on demand by get_master().
  valakhilya_apb_uvm_vip_master_configuration masters[$];

  // One entry per slave agent, created on demand by get_slave().
  valakhilya_apb_uvm_vip_slave_configuration slaves[$];

  // ---- what the environment builds ---------------------------------------

  // Creates the scoreboard and connects both analysis ports to it.
  bit enable_scoreboard;

  // Creates the master subscriber, the slave subscriber and the collector.
  // Off by default, because coverage costs simulation time and a test that
  // does not read it should not pay for it.
  bit enable_coverage;

  // Creates the register adapter and the predictor and connects the model
  // supplied in ral.
  bit enable_register_abstraction_layer;

  // The user register model. May be null when the register layer is off, and
  // may cover only part of the address space when it is on.
  uvm_reg_block ral;

  // Set by a test that intends to use the back door. It turns the missing-path
  // report from information into an error at build, where the cause can still
  // be fixed.
  bit register_model_requires_backdoor;

  // ---- scoreboard strictness ---------------------------------------------

  // When set, the scoreboard reports a mismatch and continues instead of
  // failing. Used by a test that is measuring how often a design fails.
  bit scoreboard_report_only;

  // When set, a read of an address outside the register model is checked
  // against the memory model only. When clear, the scoreboard treats an
  // address the model does not cover as an error, which is what a test of a
  // fully mapped design wants.
  int unsigned scoreboard_strict_address;

  // Prefix of the messages of the environment itself.
  string report_id;

  `uvm_object_utils_begin(valakhilya_apb_uvm_vip_environment_configuration)
    `uvm_field_int(num_masters,      UVM_ALL_ON)
    `uvm_field_int(num_slaves,       UVM_ALL_ON)
    `uvm_field_int(enable_scoreboard, UVM_ALL_ON)
    `uvm_field_int(enable_coverage,  UVM_ALL_ON)
    `uvm_field_int(enable_register_abstraction_layer, UVM_ALL_ON)
    `uvm_field_int(register_model_requires_backdoor,  UVM_ALL_ON)
    `uvm_field_int(scoreboard_report_only,            UVM_ALL_ON)
    `uvm_field_int(scoreboard_strict_address,         UVM_ALL_ON)
    `uvm_field_string(report_id,     UVM_ALL_ON)
  `uvm_object_utils_end

  // ---- construction ------------------------------------------------------

  function new(string name = "environment_configuration");
    super.new(name);
    num_masters                        = 1;
    num_slaves                         = 1;
    enable_scoreboard                  = 1'b1;
    enable_coverage                    = 1'b0;
    enable_register_abstraction_layer  = 1'b0;
    ral                                = null;
    register_model_requires_backdoor   = 1'b0;
    scoreboard_report_only             = 1'b0;
    scoreboard_strict_address          = 1;
    report_id                          = "env";
  endfunction

  // ---- access to the agent configurations --------------------------------

  // The configuration of master idx, created with its defaults the first time
  // it is asked for. Asking for an index beyond the configured count is an
  // error: the count is the authority, and growing a list past it would build
  // an environment the test did not describe.
  function valakhilya_apb_uvm_vip_master_configuration get_master(int unsigned idx);
    valakhilya_apb_uvm_vip_master_configuration configuration;
    if (idx >= num_masters) begin
      `uvm_fatal(report_id,
                 $sformatf("get_master(%0d) is outside the %0d master agents this environment configures",
                           idx, num_masters))
    end
    while (masters.size() <= idx) begin
      configuration = valakhilya_apb_uvm_vip_master_configuration::type_id::create(
                        $sformatf("master_configuration_%0d", masters.size()));
      configuration.report_id = $sformatf("master%0d", masters.size());
      masters.push_back(configuration);
    end
    return masters[idx];
  endfunction

  // The configuration of slave idx, on the same terms.
  function valakhilya_apb_uvm_vip_slave_configuration get_slave(int unsigned idx);
    valakhilya_apb_uvm_vip_slave_configuration configuration;
    if (idx >= num_slaves) begin
      `uvm_fatal(report_id,
                 $sformatf("get_slave(%0d) is outside the %0d slave agents this environment configures",
                           idx, num_slaves))
    end
    while (slaves.size() <= idx) begin
      configuration = valakhilya_apb_uvm_vip_slave_configuration::type_id::create(
                        $sformatf("slave_configuration_%0d", slaves.size()));
      configuration.report_id = $sformatf("slave%0d", slaves.size());
      slaves.push_back(configuration);
    end
    return slaves[idx];
  endfunction

  // ---- validation --------------------------------------------------------

  // Called at the start of the environment build phase, before anything is
  // created.
  //
  // Three things can be wrong here, and each would otherwise show up as a
  // confusing failure much later:
  //
  //   the counts exceed the compiled ceiling, so the agent arrays the
  //   environment declares cannot hold them
  //
  //   two agents on one bus disagree about the protocol version, so one side
  //   drives pins the other does not sample
  //
  //   the register layer is on with no model, so the adapter has nothing to
  //   adapt
  function void check_config();
    int unsigned index;
    valakhilya_apb_uvm_vip_apb_version bus_version;

    // An environment with no master is a supported one: the design under test
    // may be the master, with this VIP supplying the slave side that answers
    // it. What cannot be supported is a bus with no agent at all, because then
    // nothing is verified and every check would pass by doing nothing.
    if (num_masters == 0 && num_slaves == 0) begin
      `uvm_fatal(report_id,
                 "the environment has no agent at all; set num_masters or num_slaves")
    end
    if (num_masters > `VALAKHILYA_APB_UVM_VIP_MAX_MASTERS) begin
      `uvm_fatal(report_id,
                 $sformatf("num_masters is %0d; the compiled ceiling is %0d, raise VALAKHILYA_APB_UVM_VIP_MAX_MASTERS to go beyond it",
                           num_masters, `VALAKHILYA_APB_UVM_VIP_MAX_MASTERS))
    end
    if (num_slaves > `VALAKHILYA_APB_UVM_VIP_MAX_SLAVES) begin
      `uvm_fatal(report_id,
                 $sformatf("num_slaves is %0d; the compiled ceiling is %0d, raise VALAKHILYA_APB_UVM_VIP_MAX_SLAVES to go beyond it",
                           num_slaves, `VALAKHILYA_APB_UVM_VIP_MAX_SLAVES))
    end

    // Fill both lists so that every agent has a configuration by the time
    // this function returns.
    for (index = 0; index < num_masters; index++) begin
      void'(get_master(index));
    end
    for (index = 0; index < num_slaves; index++) begin
      void'(get_slave(index));
    end

    // One bus carries one protocol. The version of the first master is the
    // version of the bus, and every other agent must agree with it. With no
    // master the first slave sets the version instead: the bus still carries
    // one protocol, and every other slave must agree with that one.
    bus_version = (num_masters != 0) ? masters[0].apb_version
                                     : slaves[0].apb_version;
    for (index = 0; index < num_masters; index++) begin
      if (masters[index].apb_version != bus_version) begin
        `uvm_fatal(report_id,
                   $sformatf("master %0d is %s but master 0 is %s; one bus carries one protocol version",
                             index, masters[index].apb_version.name(), bus_version.name()))
      end
    end
    for (index = 0; index < num_slaves; index++) begin
      if (slaves[index].apb_version != bus_version) begin
        `uvm_fatal(report_id,
                   $sformatf("slave %0d is %s but the master side is %s; one bus carries one protocol version",
                             index, slaves[index].apb_version.name(), bus_version.name()))
      end
    end

    if (enable_register_abstraction_layer == 1'b1 && ral == null) begin
      `uvm_fatal(report_id,
                 "enable_register_abstraction_layer is set but ral is null; assign a register model or switch the layer off")
    end
  endfunction

  // ---- the register model ------------------------------------------------

  // Reports whether the model carries hierarchical paths.
  //
  // Information by default, because a front-door-only model is a supported
  // configuration and the ordinary one. An error when the test has said it
  // needs the back door, because then the missing path is a fault in the
  // testbench and it is cheaper to stop now than at the first peek.
  //
  // What is tested is whether the block has a path at all. A path that exists
  // and is wrong cannot be detected from here: nothing in a bus VIP can see
  // the design's hierarchy. That limitation is stated rather than papered
  // over.
  function void check_register_model_paths();
    if (enable_register_abstraction_layer == 1'b0) begin
      return;
    end
    if (ral == null) begin
      return;
    end

    if (!ral.has_hdl_path()) begin
      if (register_model_requires_backdoor == 1'b1) begin
        `uvm_fatal(report_id,
                   "the register model has no hierarchical path and the test declares that it needs the back door; add a block path and a path per register, or clear register_model_requires_backdoor")
      end
      `uvm_info(report_id,
                "the register model has no hierarchical path: front-door access, the predictor and the memory seed all work, the back door does not",
                UVM_LOW)
      return;
    end

    `uvm_info(report_id,
              "the register model carries hierarchical paths, so the back door is available",
              UVM_HIGH)
  endfunction

  // ---- printing ----------------------------------------------------------

  // The whole configuration in one block, printed at the start of a run. A
  // log that begins with this is enough to reconstruct what was built.
  function void print_config();
    int unsigned index;
    string text;

    text = "environment configuration\n";
    text = {text, $sformatf("  masters           : %0d\n", num_masters)};
    text = {text, $sformatf("  slaves            : %0d\n", num_slaves)};
    text = {text, $sformatf("  scoreboard        : %0b\n", enable_scoreboard)};
    text = {text, $sformatf("  coverage          : %0b\n", enable_coverage)};
    text = {text, $sformatf("  register layer    : %0b\n", enable_register_abstraction_layer)};
    text = {text, $sformatf("  back door needed  : %0b\n", register_model_requires_backdoor)};
    text = {text, $sformatf("  report only       : %0b\n", scoreboard_report_only)};
    text = {text, $sformatf("  strict address    : %0d\n", scoreboard_strict_address)};

    for (index = 0; index < masters.size(); index++) begin
      text = {text, $sformatf("  master %0d          : %s\n", index, masters[index].convert2string())};
    end
    for (index = 0; index < slaves.size(); index++) begin
      text = {text, $sformatf("  slave  %0d          : %s\n", index, slaves[index].convert2string())};
    end

    `uvm_info(report_id, text, UVM_LOW)
  endfunction

endclass

`endif // VALAKHILYA_APB_UVM_VIP_ENVIRONMENT_CONFIGURATION_GUARD
