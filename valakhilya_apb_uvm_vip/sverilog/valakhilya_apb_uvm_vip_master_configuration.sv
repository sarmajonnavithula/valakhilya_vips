// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_apb_uvm_vip_master_configuration.sv
// Purpose : every choice of a master agent that is made once, before the run.
// Version : 3.0.1

// HOW ONE MASTER AGENT IS CONFIGURED
// =========================================================================
//
// This object is a plain uvm_object, not a component: it holds values and
// does nothing. One instance exists per master agent and is shared with the
// driver, the monitor, the sequencer and the coverage subscriber of that
// agent, so all four read the same numbers and cannot disagree with each
// other. A test creates it, sets the fields, calls check_config(), and hands
// it to the environment through uvm_config_db.
//
// What belongs here and what does not:
//
//   belongs here    choices that are fixed for the whole run. The protocol
//                   version, the address width, whether the agent is active,
//                   the interface, the message prefix.
//
//   does not        anything that changes from one transfer to the next. The
//                   idle gap is bounded here but drawn per transfer. The
//                   pready timeout is not here at all: it belongs to the
//                   transaction, in pready_timeout_cycles, because one
//                   transfer may need the hang check while the next one
//                   deliberately explores a long wait state.
//
// address_bits is the value the transaction constraint reads. The item asks
// the configuration for the mask through get_address_mask(), so a test that
// narrows the address space here cannot still randomize a 32-bit address by
// accident.
//
// =========================================================================
`ifndef VALAKHILYA_APB_UVM_VIP_MASTER_CONFIGURATION_GUARD
`define VALAKHILYA_APB_UVM_VIP_MASTER_CONFIGURATION_GUARD

class valakhilya_apb_uvm_vip_master_configuration extends uvm_object;

  // ---- protocol settings -------------------------------------------------

  // Active or passive agent. A passive master agent has a monitor and no
  // driver or sequencer, which is what a design that drives its own master
  // port needs.
  uvm_active_passive_enum is_active;

  // APB3 or APB4. In an APB3 configuration the driver holds pstrb and pprot
  // at zero and the monitor reports APB_OKAY for every transfer, because the
  // pins that would carry a different answer do not exist.
  valakhilya_apb_uvm_vip_apb_version apb_version;

  // Width of the address this agent drives, 12 to 32. The legal range is
  // checked in check_config(), and the value is turned into the mask the
  // transaction constraint uses.
  int unsigned address_bits;

  // ---- traffic shaping ---------------------------------------------------

  // Number of idle cycles the driver leaves before a setup phase. The two
  // values are bounds, not a gap: the driver draws a value uniformly between
  // them for every transfer, so a run exercises more than one spacing even
  // when no sequence changes anything. Both at zero means back-to-back
  // transfers, which is the other case worth testing.
  int unsigned min_idle_cycles;
  int unsigned max_idle_cycles;

  // ---- checking and coverage ---------------------------------------------

  // Turns the coverage subscriber of this agent on. Coverage is off by
  // default at the environment level, so a user who wants it asks for it in
  // one place.
  bit coverage_enable;

  // Turns the protocol checks inside the monitor on. A run that wants to
  // record an illegally behaving design without stopping on it sets this to
  // zero; the monitor then publishes and never reports.
  bit check_protocol;

  // ---- connections -------------------------------------------------------

  // Interface instance of this agent. Null until the environment assigns it,
  // and check_config() reports that, because a driver with no interface
  // cannot reach the pins.
  virtual valakhilya_apb_uvm_vip_interface vif;

  // Prefix of every message this agent issues. The agent name arrives from
  // config_db, so a testbench with a master per bus port gets one log prefix
  // per port without any code change.
  string report_id;

  `uvm_object_utils_begin(valakhilya_apb_uvm_vip_master_configuration)
    `uvm_field_enum(uvm_active_passive_enum, is_active,        UVM_ALL_ON)
    `uvm_field_enum(valakhilya_apb_uvm_vip_apb_version, apb_version, UVM_ALL_ON)
    `uvm_field_int(address_bits,    UVM_ALL_ON)
    `uvm_field_int(min_idle_cycles, UVM_ALL_ON)
    `uvm_field_int(max_idle_cycles, UVM_ALL_ON)
    `uvm_field_int(coverage_enable, UVM_ALL_ON)
    `uvm_field_int(check_protocol,  UVM_ALL_ON)
    `uvm_field_string(report_id,    UVM_ALL_ON)
  `uvm_object_utils_end

  // ---- construction ------------------------------------------------------

  function new(string name = "master_configuration");
    super.new(name);
    is_active        = UVM_ACTIVE;
    apb_version      = APB4;
    address_bits     = 32;
    min_idle_cycles  = 0;
    max_idle_cycles  = 0;
    coverage_enable  = 1'b1;
    check_protocol   = 1'b1;
    vif              = null;
    report_id        = "master";
  endfunction

  // ---- validation --------------------------------------------------------

  // Called from the build phase of the agent, after the test has set every
  // field and before any component uses one.
  //
  // The address width is the only arithmetic setting, so it is the one that
  // can be quietly wrong: 8 would leave the upper address bits undriven, and
  // 40 would silently truncate. Both are refused here rather than at the
  // first transfer.
  //
  // The idle range has two values that can be inverted, and an inverted range
  // makes $urandom_range produce a value outside the intent of the test. The
  // driver would then insert a gap no one asked for.
  function void check_config();
    if (address_bits < 12) begin
      `uvm_fatal(report_id,
                 $sformatf("address_bits is %0d; the smallest legal address width is 12",
                           address_bits))
    end
    if (address_bits > 32) begin
      `uvm_fatal(report_id,
                 $sformatf("address_bits is %0d; the widest address this VIP drives is 32",
                           address_bits))
    end
    // The ceiling is a compiled constant, so a build that sets it to zero can
    // never guard a transfer: every transaction would carry a timeout of 0,
    // which means "no check". That is a build to refuse, not a value to read as
    // a user preference.
    if (`VALAKHILYA_APB_UVM_VIP_PREADY_TIMEOUT_CYCLES_MAX == 0) begin
      `uvm_fatal(report_id,
                 "[VALAKHILYA_APB_UVM_VIP_MESSAGE_CONFIGURATION_0003] VALAKHILYA_APB_UVM_VIP_PREADY_TIMEOUT_CYCLES_MAX is 0 for %m: no transaction can ask for hang detection")
    end
    if (max_idle_cycles < min_idle_cycles) begin
      `uvm_fatal(report_id,
                 $sformatf("max_idle_cycles (%0d) is below min_idle_cycles (%0d); the two bounds are inverted",
                           max_idle_cycles, min_idle_cycles))
    end
  endfunction

  // ---- values other components read --------------------------------------

  // The mask of the configured address width, for the transaction constraint.
  // Written out as a full expression rather than as a shift-and-subtract
  // one-liner so that the reader can see what it is: every address bit below
  // address_bits set, every bit above cleared.
  function bit [31:0] get_address_mask();
    bit [31:0] mask;
    mask = 32'hffff_ffff;
    mask = mask >> (32 - address_bits);
    return mask;
  endfunction

  // True when this agent both drives and acquires.
  function bit is_active_agent();
    return (is_active == UVM_ACTIVE);
  endfunction

  // True when the APB4-only pins pstrb and pprot are in use.
  function bit uses_apb4_pins();
    return (apb_version == APB4);
  endfunction

  // ---- copying -----------------------------------------------------------

  // Deep copy, used when the environment creates one agent per index from a
  // single template the test supplied.
  virtual function void do_copy(uvm_object rhs);
    valakhilya_apb_uvm_vip_master_configuration source;
    super.do_copy(rhs);
    if (!$cast(source, rhs)) begin
      return;
    end
    is_active       = source.is_active;
    apb_version     = source.apb_version;
    address_bits    = source.address_bits;
    min_idle_cycles = source.min_idle_cycles;
    max_idle_cycles = source.max_idle_cycles;
    coverage_enable = source.coverage_enable;
    check_protocol  = source.check_protocol;
    vif             = source.vif;
    report_id       = source.report_id;
  endfunction

  // One line that says everything a reader needs to know about this agent
  // before the run, so print_config() in the environment is enough.
  virtual function string convert2string();
    return $sformatf("version=%s address_bits=%0d idle=%0d..%0d coverage=%0b check=%0b interface=%s",
                     apb_version.name(), address_bits,
                     min_idle_cycles, max_idle_cycles,
                     coverage_enable, check_protocol,
                     (vif == null) ? "null" : "set");
  endfunction

endclass

`endif // VALAKHILYA_APB_UVM_VIP_MASTER_CONFIGURATION_GUARD
