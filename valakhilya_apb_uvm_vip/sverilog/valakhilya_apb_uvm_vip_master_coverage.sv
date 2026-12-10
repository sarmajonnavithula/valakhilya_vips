// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_apb_uvm_vip_master_coverage.sv
// Purpose : the covergroups of the requesting side of the bus.
// Version : 3.0.1
`ifndef VALAKHILYA_APB_UVM_VIP_MASTER_COVERAGE_GUARD
`define VALAKHILYA_APB_UVM_VIP_MASTER_COVERAGE_GUARD

class valakhilya_apb_uvm_vip_master_coverage extends valakhilya_apb_uvm_vip_coverage;

  `uvm_component_utils(valakhilya_apb_uvm_vip_master_coverage)

  uvm_analysis_imp #(valakhilya_apb_uvm_vip_master_transaction,
                     valakhilya_apb_uvm_vip_master_coverage) analysis_import;

  int unsigned num_error_samples;

  bit [3:0] sampled_strb;
  bit [1:0] sampled_alignment;
  bit [2:0] sampled_prot;
  bit [31:0] sampled_data;
  bit        sampled_data_class;
  bit        sampled_rewrite;

  covergroup VALAKHILYA_APB_UVM_VIP_COVERGROUP_DIRECTION;
    option.per_instance = 1;
    option.name = "VALAKHILYA_APB_UVM_VIP_COVERGROUP_DIRECTION";
    cp_direction : coverpoint sampled_write {
      bins read  = {1'b0};
      bins write = {1'b1};
    }
    cp_region : coverpoint sampled_mapped {
      bins unmapped = {1'b0};
      bins mapped   = {1'b1};
    }
    cross_direction_region : cross cp_direction, cp_region;
  endgroup

  covergroup VALAKHILYA_APB_UVM_VIP_COVERGROUP_BYTE_STROBE;
    option.per_instance = 1;
    option.name = "VALAKHILYA_APB_UVM_VIP_COVERGROUP_BYTE_STROBE";
    cp_strb : coverpoint sampled_strb {
      bins each[16] = {[0:15]};
    }
    cp_lane : coverpoint sampled_address[1:0] {
      bins lane[4] = {[0:3]};
    }
    cross_strb_lane : cross cp_strb, cp_lane;
  endgroup

  covergroup VALAKHILYA_APB_UVM_VIP_COVERGROUP_ADDRESS_ALIGNMENT;
    option.per_instance = 1;
    option.name = "VALAKHILYA_APB_UVM_VIP_COVERGROUP_ADDRESS_ALIGNMENT";
    cp_alignment : coverpoint sampled_address[1:0] {
      bins aligned_word = {2'b00};
      bins half_word    = {2'b10};
      bins byte_lane    = {2'b01, 2'b11};
    }
  endgroup

  covergroup VALAKHILYA_APB_UVM_VIP_COVERGROUP_PROTECTION;
    option.per_instance = 1;
    option.name = "VALAKHILYA_APB_UVM_VIP_COVERGROUP_PROTECTION";
    cp_prot : coverpoint sampled_prot {
      bins each[8] = {[0:7]};
    }
  endgroup

  covergroup VALAKHILYA_APB_UVM_VIP_COVERGROUP_DATA_VALUE;
    option.per_instance = 1;
    option.name = "VALAKHILYA_APB_UVM_VIP_COVERGROUP_DATA_VALUE";
    cp_data : coverpoint sampled_data {
      bins zeros       = {32'h0000_0000};
      bins ones        = {32'hffff_ffff};
      bins alternating = {32'h5555_5555, 32'haaaa_aaaa};
      bins walking     = {32'h0000_0001, 32'h0000_0002, 32'h0000_0004, 32'h0000_0008,
                          32'h0000_0010, 32'h0000_0020, 32'h0000_0040, 32'h0000_0080,
                          32'h0000_0100, 32'h0000_0200, 32'h0000_0400, 32'h0000_0800,
                          32'h0000_1000, 32'h0000_2000, 32'h0000_4000, 32'h0000_8000,
                          32'h0001_0000, 32'h0002_0000, 32'h0004_0000, 32'h0008_0000,
                          32'h0010_0000, 32'h0020_0000, 32'h0040_0000, 32'h0080_0000,
                          32'h0100_0000, 32'h0200_0000, 32'h0400_0000, 32'h0800_0000,
                          32'h1000_0000, 32'h2000_0000, 32'h4000_0000, 32'h8000_0000};
      bins other       = default;
    }
  endgroup

  covergroup VALAKHILYA_APB_UVM_VIP_COVERGROUP_SAME_ADDRESS;
    option.per_instance = 1;
    option.name = "VALAKHILYA_APB_UVM_VIP_COVERGROUP_SAME_ADDRESS";
    cp_rewrite : coverpoint sampled_rewrite {
      bins first_touch = {1'b0};
      bins written_before = {1'b1};
    }
  endgroup

  bit [31:0] written_addresses[$];

  function new(string name, uvm_component parent);
    super.new(name, parent);
    num_error_samples = 0;
    sampled_strb      = 4'hf;
    sampled_alignment = 2'b00;
    sampled_prot      = 3'b000;
    sampled_data      = 0;
    sampled_rewrite   = 1'b0;
    VALAKHILYA_APB_UVM_VIP_COVERGROUP_DIRECTION        = new();
    VALAKHILYA_APB_UVM_VIP_COVERGROUP_BYTE_STROBE      = new();
    VALAKHILYA_APB_UVM_VIP_COVERGROUP_ADDRESS_ALIGNMENT = new();
    VALAKHILYA_APB_UVM_VIP_COVERGROUP_PROTECTION       = new();
    VALAKHILYA_APB_UVM_VIP_COVERGROUP_DATA_VALUE       = new();
    VALAKHILYA_APB_UVM_VIP_COVERGROUP_SAME_ADDRESS     = new();
  endfunction : new

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    analysis_import = new("analysis_import", this);
  endfunction : build_phase

  virtual function void write(valakhilya_apb_uvm_vip_master_transaction transaction);
    if (transaction == null) return;
    if (!coverage_enabled) return;
    sampled_strb       = transaction.strb;
    sampled_address    = transaction.address;
    sampled_prot       = transaction.prot;
    sampled_data       = transaction.data;
    sampled_write      = transaction.write;
    sampled_mapped     = address_is_mapped(transaction.address);
    sampled_rewrite    = 1'b0;
    sampled_version    = transaction.version;
    foreach (written_addresses[i]) begin
      if (written_addresses[i] == transaction.address) sampled_rewrite = 1'b1;
    end
    if (transaction.write && !sampled_rewrite) written_addresses.push_back(transaction.address);
    if (transaction.resp == APB_SLVERR) num_error_samples++;

    VALAKHILYA_APB_UVM_VIP_COVERGROUP_DIRECTION.sample();
    VALAKHILYA_APB_UVM_VIP_COVERGROUP_BYTE_STROBE.sample();
    VALAKHILYA_APB_UVM_VIP_COVERGROUP_ADDRESS_ALIGNMENT.sample();
    if (sampled_version == APB4) VALAKHILYA_APB_UVM_VIP_COVERGROUP_PROTECTION.sample();
    VALAKHILYA_APB_UVM_VIP_COVERGROUP_DATA_VALUE.sample();
    VALAKHILYA_APB_UVM_VIP_COVERGROUP_SAME_ADDRESS.sample();
    sample_common(transaction.address, transaction.write,
                  transaction.wait_cycles, transaction.version);
  endfunction : write

  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    `uvm_info("MASTER_COV",
              $sformatf("%s direction %0.2f%%, byte strobe %0.2f%%, alignment %0.2f%%, protection %0.2f%%, data value %0.2f%%, same address %0.2f%%, samples %0d, error samples %0d",
                        get_full_name(),
                        VALAKHILYA_APB_UVM_VIP_COVERGROUP_DIRECTION.get_coverage(),
                        VALAKHILYA_APB_UVM_VIP_COVERGROUP_BYTE_STROBE.get_coverage(),
                        VALAKHILYA_APB_UVM_VIP_COVERGROUP_ADDRESS_ALIGNMENT.get_coverage(),
                        VALAKHILYA_APB_UVM_VIP_COVERGROUP_PROTECTION.get_coverage(),
                        VALAKHILYA_APB_UVM_VIP_COVERGROUP_DATA_VALUE.get_coverage(),
                        VALAKHILYA_APB_UVM_VIP_COVERGROUP_SAME_ADDRESS.get_coverage(),
                        num_samples, num_error_samples),
              UVM_LOW)
  endfunction : report_phase

endclass : valakhilya_apb_uvm_vip_master_coverage

`endif // VALAKHILYA_APB_UVM_VIP_MASTER_COVERAGE_GUARD
