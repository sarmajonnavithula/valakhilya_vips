// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_apb_uvm_vip_register_adapter.sv
// Purpose : turns a register operation into a master transfer and back.
// Version : 3.0.1

// The adapter is the only place where the register layer meets the bus. A
// register read becomes a read transfer carrying no data, a register write
// becomes a write transfer whose strobes come from the byte enables when the
// operation supplies them. The response travels back through bus2reg, so a
// register test fails on a status the bus actually returned rather than on an
// assumption about it.
`ifndef VALAKHILYA_APB_UVM_VIP_REGISTER_ADAPTER_GUARD
`define VALAKHILYA_APB_UVM_VIP_REGISTER_ADAPTER_GUARD

class valakhilya_apb_uvm_vip_register_adapter extends uvm_reg_adapter;

  `uvm_object_utils(valakhilya_apb_uvm_vip_register_adapter)

  string version_note;

  function new(string name = "register_adapter");
    super.new(name);
    supports_byte_enable = 1'b1;
    provides_responses   = 1'b1;
    version_note         = "valakhilya apb";
  endfunction : new

  virtual function uvm_sequence_item reg2bus(const ref uvm_reg_bus_op rw);
    valakhilya_apb_uvm_vip_master_transaction transfer;
    transfer = valakhilya_apb_uvm_vip_master_transaction::type_id::create("transfer");
    transfer.address = rw.addr[31:0];
    transfer.data    = rw.data[31:0];
    transfer.write   = (rw.kind == UVM_WRITE);
    transfer.dir     = transfer.write ? APB_WRITE : APB_READ;
    if (supports_byte_enable && rw.byte_en != 0) transfer.strb = rw.byte_en[3:0];
    else                                        transfer.strb = 4'hf;
    transfer.prot    = 3'b000;
    // The register layer waits for this item to come back: uvm_reg_map starts
    // it and then calls get_response. The driver returns the item when this is
    // set, and only then.
    transfer.response_required = 1'b1;
    return transfer;
  endfunction : reg2bus

  virtual function void bus2reg(uvm_sequence_item bus_item, ref uvm_reg_bus_op rw);
    valakhilya_apb_uvm_vip_master_transaction transfer;
    if (!$cast(transfer, bus_item)) begin
      `uvm_fatal("REG_ADAPTER",
                 "bus2reg was handed an item that is not a master transfer")
      return;
    end
    rw.kind   = transfer.write ? UVM_WRITE : UVM_READ;
    rw.addr   = transfer.address;
    rw.data   = transfer.data;
    rw.byte_en = transfer.strb;
    rw.status = (transfer.resp == APB_OKAY) ? UVM_IS_OK : UVM_NOT_OK;
  endfunction : bus2reg

endclass : valakhilya_apb_uvm_vip_register_adapter

`endif // VALAKHILYA_APB_UVM_VIP_REGISTER_ADAPTER_GUARD
