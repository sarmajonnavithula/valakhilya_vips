// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_back_to_back_sequence.sv
// Purpose : writes then reads a block of words with no idle cycle between transfers.
// Version : 3.0.1

// BACK TO BACK
// =========================================================================
//
// Every transfer follows the previous one with no idle cycle in between, so
// the design is taken from the last access phase of one transfer straight into
// the setup phase of the next. The sequence writes a block and reads it back:
// a design that lost or corrupted a write under back-to-back pressure is
// caught by its own read, without the scoreboard being the only witness.
//
// =========================================================================

`ifndef VALAKHILYA_BACK_TO_BACK_SEQUENCE_GUARD
`define VALAKHILYA_BACK_TO_BACK_SEQUENCE_GUARD

class valakhilya_back_to_back_sequence extends valakhilya_apb_uvm_vip_base_sequence;

  `uvm_object_utils(valakhilya_back_to_back_sequence)

  rand bit [31:0] base_address;
  rand int unsigned num_words;

  constraint c_window { base_address inside {[32'h0000_0000 : 32'h0000_0700]};
                        base_address[1:0] == 2'b00;
                        num_words    inside {[1 : 32]}; }

  function new(string name = "valakhilya_back_to_back_sequence");
    super.new(name);
    max_waits = 16;
  endfunction : new

  virtual task body();
    bit [31:0] expected [int unsigned];

    for (int unsigned i = 0; i < num_words; i++) begin
      expected[i] = $urandom();
      do_write(base_address + 4*i, expected[i]);
    end

    for (int unsigned i = 0; i < num_words; i++) begin
      bit [31:0] actual;
      do_read(base_address + 4*i, actual);
      if (actual !== expected[i]) begin
        `uvm_error("B2B_SEQ",
                   $sformatf("read of 0x%08h returned 0x%08h, expected 0x%08h",
                             base_address + 4*i, actual, expected[i]))
      end
    end
  endtask : body

endclass : valakhilya_back_to_back_sequence

`endif // VALAKHILYA_BACK_TO_BACK_SEQUENCE_GUARD
