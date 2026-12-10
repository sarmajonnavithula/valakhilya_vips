// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_apb_uvm_vip_slave_coverage.sv
// Purpose : the covergroups of the answering side of the bus.
// Version : 3.0.1
`ifndef VALAKHILYA_APB_UVM_VIP_SLAVE_COVERAGE_GUARD
`define VALAKHILYA_APB_UVM_VIP_SLAVE_COVERAGE_GUARD

class valakhilya_apb_uvm_vip_slave_coverage extends valakhilya_apb_uvm_vip_coverage;

  `uvm_component_utils(valakhilya_apb_uvm_vip_slave_coverage)

  uvm_analysis_imp #(valakhilya_apb_uvm_vip_slave_transaction,
                     valakhilya_apb_uvm_vip_slave_coverage) analysis_import;

  int unsigned num_reactive_samples;
  bit          error_sampled;

  bit          sampled_error;
  int unsigned sampled_delay;
  bit          sampled_reactive;

  covergroup VALAKHILYA_APB_UVM_VIP_COVERGROUP_RESPONSE;
    option.per_instance = 1;
    option.name = "VALAKHILYA_APB_UVM_VIP_COVERGROUP_RESPONSE";
    cp_response : coverpoint sampled_error {
      bins okay   = {1'b0};
      bins slverr = {1'b1};
    }
    cp_direction : coverpoint sampled_write {
      bins read  = {1'b0};
      bins write = {1'b1};
    }
    cross_response_direction : cross cp_response, cp_direction;
  endgroup

  covergroup VALAKHILYA_APB_UVM_VIP_COVERGROUP_DELAY;
    option.per_instance = 1;
    option.name = "VALAKHILYA_APB_UVM_VIP_COVERGROUP_DELAY";
    cp_delay : coverpoint sampled_delay {
      bins none     = {0};
      bins few      = {[1:3]};
      bins moderate = {[4:15]};
      bins many     = {[16:$]};
    }
    cp_response : coverpoint sampled_error {
      bins okay   = {1'b0};
      bins slverr = {1'b1};
    }
    cross_delay_response : cross cp_delay, cp_response;
  endgroup

  covergroup VALAKHILYA_APB_UVM_VIP_COVERGROUP_SLAVE_MODE;
    option.per_instance = 1;
    option.name = "VALAKHILYA_APB_UVM_VIP_COVERGROUP_SLAVE_MODE";
    cp_mode : coverpoint sampled_reactive {
      bins autonomous = {1'b0};
      bins reactive   = {1'b1};
    }
  endgroup

  covergroup VALAKHILYA_APB_UVM_VIP_COVERGROUP_ERROR;
    option.per_instance = 1;
    option.name = "VALAKHILYA_APB_UVM_VIP_COVERGROUP_ERROR";
    cp_error : coverpoint sampled_error {
      bins no_error = {1'b0};
      bins error    = {1'b1};
    }
    cp_region : coverpoint sampled_mapped {
      bins unmapped = {1'b0};
      bins mapped   = {1'b1};
    }
    cross_error_region : cross cp_error, cp_region;
  endgroup

  function new(string name, uvm_component parent);
    super.new(name, parent);
    num_reactive_samples = 0;
    error_sampled        = 1'b0;
    sampled_error        = 1'b0;
    sampled_delay        = 0;
    sampled_reactive     = 1'b0;
    VALAKHILYA_APB_UVM_VIP_COVERGROUP_RESPONSE    = new();
    VALAKHILYA_APB_UVM_VIP_COVERGROUP_DELAY       = new();
    VALAKHILYA_APB_UVM_VIP_COVERGROUP_SLAVE_MODE  = new();
    VALAKHILYA_APB_UVM_VIP_COVERGROUP_ERROR       = new();
  endfunction : new

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    analysis_import = new("analysis_import", this);
  endfunction : build_phase

  virtual function void write(valakhilya_apb_uvm_vip_slave_transaction transaction);
    if (transaction == null) return;
    if (!coverage_enabled) return;
    sampled_write    = transaction.write;
    sampled_error    = (transaction.resp == APB_SLVERR);
    sampled_delay    = transaction.wait_cycles;
    sampled_reactive = (slave_configuration != null) ? slave_configuration.reactive_mode : 1'b0;
    sampled_mapped   = address_is_mapped(transaction.address);
    sampled_version  = transaction.version;
    if (sampled_error) error_sampled = 1'b1;
    if (sampled_reactive) num_reactive_samples++;

    VALAKHILYA_APB_UVM_VIP_COVERGROUP_RESPONSE.sample();
    VALAKHILYA_APB_UVM_VIP_COVERGROUP_DELAY.sample();
    VALAKHILYA_APB_UVM_VIP_COVERGROUP_SLAVE_MODE.sample();
    VALAKHILYA_APB_UVM_VIP_COVERGROUP_ERROR.sample();
    sample_common(transaction.address, transaction.write,
                  transaction.wait_cycles, transaction.version);
  endfunction : write

  virtual function bit error_was_injected();
    return error_sampled;
  endfunction : error_was_injected

  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    `uvm_info("SLAVE_COV",
              $sformatf("%s response %0.2f%%, delay %0.2f%%, mode %0.2f%%, error %0.2f%%, samples %0d, reactive samples %0d, errors %0d",
                        get_full_name(),
                        VALAKHILYA_APB_UVM_VIP_COVERGROUP_RESPONSE.get_coverage(),
                        VALAKHILYA_APB_UVM_VIP_COVERGROUP_DELAY.get_coverage(),
                        VALAKHILYA_APB_UVM_VIP_COVERGROUP_SLAVE_MODE.get_coverage(),
                        VALAKHILYA_APB_UVM_VIP_COVERGROUP_ERROR.get_coverage(),
                        num_samples, num_reactive_samples, error_sampled),
              UVM_LOW)
  endfunction : report_phase

endclass : valakhilya_apb_uvm_vip_slave_coverage

`endif // VALAKHILYA_APB_UVM_VIP_SLAVE_COVERAGE_GUARD
