// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_apb_uvm_vip_write_sequence.sv
// Purpose : a sequence of writes, optionally to one address with one value.
// Version : 3.0.1
`ifndef VALAKHILYA_APB_UVM_VIP_WRITE_SEQUENCE_GUARD
`define VALAKHILYA_APB_UVM_VIP_WRITE_SEQUENCE_GUARD

class valakhilya_apb_uvm_vip_write_sequence
    extends valakhilya_apb_uvm_vip_base_sequence;

  `uvm_object_utils(valakhilya_apb_uvm_vip_write_sequence)

  rand bit [31:0] fixed_addr;
  // Not rand, deliberately. A switch that says "use the fixed address instead
  // of the window" was declared rand with a constructor default of 0, and a
  // randomizer overwrites constructor defaults: a test that asked only for an
  // address window got the fixed-address path with a random 32-bit address
  // roughly half the time, drove outside the configured space, and was reported
  // as asking for something the bus cannot carry. A switch a test decides is
  // assigned, not randomized.
  bit             fixed_addr_en;
  rand bit [31:0] fixed_data;
  bit             fixed_data_en;

  function new(string name = "write_sequence");
    super.new(name);
    fixed_addr    = 0;
    fixed_addr_en = 1'b0;
    fixed_data    = 0;
    fixed_data_en = 1'b0;
  endfunction : new

  virtual task body();
    repeat (num_transactions) begin
      bit [31:0] address;
      bit [31:0] data;
      if (fixed_addr_en) address = fixed_addr;
      else               address = word_aligned($urandom_range(addr_min, addr_max));
      if (fixed_data_en) data = fixed_data;
      else               data = $urandom();
      do_write(address, data);
      track_data(address, data, 4'hf);
    end
  endtask : body

  // The shadow copy records what this sequence wrote. It is declared before
  // the function that fills it, because SystemVerilog reads a class body in
  // order: a property named by a method that precedes the declaration is an
  // undeclared name at that point, not a forward reference. A derived sequence or a
  // later read can then compare against a value the sequence itself chose,
  // instead of against the scoreboard, which is checking the design.
  bit [31:0] shadow[bit [31:0]];
  bit [3:0]  shadow_strb[bit [31:0]];

  virtual function void track_data(bit [31:0] address, bit [31:0] data, bit [3:0] strb);
    shadow[address] = data;
    shadow_strb[address] = strb;
  endfunction : track_data

endclass : valakhilya_apb_uvm_vip_write_sequence

`endif // VALAKHILYA_APB_UVM_VIP_WRITE_SEQUENCE_GUARD
