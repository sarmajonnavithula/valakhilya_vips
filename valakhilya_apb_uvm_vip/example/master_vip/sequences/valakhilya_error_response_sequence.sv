// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_error_response_sequence.sv
// Purpose : transfers into the unmapped region and checks that every one is refused.
// Version : 3.0.1

// ERROR RESPONSES
// =========================================================================
//
// The design refuses every address in 0x840 - 0xFFF with pslverr on the
// completing cycle. This sequence visits legal and illegal addresses in turn,
// so that an error is proved to be a response and not a design that has
// stopped answering: each refused transfer is followed by one that must
// succeed.
//
// =========================================================================

`ifndef VALAKHILYA_ERROR_RESPONSE_SEQUENCE_GUARD
`define VALAKHILYA_ERROR_RESPONSE_SEQUENCE_GUARD

class valakhilya_error_response_sequence extends valakhilya_apb_uvm_vip_base_sequence;

  `uvm_object_utils(valakhilya_error_response_sequence)

  rand int unsigned num_transactions;

  constraint c_num { num_transactions inside {[4 : 64]}; }

  function new(string name = "valakhilya_error_response_sequence");
    super.new(name);
    max_waits = 32;
  endfunction : new

  virtual task body();
    for (int unsigned i = 0; i < num_transactions; i++) begin
      valakhilya_apb_uvm_vip_master_transaction transfer;
      bit [31:0] illegal_address;
      bit [31:0] legal_address;

      illegal_address = 32'h0000_0840 + 4 * ($urandom() % 496);
      legal_address   = 4 * ($urandom() % 448);

      // A refused write.
      transfer = build_item(illegal_address, $urandom(), 1'b1);
      start_item(transfer);
      finish_item(transfer);
      if (transfer.resp != APB_SLVERR) begin
        `uvm_error("ERR_SEQ",
                   $sformatf("write to unmapped 0x%08h returned %s, expected APB_SLVERR",
                             illegal_address, transfer.resp.name()))
      end

      // A refused read.
      transfer = build_item(illegal_address, 32'h0, 1'b0);
      start_item(transfer);
      finish_item(transfer);
      if (transfer.resp != APB_SLVERR) begin
        `uvm_error("ERR_SEQ",
                   $sformatf("read of unmapped 0x%08h returned %s, expected APB_SLVERR",
                             illegal_address, transfer.resp.name()))
      end

      // The bus is still alive.
      transfer = build_item(legal_address, $urandom(), 1'b1);
      start_item(transfer);
      finish_item(transfer);
      if (transfer.resp != APB_OKAY) begin
        `uvm_error("ERR_SEQ",
                   $sformatf("write to legal 0x%08h returned %s, expected APB_OKAY",
                             legal_address, transfer.resp.name()))
      end
    end
  endtask : body

endclass : valakhilya_error_response_sequence

`endif // VALAKHILYA_ERROR_RESPONSE_SEQUENCE_GUARD
