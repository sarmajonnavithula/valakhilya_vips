// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_apb_uvm_vip_register_block_base.sv
// Purpose : a register block with a map, to be extended by a user model.
// Version : 3.0.1

// A user model extends this class, overrides build_regs() and adds its
// registers with add_reg(). The register itself is a class the user derives
// from uvm_reg: uvm_reg is a virtual class in the UVM library, so a block
// cannot create one, and a register model is a user object by the
// methodology rather than something a VIP invents. Every other part of the
// register layer then works
// from the map: the adapter turns a register operation into a bus transfer, the
// predictor keeps the mirror in step, and the scoreboard seeds register space
// from the reset values the model reports.
//
// No HDL path is created or required. This is the class that makes a
// front-door-only register model sufficient, and it is why the environment
// reports a model without paths as information rather than as a fault.
`ifndef VALAKHILYA_APB_UVM_VIP_REGISTER_BLOCK_BASE_GUARD
`define VALAKHILYA_APB_UVM_VIP_REGISTER_BLOCK_BASE_GUARD

class valakhilya_apb_uvm_vip_register_block_base extends uvm_reg_block;

  `uvm_object_utils(valakhilya_apb_uvm_vip_register_block_base)

  int unsigned  address_bits;
  bit           check_on_read;
  uvm_reg_addr_t base_addr;
  uvm_reg_addr_t covered_lo;
  uvm_reg_addr_t covered_hi;
  int unsigned  num_regs;
  bit           have_window;

  function new(string name = "register_block_base");
    super.new(name, 0);
    address_bits  = 32;
    check_on_read = 1'b1;
    base_addr     = 0;
    covered_lo    = 0;
    covered_hi    = 0;
    num_regs      = 0;
    have_window   = 1'b0;
  endfunction : new

  // build() creates the map and calls build_regs(), which the user model
  // overrides. The map is byte addressed, which is what the APB adapter
  // assumes when it converts an offset into an address.
  virtual function void build();
    default_map = create_map("default_map", base_addr, 4, UVM_LITTLE_ENDIAN, 1);
    build_regs();
  endfunction : build

  virtual function void build_regs();
    // Empty: a user model adds its registers here.
  endfunction : build_regs

  // Adds a register the user model created, with the fields the user put in
  // it, to the default map. The register's constructor and its fields are the
  // user's business: this block places it and records the window it covers.
  virtual function void add_reg(uvm_reg rg,
                                uvm_reg_addr_t offset,
                                string access);
    uvm_reg_addr_t address;
    int unsigned   width;
    if (rg == null) begin
      `uvm_error("REG_BLOCK",
                 "add_reg() was called with a null register handle; nothing was added to the map")
      return;
    end
    default_map.add_reg(rg, offset, access);
    num_regs++;
    width   = rg.get_n_bits();
    address = base_addr + offset;
    if (!have_window) begin
      covered_lo  = address;
      covered_hi  = address + (width / 8) - 1;
      have_window = 1'b1;
    end
    else begin
      if (address < covered_lo) covered_lo = address;
      if (address + (width / 8) - 1 > covered_hi) covered_hi = address + (width / 8) - 1;
    end
  endfunction : add_reg

  virtual function bit is_mapped_address(uvm_reg_addr_t address);
    uvm_reg regs[$];
    uvm_reg_addr_t offset;
    if (default_map == null) return 1'b0;
    default_map.get_registers(regs);
    foreach (regs[i]) begin
      offset = regs[i].get_offset();
      if (address >= base_addr + offset &&
          address < base_addr + offset + (regs[i].get_n_bits() / 8)) begin
        return 1'b1;
      end
    end
    return 1'b0;
  endfunction : is_mapped_address

  virtual function void dump_mirror();
    uvm_reg regs[$];
    default_map.get_registers(regs);
    foreach (regs[i]) begin
      `uvm_info("REG_BLOCK",
                $sformatf("offset 0x%0h mirror 0x%0h",
                          regs[i].get_offset(), regs[i].get_reset()),
                UVM_LOW)
    end
  endfunction : dump_mirror

endclass : valakhilya_apb_uvm_vip_register_block_base

`endif // VALAKHILYA_APB_UVM_VIP_REGISTER_BLOCK_BASE_GUARD
