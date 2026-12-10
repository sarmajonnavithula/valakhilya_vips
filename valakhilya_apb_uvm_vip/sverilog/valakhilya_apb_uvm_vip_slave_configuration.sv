// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_apb_uvm_vip_slave_configuration.sv
// Purpose : every choice of a slave agent, including how it answers.
// Version : 3.0.1

// HOW ONE SLAVE AGENT ANSWERS
// =========================================================================
//
// The master configuration holds choices about traffic. This one holds those
// choices and one more thing: the behaviour of the answer. Three fields
// decide what a slave does with a transfer it receives, and they are worth
// reading together.
//
//   reactive_mode       0  the driver answers from its own memory, which is
//                           what makes the VIP usable as a stand-in memory for
//                           a design under test
//                       1  every answer comes from a response sequence, which
//                           is what makes an unusual wait state or an error
//                           possible on purpose
//
//   pready delay range     the number of wait states is drawn uniformly
//                           between the two limits, in cycles of pclk, never
//                           in time, so the same configuration produces the
//                           same waveform in every simulator
//
//   error_injection_enable  when 0 the slave never drives pslverr. It is 0 by
//                           default and no field anywhere makes an error
//                           random: an error happens only when an error
//                           sequence sets inject_error on a response item. A
//                           test that wants an error therefore says so by
//                           name, and the run can be repeated.
//
// mem_init_value is what a read of an address that was never written returns.
// It is a configuration field rather than a constant because a test that
// expects the whole memory to be a known value needs to say which value, and
// because a mismatched expectation is otherwise very hard to read.
//
// =========================================================================
`ifndef VALAKHILYA_APB_UVM_VIP_SLAVE_CONFIGURATION_GUARD
`define VALAKHILYA_APB_UVM_VIP_SLAVE_CONFIGURATION_GUARD

class valakhilya_apb_uvm_vip_slave_configuration extends uvm_object;

  // ---- protocol settings -------------------------------------------------

  // Active or passive agent. A passive slave agent has only a monitor.
  uvm_active_passive_enum is_active;

  // APB3 or APB4. Must match the master on the same bus; the environment
  // configuration checks that, because a bus cannot be two protocols at once.
  valakhilya_apb_uvm_vip_apb_version apb_version;

  // Width of the address this slave answers, 12 to 32.
  int unsigned address_bits;

  // ---- the answer --------------------------------------------------------

  // Smallest number of wait states the slave inserts before pready rises.
  int unsigned min_pready_delay;

  // Largest number of wait states. Equal to the minimum means the delay is
  // fixed at that value; both at zero means the transfer completes in its
  // first access cycle.
  int unsigned max_pready_delay;

  // When 0 the slave never drives pslverr. See the note at the top of the
  // file: this switch permits an error, it never produces one by itself.
  bit error_injection_enable;

  // 1 means every answer comes from a slave sequence, 0 means the driver
  // answers from its own memory. Reported once at the start of the run,
  // because which path a test took is otherwise invisible in a log.
  bit reactive_mode;

  // ---- the built-in memory -----------------------------------------------

  // Value a read returns for an address that was never written.
  bit [31:0] mem_init_value;

  // When set, a write updates only the byte lanes selected by pstrb, so a
  // partial write cannot damage a neighbouring byte. Ignored in APB3, where
  // there are no strobes and a write is always a full word.
  bit use_strobes;

  // ---- connections -------------------------------------------------------

  // Interface instance of this slave. Null until the environment assigns it.
  virtual valakhilya_apb_uvm_vip_interface vif;

  // Prefix of every message this agent issues.
  string report_id;

  `uvm_object_utils_begin(valakhilya_apb_uvm_vip_slave_configuration)
    `uvm_field_enum(uvm_active_passive_enum, is_active,          UVM_ALL_ON)
    `uvm_field_enum(valakhilya_apb_uvm_vip_apb_version, apb_version, UVM_ALL_ON)
    `uvm_field_int(address_bits,          UVM_ALL_ON)
    `uvm_field_int(min_pready_delay,      UVM_ALL_ON)
    `uvm_field_int(max_pready_delay,      UVM_ALL_ON)
    `uvm_field_int(error_injection_enable, UVM_ALL_ON)
    `uvm_field_int(reactive_mode,         UVM_ALL_ON)
    `uvm_field_int(mem_init_value,        UVM_ALL_ON)
    `uvm_field_int(use_strobes,           UVM_ALL_ON)
    `uvm_field_string(report_id,          UVM_ALL_ON)
  `uvm_object_utils_end

  // ---- construction ------------------------------------------------------

  function new(string name = "slave_configuration");
    super.new(name);
    is_active              = UVM_ACTIVE;
    apb_version            = APB4;
    address_bits           = 32;
    min_pready_delay       = 0;
    max_pready_delay       = 0;
    error_injection_enable = 1'b0;
    reactive_mode          = 1'b0;
    mem_init_value         = 32'h0000_0000;
    use_strobes            = 1'b1;
    vif                    = null;
    report_id              = "slave";
  endfunction

  // ---- validation --------------------------------------------------------

  // Called from the build phase of the agent, before the driver answers
  // anything.
  //
  // An inverted delay range is refused rather than quietly repaired. A test
  // that set 5 and 2 has made a mistake about its own intent, and silently
  // answering in two cycles would hide that mistake for the whole run.
  function void check_config();
    if (address_bits < 12) begin
      `uvm_fatal(report_id,
                 $sformatf("address_bits is %0d; the smallest legal address width is 12",
                           address_bits))
    end
    if (address_bits > 32) begin
      `uvm_fatal(report_id,
                 $sformatf("address_bits is %0d; the widest address this VIP answers is 32",
                           address_bits))
    end
    if (max_pready_delay < min_pready_delay) begin
      `uvm_fatal(report_id,
                 $sformatf("max_pready_delay (%0d) is below min_pready_delay (%0d); the two bounds are inverted",
                           max_pready_delay, min_pready_delay))
    end
  endfunction

  // ---- values other components read --------------------------------------

  // The mask of the configured address width.
  function bit [31:0] get_address_mask();
    bit [31:0] mask;
    mask = 32'hffff_ffff;
    mask = mask >> (32 - address_bits);
    return mask;
  endfunction

  // True when the slave answers from a sequence rather than from memory.
  function bit answers_from_sequence();
    return (reactive_mode == 1'b1);
  endfunction

  // True when an error may be driven at all.
  function bit errors_permitted();
    return (error_injection_enable == 1'b1);
  endfunction

  // Prints the memory the slave built up during the run. Called at the end of
  // a test, because comparing two dumps by eye is often faster than reading a
  // mismatch report. The dump belongs to the driver that owns the memory, so
  // this function names the configuration and asks the driver to print.
  function void dump_memory();
    `uvm_info(report_id,
              "memory dump requested; the responding driver prints its contents",
              UVM_LOW)
  endfunction

  // ---- copying -----------------------------------------------------------

  virtual function void do_copy(uvm_object rhs);
    valakhilya_apb_uvm_vip_slave_configuration source;
    super.do_copy(rhs);
    if (!$cast(source, rhs)) begin
      return;
    end
    is_active              = source.is_active;
    apb_version            = source.apb_version;
    address_bits           = source.address_bits;
    min_pready_delay       = source.min_pready_delay;
    max_pready_delay       = source.max_pready_delay;
    error_injection_enable = source.error_injection_enable;
    reactive_mode          = source.reactive_mode;
    mem_init_value         = source.mem_init_value;
    use_strobes            = source.use_strobes;
    vif                    = source.vif;
    report_id              = source.report_id;
  endfunction

  // One line that says how this slave will answer.
  virtual function string convert2string();
    return $sformatf("version=%s address_bits=%0d delay=%0d..%0d reactive=%0b errors=%0b strobes=%0b init=0x%08h",
                     apb_version.name(), address_bits,
                     min_pready_delay, max_pready_delay,
                     reactive_mode, error_injection_enable,
                     use_strobes, mem_init_value);
  endfunction

endclass

`endif // VALAKHILYA_APB_UVM_VIP_SLAVE_CONFIGURATION_GUARD
