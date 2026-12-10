// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_apb_uvm_vip_coverage.sv
// Purpose : the covergroups shared by the master and slave subscribers.
// Version : 3.0.1

// The shared subscriber holds what both sides of the bus have in common: the
// region of the address space a transfer touched, the number of wait states it
// cost, and the protocol version it used. Everything that describes one side
// only lives in that side's subscriber, so a change to the master covergroups
// cannot disturb the slave figures and the reverse.
//
// A subscriber samples from the analysis port of its monitor. It never sees a
// transfer the monitors did not publish, so the coverage figures and the
// scoreboard always describe the same traffic. Sampling is switched off by
// coverage_enabled, which is copied from the configuration at build: a run
// with coverage disabled does no work in the sample path at all.
`ifndef VALAKHILYA_APB_UVM_VIP_COVERAGE_GUARD
`define VALAKHILYA_APB_UVM_VIP_COVERAGE_GUARD

class valakhilya_apb_uvm_vip_coverage extends uvm_component;

  `uvm_component_utils(valakhilya_apb_uvm_vip_coverage) // factory registration

  valakhilya_apb_uvm_vip_master_configuration master_configuration;
  valakhilya_apb_uvm_vip_slave_configuration  slave_configuration;
  bit         coverage_enabled;
  int unsigned num_samples;

  bit [31:0] sampled_address;
  bit        sampled_write;
  int unsigned sampled_wait_cycles;
  valakhilya_apb_uvm_vip_apb_version sampled_version;
  bit        sampled_mapped;

  covergroup VALAKHILYA_APB_UVM_VIP_COVERGROUP_ADDRESS_REGION;
    option.per_instance = 1;
    option.name = "VALAKHILYA_APB_UVM_VIP_COVERGROUP_ADDRESS_REGION";
    cp_region : coverpoint sampled_mapped {
      bins unmapped = {1'b0};
      bins mapped   = {1'b1};
    }
    cp_direction : coverpoint sampled_write {
      bins read  = {1'b0};
      bins write = {1'b1};
    }
    cross_region_direction : cross cp_region, cp_direction;
  endgroup

  covergroup VALAKHILYA_APB_UVM_VIP_COVERGROUP_WAIT_STATE;
    option.per_instance = 1;
    option.name = "VALAKHILYA_APB_UVM_VIP_COVERGROUP_WAIT_STATE";
    cp_wait : coverpoint sampled_wait_cycles {
      bins none     = {0};
      bins few      = {[1:3]};
      bins moderate = {[4:15]};
      bins many     = {[16:$]};
    }
  endgroup

  covergroup VALAKHILYA_APB_UVM_VIP_COVERGROUP_PROTOCOL_VERSION;
    option.per_instance = 1;
    option.name = "VALAKHILYA_APB_UVM_VIP_COVERGROUP_PROTOCOL_VERSION";
    cp_version : coverpoint sampled_version {
      bins apb3 = {APB3};
      bins apb4 = {APB4};
    }
  endgroup

  function new(string name, uvm_component parent);
    super.new(name, parent);
    master_configuration = null;
    slave_configuration  = null;
    coverage_enabled     = 1'b1;
    num_samples          = 0;
    sampled_address      = 0;
    sampled_write        = 1'b0;
    sampled_wait_cycles  = 0;
    sampled_version      = APB4;
    sampled_mapped       = 1'b0;
    VALAKHILYA_APB_UVM_VIP_COVERGROUP_ADDRESS_REGION  = new();
    VALAKHILYA_APB_UVM_VIP_COVERGROUP_WAIT_STATE      = new();
    VALAKHILYA_APB_UVM_VIP_COVERGROUP_PROTOCOL_VERSION = new();
  endfunction : new

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (uvm_config_db #(valakhilya_apb_uvm_vip_master_configuration)::get(
            this, "", "master_configuration", master_configuration)) begin
      coverage_enabled = master_configuration.coverage_enable;
    end
    else if (uvm_config_db #(valakhilya_apb_uvm_vip_slave_configuration)::get(
                 this, "", "slave_configuration", slave_configuration)) begin
      coverage_enabled = 1'b1;
    end
  endfunction : build_phase

  virtual function void sample_common(bit [31:0] address, bit write,
                                      int unsigned wait_cycles,
                                      valakhilya_apb_uvm_vip_apb_version version);
    if (!coverage_enabled) return;
    sampled_address     = address;
    sampled_write       = write;
    sampled_wait_cycles = wait_cycles;
    sampled_version     = version;
    sampled_mapped      = address_is_mapped(address);
    num_samples++;
    VALAKHILYA_APB_UVM_VIP_COVERGROUP_ADDRESS_REGION.sample();
    VALAKHILYA_APB_UVM_VIP_COVERGROUP_WAIT_STATE.sample();
    VALAKHILYA_APB_UVM_VIP_COVERGROUP_PROTOCOL_VERSION.sample();
  endfunction : sample_common

  // The region of an address is decided by the register model when one is
  // present. Without a model every address is reported as unmapped rather than
  // guessed at, so the covergroup never claims a map the run did not have.
  virtual function bit address_is_mapped(bit [31:0] address);
    uvm_reg regs[$];
    uvm_reg_block ral;
    if (!uvm_config_db #(uvm_reg_block)::get(this, "", "ral", ral)) return 1'b0;
    if (ral == null) return 1'b0;
    ral.get_registers(regs);
    foreach (regs[i]) begin
      if (32'(regs[i].get_offset()) == address) return 1'b1;
    end
    return 1'b0;
  endfunction : address_is_mapped

  // Mean of the three shared covergroups. A subscriber that adds covergroups
  // overrides this and includes them; the base answer covers the shared ones.
  virtual function real get_coverage();
    real sum;
    sum = 0.0;
    sum += VALAKHILYA_APB_UVM_VIP_COVERGROUP_ADDRESS_REGION.get_coverage();
    sum += VALAKHILYA_APB_UVM_VIP_COVERGROUP_WAIT_STATE.get_coverage();
    sum += VALAKHILYA_APB_UVM_VIP_COVERGROUP_PROTOCOL_VERSION.get_coverage();
    return sum / 3.0;
  endfunction : get_coverage

  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    `uvm_info("COVERAGE",
              $sformatf("%s address region %0.2f%%, wait state %0.2f%%, protocol version %0.2f%%",
                        get_full_name(),
                        VALAKHILYA_APB_UVM_VIP_COVERGROUP_ADDRESS_REGION.get_coverage(),
                        VALAKHILYA_APB_UVM_VIP_COVERGROUP_WAIT_STATE.get_coverage(),
                        VALAKHILYA_APB_UVM_VIP_COVERGROUP_PROTOCOL_VERSION.get_coverage()),
              UVM_LOW)
  endfunction : report_phase

endclass : valakhilya_apb_uvm_vip_coverage

`endif // VALAKHILYA_APB_UVM_VIP_COVERAGE_GUARD
