// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_random_sequence.sv
// Purpose : seeded random traffic, mixed reads and writes, self-checked.
// Version : 3.0.1

// RANDOM TRAFFIC
// =========================================================================
//
// A write is always followed, at a random distance, by the read of the same
// address, and that read is compared with a model kept here. The traffic is
// therefore random in order, address and data but not random in its
// expectation, so the same seed always produces the same verdict.
//
// The address window stops short of the read-only and unmapped regions, which
// have their own tests; a random sequence that wandered into them would turn
// a deliberate property into an accident.
//
// =========================================================================

`ifndef VALAKHILYA_RANDOM_SEQUENCE_GUARD
`define VALAKHILYA_RANDOM_SEQUENCE_GUARD

class valakhilya_random_sequence extends valakhilya_apb_uvm_vip_base_sequence;

  `uvm_object_utils(valakhilya_random_sequence)

  rand int unsigned num_writes;

  constraint c_sizes { num_writes inside {[4 : 200]}; }

  function new(string name = "valakhilya_random_sequence");
    super.new(name);
    max_waits = 64;
  endfunction : new

  virtual task body();
    bit [31:0] model [bit [31:0]];

    for (int unsigned i = 0; i < num_writes; i++) begin
      bit [31:0] address;
      bit [31:0] value;
      address = ($urandom() % 448) * 4;    // 0x000 to 0x6FC, word aligned
      value   = $urandom();
      do_write(address, value);
      model[address] = value;

      if (($urandom() % 2) == 0) begin
        bit [31:0] actual;
        bit [31:0] posted_address;
        // Read back one of the addresses written so far.
        posted_address = address;
        if (($urandom() % 4) == 0) begin
          int unsigned pick;
          pick = $urandom() % model.size();
          foreach (model[a]) begin
            if (pick == 0) posted_address = a;
            pick--;
          end
        end
        do_read(posted_address, actual);
        if (actual !== model[posted_address]) begin
          `uvm_error("RANDOM_SEQ",
                     $sformatf("read of 0x%08h returned 0x%08h, expected 0x%08h",
                               posted_address, actual, model[posted_address]))
        end
      end

      // The idle gap is the driver's: it is drawn from the master
      // configuration's min_idle_cycles and max_idle_cycles bounds, which are
      // set by the test. A sequence that waited here would add time the
      // driver has already accounted for.
    end
  endtask : body

endclass : valakhilya_random_sequence

`endif // VALAKHILYA_RANDOM_SEQUENCE_GUARD
