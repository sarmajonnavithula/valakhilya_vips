// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_apb_uvm_vip_base_sequence.sv
// Purpose : the traffic sequences share: window, item construction, helpers.
// Version : 3.0.1

// A derived sequence fills in body() and calls build_item, do_write and do_read
// rather than constructing items by hand, so every sequence in a test draws its
// addresses from the same window and sets the same fields. The window is
// clamped by the address mask of the agent configuration in pre_body, which
// means a sequence cannot ask for an address the bus cannot carry, whatever the
// test has set addr_min and addr_max to.
`ifndef VALAKHILYA_APB_UVM_VIP_BASE_SEQUENCE_GUARD
`define VALAKHILYA_APB_UVM_VIP_BASE_SEQUENCE_GUARD

class valakhilya_apb_uvm_vip_base_sequence
    extends uvm_sequence #(valakhilya_apb_uvm_vip_master_transaction);

  `uvm_object_utils(valakhilya_apb_uvm_vip_base_sequence)

  rand int unsigned num_transactions;
  rand bit [31:0]   addr_min;
  rand bit [31:0]   addr_max;
  bit [31:0]        address_mask;
  int unsigned      max_waits;

  `uvm_declare_p_sequencer(valakhilya_apb_uvm_vip_master_sequencer)

  constraint c_num_transactions { num_transactions inside {[1:1000]}; }
  constraint c_addr_window      { addr_min <= addr_max; }

  function new(string name = "base_sequence");
    super.new(name);
    num_transactions = 10;
    addr_min         = 0;
    addr_max         = 32'hffff_ffff;
    address_mask     = 32'hffff_ffff;
    max_waits        = 16;
  endfunction : new

  virtual task pre_body();
    super.pre_body();
    address_mask = 32'hffff_ffff;
    if (p_sequencer != null && p_sequencer.configuration != null) begin
      address_mask = p_sequencer.configuration.get_address_mask();
      if (addr_max > address_mask) addr_max = address_mask;
      if (addr_min > address_mask) addr_min = address_mask;
    end
    // The data width is fixed at 32 bits, so the low two address bits are not
    // part of a word address and the VIP asserts word alignment on psel. A
    // window that names a byte address therefore names its word: without this
    // a sequence draws unaligned addresses from a window such as 0x600-0x6F0,
    // the slave answers them with pslverr, and every read back of a word that
    // was refused is reported as a scoreboard mismatch. The window is aligned
    // here, once, rather than at each draw, so that addr_min and addr_max keep
    // meaning what the test wrote.
    addr_min = word_aligned(addr_min);
    addr_max = word_aligned(addr_max);
  endtask : pre_body

  // The address of the word that holds this byte address. Every address a
  // sequence puts on the bus goes through here: a 32-bit bus has no byte
  // address of its own.
  virtual function bit [31:0] word_aligned(bit [31:0] address);
    return address & ~32'h0000_0003;
  endfunction : word_aligned

  virtual task body();
    // Empty: a derived sequence decides the traffic.
  endtask : body

  // What the last completed transfer did, kept so that a test can ask whether
  // the step it just ran actually happened before it builds the next step on
  // the result. Without it a failed write is indistinguishable from a failed
  // read, and the report blames whichever one the test happens to check.
  bit                                          have_last = 1'b0;
  bit [31:0]                                   last_addr = '0;
  bit [31:0]                                   last_data = '0;
  bit [3:0]                                    last_strb = '0;
  bit                                          last_write = 1'b0;
  valakhilya_apb_uvm_vip_transfer_response      last_resp = APB_OKAY;

  // The item is returned, not filled in through a formal. A formal with no
  // direction is a copy, so assigning a new object to it leaves the caller's
  // handle null; declaring the formal output fixes that in the language, but it
  // makes the caller pass a handle the function overwrites. Returning the item
  // says the same thing with nothing to get wrong.
  virtual function valakhilya_apb_uvm_vip_master_transaction build_item(bit [31:0] address,
                                                                      bit [31:0] data,
                                                                      bit        write,
                                                                      bit [3:0]  strb = 4'hf);
    valakhilya_apb_uvm_vip_master_transaction transfer;
    transfer = valakhilya_apb_uvm_vip_master_transaction::type_id::create("transfer");
    // The fields are assigned, not constrained through an inline constraint
    // block. XSim 2022.2 accepts `randomize() with { ... }` whose constraint
    // expressions name a `local::` scope and then ignores the block: the call
    // returns success and the item keeps every constructor default, so a
    // sequence that asked for a write of 0xCAFEF00D to 0x40 put a write of zero
    // to zero on the bus and the log blamed the design. A randomiser that
    // silently does nothing is worse than none, so nothing here depends on one.
    // The values a sequence asks for are the values the bus carries.
    transfer.address = address;
    transfer.data    = data;
    transfer.write   = (write == 1'b1);
    transfer.strb    = strb;
    transfer.dir     = (write == 1'b1) ? APB_WRITE : APB_READ;
    check_request(transfer);
    return transfer;
  endfunction : build_item

  // The rules a sequence could previously ask the randomiser to keep are
  // checked here instead, after the item carries the values the bus will see.
  // A constraint a sequence can ignore is a promise the item does not keep;
  // this is the same promise, made where it can be reported. The address is not
  // masked silently: a test that aims at an address outside the configured
  // space is making a statement about the bus, and a mask would quietly move it
  // to one that is inside.
  virtual function void check_request(valakhilya_apb_uvm_vip_master_transaction transfer);
    if ((transfer.address & ~address_mask) != 0) begin
      // The driver masks the pin with the same mask, so the bus carries a
      // different address from the one the sequence asked for. Saying so is the
      // point of this check; saying the transfer goes out unchanged would be
      // false, and a false message costs a delivery.
      `uvm_error("BASE_SEQ",
                 $sformatf("the sequence asked for address 0x%08h, outside the configured space (mask 0x%08h); the bus will carry 0x%08h",
                           transfer.address, address_mask, transfer.address & address_mask))
    end
    if (transfer.write == 1'b1 && transfer.strb == 4'b0000) begin
      // Only a write is checked. An APB read carries no meaningful strobe and
      // the driver does not drive one, so a read with a zero strobe is not a
      // request the bus cannot carry.
      `uvm_error("BASE_SEQ",
                 $sformatf("the sequence asked for a write at 0x%08h with an empty strobe; a write must select at least one byte lane",
                           transfer.address))
    end
    // There is deliberately no rule that the strobe must select the byte the
    // address names. pstrb selects byte lanes within the addressed word, and a
    // write of any non-empty set of lanes to a word address is a legal APB4
    // transfer: the strobe test writes lane 1 of a word whose address is word
    // aligned. A check that demanded lane 0 here rejected that transaction and
    // reported the test as asking for something illegal.
  endfunction : check_request

  // A write of a whole word. The strobe is four ones because the caller is
  // storing a 32-bit value, and a partial strobe would store only part of it
  // while the sequence recorded the whole of it.
  virtual task do_write(bit [31:0] address, bit [31:0] data);
    do_write_strb(address, data, 4'hf);
  endtask : do_write

  // A write of the named byte lanes only, for a design that honours pstrb.
  virtual task do_write_strb(bit [31:0] address, bit [31:0] data, bit [3:0] strb);
    valakhilya_apb_uvm_vip_master_transaction transfer;
    transfer = build_item(address, data, 1'b1, strb);
    start_item(transfer);
    finish_item(transfer);
    void'(check_response(transfer));
    have_last   = 1'b1;
    last_addr   = transfer.address;
    last_data   = transfer.data;
    last_strb   = transfer.strb;
    last_write  = 1'b1;
    last_resp   = transfer.resp;
  endtask : do_write_strb

  virtual task do_read(bit [31:0] address, output bit [31:0] data);
    valakhilya_apb_uvm_vip_master_transaction transfer;
    transfer = build_item(address, 32'h0, 1'b0);
    start_item(transfer);
    finish_item(transfer);
    void'(check_response(transfer));
    // The driver fills the item it was handed, so the read data is on the same
    // object the sequence started.
    data = transfer.data;
    have_last  = 1'b1;
    last_addr  = transfer.address;
    last_data  = transfer.data;
    last_strb  = transfer.strb;
    last_write = 1'b0;
    last_resp  = transfer.resp;
  endtask : do_read

  virtual function bit check_response(valakhilya_apb_uvm_vip_master_transaction transfer);
    bit ok;
    ok = 1'b1;
    if (transfer.wait_cycles > max_waits) begin
      ok = 1'b0;
      `uvm_warning("BASE_SEQ",
                   $sformatf("transfer at 0x%08h spent %0d wait cycles, above the expectation of %0d",
                             transfer.address, transfer.wait_cycles, max_waits))
    end
    return ok;
  endfunction : check_response

endclass : valakhilya_apb_uvm_vip_base_sequence

`endif // VALAKHILYA_APB_UVM_VIP_BASE_SEQUENCE_GUARD
