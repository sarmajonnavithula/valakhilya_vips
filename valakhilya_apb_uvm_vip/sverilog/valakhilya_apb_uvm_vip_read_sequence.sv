// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_apb_uvm_vip_read_sequence.sv
// Purpose : a sequence of reads, optionally against a stated expectation.
// Version : 3.0.1
`ifndef VALAKHILYA_APB_UVM_VIP_READ_SEQUENCE_GUARD
`define VALAKHILYA_APB_UVM_VIP_READ_SEQUENCE_GUARD

class valakhilya_apb_uvm_vip_read_sequence
    extends valakhilya_apb_uvm_vip_base_sequence;

  `uvm_object_utils(valakhilya_apb_uvm_vip_read_sequence)

  // A switch, so not rand: a randomizer overwrites the constructor default and
  // a read that was meant to compare nothing would compare at random (D-107).
  bit             expected_en;
  rand bit [31:0] expected_data;
  rand bit [31:0] fixed_addr;
  // Not rand, deliberately. A switch that says "use the fixed address instead
  // of the window" was declared rand with a constructor default of 0, and a
  // randomizer overwrites constructor defaults: a test that asked only for an
  // address window got the fixed-address path with a random 32-bit address
  // roughly half the time, drove outside the configured space, and was reported
  // as asking for something the bus cannot carry. A switch a test decides is
  // assigned, not randomized.
  bit             fixed_addr_en;
  int unsigned    num_mismatch;
  bit [31:0]      last_data;

  function new(string name = "read_sequence");
    super.new(name);
    expected_en  = 1'b0;
    expected_data = 0;
    fixed_addr   = 0;
    fixed_addr_en = 1'b0;
    num_mismatch = 0;
    last_data    = 0;
  endfunction : new

  virtual task body();
    repeat (num_transactions) begin
      bit [31:0] address;
      bit [31:0] data;
      if (fixed_addr_en) address = fixed_addr;
      else               address = word_aligned($urandom_range(addr_min, addr_max));
      do_read(address, data);
      last_data = data;
      if (expected_en && data !== expected_data) begin
        num_mismatch++;
        `uvm_error("READ_SEQ",
                   $sformatf("read at 0x%08h returned 0x%08h, expected 0x%08h",
                             address, data, expected_data))
      end
    end
  endtask : body

  virtual function bit [31:0] get_last_data();
    return last_data;
  endfunction : get_last_data

endclass : valakhilya_apb_uvm_vip_read_sequence

`endif // VALAKHILYA_APB_UVM_VIP_READ_SEQUENCE_GUARD
