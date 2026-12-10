// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_apb_uvm_vip_scoreboard_callback.sv
// Purpose : which addresses and byte lanes the scoreboard compares, how it
//           classifies a read of unknown memory, and which addresses it seeds.
// Version : 3.0.1

// SCOREBOARD CALLBACK
// =========================================================================
//
// These four hooks exist because a bus VIP cannot know what an address means.
// A register is compared; a FIFO, an SRAM port or a scratch register is not,
// because reading it does not return what was written.  The design knows, the
// VIP does not, and a test has to say so.  These hooks are the way to say it
// without disabling the scoreboard for the whole run.
//
// Registration is the same as for a driver:
//
//   uvm_callbacks #(valakhilya_apb_uvm_vip_scoreboard,
//                   valakhilya_apb_uvm_vip_scoreboard_callback)::add(
//       scoreboard_handle, my_callbacks_handle);
//
// None of them can change what the scoreboard expected.  They decide whether a
// comparison happens and how much of it, which is a smaller and safer power:
// an address excluded here is genuinely not checked, and the count of excluded
// comparisons is reported at the end of the run, so an exclusion cannot be
// forgotten.
//
// =========================================================================
`ifndef VALAKHILYA_APB_UVM_VIP_SCOREBOARD_CALLBACK_GUARD
`define VALAKHILYA_APB_UVM_VIP_SCOREBOARD_CALLBACK_GUARD

class valakhilya_apb_uvm_vip_scoreboard_callback extends uvm_callback;

  // Factory registration, so a test can create its own subclass by name.
  `uvm_object_utils(valakhilya_apb_uvm_vip_scoreboard_callback)

  // Constructor.  A callback carries no state of its own; the precedence
  // field it runs by is inherited from uvm_callback.
  function new(string name = "valakhilya_apb_uvm_vip_scoreboard_callback");
    super.new(name);
  endfunction

  // ---- 1. include_address_in_compare ---------------------------------------
  //
  // Fires before a transfer is compared, for every transfer, and decides
  // whether this address is compared at all.  Returning 0 excludes it.
  //
  // An excluded address is still tracked by the memory model, so a write to it
  // still changes what a later included read of the same address would expect.
  // What is dropped is the comparison, not the bookkeeping.
  //
  // The default returns 1, so a scoreboard with no handler compares everything.
  // Exclude the narrowest window that is genuinely uncomparable: an address
  // excluded for the wrong reason turns a real fault into silence.
  virtual function bit include_address_in_compare(bit [31:0] addr);
    return 1'b1;
  endfunction

  // ---- 2. byte_lane_mask ---------------------------------------------------
  //
  // Fires before the data of a transfer is compared, and returns which byte
  // lanes are compared.  A lane with its mask bit at 0 is not compared, which
  // is how a register with volatile fields is checked on the bits that are
  // known and left alone on the bits that are not.
  //
  // The default returns the strobe of the transfer, so every lane the transfer
  // actually touched is compared, exactly as before.
  virtual function bit [3:0] byte_lane_mask(bit [31:0] addr, bit [3:0] strobe);
    return strobe;
  endfunction

  // ---- 3. on_uninitialised_read --------------------------------------------
  //
  // Fires when a read returns at least one byte whose expected value is not
  // known, because nothing wrote it and no reset value was seeded.  The second
  // argument is the data the bus actually returned.
  //
  // Without a handler the scoreboard reports the read as an error and names the
  // byte lanes involved, which is the honest default: a read of memory the test
  // never wrote is either a test that forgot to seed the memory or a design
  // reading an address it was not given.  A subclass may instead classify such
  // an address as deliberately undefined and stop the report.
  //
  // This hook observes; it cannot supply an expectation.
  virtual function void on_uninitialised_read(bit [31:0] addr, bit [31:0] act);
  endfunction

  // ---- 4. include_in_seeding -----------------------------------------------
  //
  // Fires while the scoreboard seeds its memory from the reset value the
  // configuration names, once per address in the seeded window, and decides
  // whether this address is seeded.  Returning 0 leaves it unknown.
  //
  // It exists because a design need not honour the reset value at every
  // address: a status register may come out of reset reading something only the
  // design knows.  Seeding such an address with the configured value would make
  // the first read of it fail for no reason.
  //
  // The default returns 1, so a seeded window is seeded whole.
  virtual function bit include_in_seeding(bit [31:0] addr);
    return 1'b1;
  endfunction

endclass

`endif // VALAKHILYA_APB_UVM_VIP_SCOREBOARD_CALLBACK_GUARD
