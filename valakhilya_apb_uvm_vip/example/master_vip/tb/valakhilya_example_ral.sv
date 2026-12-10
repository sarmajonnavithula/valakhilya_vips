// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_example_ral.sv
// Purpose : a register model of the example design, in the form the VIP expects.
// Version : 3.0.1

// THE REGISTER MODEL OF THE DESIGN UNDER TEST
// =========================================================================
//
// A register model is written by the user, in the user's code, and this file
// is the worked example. Each register is a class derived from uvm_reg with
// the fields the design has; the block is a class derived from
// valakhilya_apb_uvm_vip_register_block_base that places those registers in
// its map.
//
// The VIP does not create registers for the user, and cannot: uvm_reg is a
// virtual class in the UVM library, so a register is always an object somebody
// derived. That is also the methodology - the model describes this design's
// registers, not a generic register the VIP happened to invent.
//
// The model covers the whole map the design answers, not two sample registers.
// A model that describes part of a design is worse than no model: it passes
// for the registers it happens to know and says nothing about the rest, and a
// reader has no way to tell the two apart. Every address the design decodes
// appears here, and the read-only value is computed from the address by the
// same expression the design uses.
//
//   0x000 - 0x7FF   512 read-write words, reset value zero
//   0x800 - 0x83F   64 read-only words, {8'hA5, 4'h0, address, 8'h5A}
//   0x840 - 0xFFF   unmapped: deliberately not modelled. A register model
//                   describes the registers a design has; the response to an
//                   address with no register is a bus-level fact and belongs
//                   to the scoreboard's address checks.
//
// The read-only words are not back-door writable, which is what "RO" means
// here: UVM_NO_PREDICT is not set, so a front-door write is still tracked and
// will disagree with the design, which ignores it. That disagreement is the
// intended result for a write to a read-only register.
//
// =========================================================================

`ifndef VALAKHILYA_EXAMPLE_RAL_GUARD
`define VALAKHILYA_EXAMPLE_RAL_GUARD

// One 32-bit register with one 32-bit field. The example design has a single
// 32-bit word at every address it decodes, so one field of 32 bits is the
// honest description of the storage - not a set of named bit fields the design
// does not have.
class valakhilya_example_register extends uvm_reg;

  `uvm_object_utils(valakhilya_example_register)

  uvm_reg_field  value;
  string         access;
  uvm_reg_data_t reset_value;

  function new(string name = "valakhilya_example_register");
    super.new(name, 32, UVM_NO_COVERAGE);
    access      = "RW";
    reset_value = '0;
  endfunction : new

  // Called after configure() and before the register is added to the map.
  virtual function void build();
    value = new("value");
    value.configure(this, 32, 0, access, 1'b0, reset_value, 1'b1, 1'b1, 1'b1);
  endfunction : build

endclass : valakhilya_example_register

// The block: the whole address map of the example design.
class valakhilya_example_ral_block extends valakhilya_apb_uvm_vip_register_block_base;

  `uvm_object_utils(valakhilya_example_ral_block)

  // The example design's map, restated here because this file describes that
  // design. A model of another design changes these three numbers and nothing
  // else about the shape of the class.
  localparam int unsigned RW_WORDS   = 512;
  localparam int unsigned RO_WORDS   = 64;
  localparam int unsigned RO_FIRST   = 12'h800;

  // The value the design returns for a read-only word. It is a function of the
  // address and of nothing else, so the model computes it rather than storing a
  // constant: a constant here would be a value the design never returns.
  static function uvm_reg_data_t read_only_value(uvm_reg_addr_t address);
    return {8'hA5, 4'h0, address[11:0], 8'h5A};
  endfunction : read_only_value

  function new(string name = "valakhilya_example_ral_block");
    super.new(name);
    base_addr = 32'h0000_0000;
  endfunction : new

  virtual function void build();
    super.build();              // creates default_map and calls build_regs()
    lock_model();
  endfunction : build

  virtual function void build_regs();
    valakhilya_example_register rg;
    uvm_reg_addr_t             offset;

    // The 512 read-write words, each cleared to zero at reset.
    for (int unsigned i = 0; i < RW_WORDS; i++) begin
      offset = i * 4;
      rg = new($sformatf("rw_%03h", offset));
      rg.access      = "RW";
      rg.reset_value = 32'h0000_0000;
      rg.configure(this, null, "");
      rg.build();
      add_reg(rg, offset, "RW");
    end

    // The 64 read-only words, each returning the value derived from its own
    // address. Their reset value is that same value, not a constant: a read of
    // one of them before any write has happened returns it.
    for (int unsigned i = 0; i < RO_WORDS; i++) begin
      offset = RO_FIRST + i * 4;
      rg = new($sformatf("ro_%03h", offset));
      rg.access      = "RO";
      rg.reset_value = read_only_value(offset);
      rg.configure(this, null, "");
      rg.build();
      add_reg(rg, offset, "RO");
    end
  endfunction : build_regs

endclass : valakhilya_example_ral_block

`endif // VALAKHILYA_EXAMPLE_RAL_GUARD
