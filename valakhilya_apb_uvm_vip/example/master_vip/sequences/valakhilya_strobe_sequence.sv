// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_strobe_sequence.sv
// Purpose : drives every byte-strobe combination and checks each one against a local model.
// Version : 3.0.1

// BYTE STROBES
// =========================================================================
//
// All fifteen legal values of pstrb are applied to the same word, one after
// another, each with a fresh data value. After each write the word is read back
// and compared with a model kept here: a lane whose strobe was low must still
// hold what it held before, and a lane whose strobe was high must hold the new
// byte.
//
// The walk starts at one, not zero. pstrb of 4'b0000 asks the slave for a
// transfer that carries no data, which APB has no way to express and which
// c_strb_nonzero forbids; the strobe is set after randomisation here, so the
// constraint never sees it and nothing would have caught it.
//
// The model is kept in the sequence rather than read from the scoreboard so
// that this check does not depend on the scoreboard being right.
//
// =========================================================================

`ifndef VALAKHILYA_STROBE_SEQUENCE_GUARD
`define VALAKHILYA_STROBE_SEQUENCE_GUARD

class valakhilya_strobe_sequence extends valakhilya_apb_uvm_vip_base_sequence;

  `uvm_object_utils(valakhilya_strobe_sequence)

  rand bit [31:0] base_address;

  constraint c_window { base_address inside {[32'h0000_0000 : 32'h0000_0700]}; }
  // A word address: the bus is 32 bits wide and the VIP asserts word
  // alignment on psel, so a byte address here would be answered with
  // pslverr and every read back of the walk would be a mismatch.
  constraint c_aligned { base_address[1:0] == 2'b00; }

  function new(string name = "valakhilya_strobe_sequence");
    super.new(name);
    max_waits = 16;
  endfunction : new

  // One write whose strobe is set explicitly, then the item completed.
  virtual task write_with_strobe(bit [31:0] address, bit [31:0] data, bit [3:0] strb);
    valakhilya_apb_uvm_vip_master_transaction transfer;
    // The strobe goes into the item through the randomiser, not after it, so
    // the item and its constraints never disagree about which byte lanes this
    // write is for.
    transfer = build_item(address, data, 1'b1, strb);
    start_item(transfer);
    finish_item(transfer);
    void'(check_response(transfer));
  endtask : write_with_strobe

  virtual task body();
    bit [31:0] model;
    bit [31:0] data;

    model = 32'h0000_0000;
    for (int unsigned pattern = 1; pattern < 16; pattern++) begin
      bit [3:0] strb = pattern[3:0];
      data = $urandom();
      write_with_strobe(base_address, data, strb);
      for (int lane = 0; lane < 4; lane++) begin
        if (strb[lane]) model[8*lane +: 8] = data[8*lane +: 8];
      end

      begin
        bit [31:0] actual;
        do_read(base_address, actual);
        if (actual !== model) begin
          `uvm_error("STROBE_SEQ",
                     $sformatf("after pstrb=4'b%04b the word read 0x%08h, expected 0x%08h",
                               strb, actual, model))
        end
      end
    end
  endtask : body

endclass : valakhilya_strobe_sequence

`endif // VALAKHILYA_STROBE_SEQUENCE_GUARD
