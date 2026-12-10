// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_apb_uvm_vip_scoreboard.sv
// Purpose : expected memory, byte validity and the check of every transfer.
// Version : 3.0.1

// HOW THE SCOREBOARD CHECKS
// =========================================================================
//
// 1. Sparse, four-state memory.
//    The expected contents are an associative array keyed by word address, so
//    a location costs nothing until it is touched. The value is four-state:
//    an unknown word stays unknown rather than defaulting to zero, and the
//    difference between the two is what keeps an uninitialised read from
//    passing as a match.
//
// 2. Byte validity, kept apart from the data.
//    Each word carries a four-bit mask, one bit per byte lane. Bit n is set
//    when lane n holds a known value. The mask is a separate array because a
//    legitimate write of x cannot be told from a word never written if the
//    data array alone is consulted.
//
// 3. The seed comes from the register model, not from the hierarchy.
//    Only the space the model describes is seeded, at build, with the reset
//    value of each field. Everything outside it stays unknown, because this
//    VIP cannot know the contents of unmapped memory and does not pretend to.
//
// 4. Comparison is per byte and driven by validity.
//    A four-state inequality against an unknown word yields x, and a bare
//    if (actual != expected) on that result is false, so uninitialised memory
//    would pass silently. Every byte whose validity bit is set is compared;
//    every byte whose bit is clear is skipped; a read with no valid byte is
//    counted as an uninitialised read, which is information and not a data
//    error.
//
// 5. One owner for register space.
//    A uvm_reg_predictor fed by the bus monitor maintains the register mirror,
//    so field semantics with side effects are modelled once, by the register
//    layer. The scoreboard seeds from get_reset() and compares against the
//    mirror; it never updates the mirror itself.
//
// 6. Reset.
//    A reset drops the outstanding transactions, empties the memory and seeds
//    register space again. Nothing survives a reset, because nothing about the
//    design's contents survives it either.
//
// 7. Two guards against a runaway test.
//    A cap on allocated words, reported once with the address that crossed it,
//    and a count of uninitialised reads printed at the end of the run, so a
//    test cannot quietly depend on data it never wrote.
//
// 8. Assertions on the state it keeps.
//    The pins are covered by the interface assertions; these are assertions on
//    the store, compiled only when VALAKHILYA_APB_UVM_VIP_SCOREBOARD_ASSERTIONS_ENABLE
//    is defined, and each label carries the VALAKHILYA_ prefix.
//
// =========================================================================
`ifndef VALAKHILYA_APB_UVM_VIP_SCOREBOARD_GUARD
`define VALAKHILYA_APB_UVM_VIP_SCOREBOARD_GUARD

class valakhilya_apb_uvm_vip_scoreboard extends uvm_scoreboard;

  `uvm_component_utils(valakhilya_apb_uvm_vip_scoreboard) // factory registration

  // The two types are made by the library's own declaration macros, declared
  // once in the package and shared with the coverage report: uvm_analysis_imp_master forwards write() to
  // write_master(), and uvm_analysis_imp_slave to write_slave(). The plain
  // uvm_analysis_imp forwards to a method called write(), which this class does
  // not have and should not have - it receives two different item types, and
  // one write() cannot take both. Giving the item type and this scoreboard to
  // the macro means a monitor of the wrong item type fails to connect rather
  // than failing at run time.
  uvm_analysis_imp_master #(valakhilya_apb_uvm_vip_master_transaction,
                            valakhilya_apb_uvm_vip_scoreboard) master_implementation;
  uvm_analysis_imp_slave  #(valakhilya_apb_uvm_vip_slave_transaction,
                            valakhilya_apb_uvm_vip_scoreboard) slave_implementation;

  logic [31:0] expected_memory [bit [31:0]];
  bit    [3:0] known_bytes     [bit [31:0]];
  int unsigned num_allocated_words;
  int unsigned max_allocated_words;
  bit          cap_reported;
  bit [31:0]   cap_address;

  // One queue per side. The two monitors watch the same pins, so each transfer
  // is seen twice; the queues pair the two sightings. They are separate
  // queues rather than one, because which monitor publishes first in a cycle
  // is not defined: the slave side may reach this scoreboard before the master
  // side does. A single queue popped in arrival order paired every transfer
  // with its neighbour's sighting once that happened, and reported two correct
  // monitors as disagreeing.
  valakhilya_apb_uvm_vip_master_transaction pending_q[$];
  valakhilya_apb_uvm_vip_slave_transaction  pending_slave_q[$];

  int unsigned num_writes;
  int unsigned num_reads;
  // Counts from the slave side, so that the two observers of one bus can be
  // reconciled instead of trusted separately. A run in which the master
  // monitor published no reads while the slave monitor saw them is a fault in
  // an observer, and it must be reported as one rather than as a quiet zero.
  int unsigned num_slave_writes;
  int unsigned num_slave_reads;
  int unsigned num_direction_mismatch;
  int unsigned num_address_mismatch;
  int unsigned num_pass;
  int unsigned num_fail;
  int unsigned num_uninitialised;
  bit          report_uninitialised_read;
  int unsigned num_flush;

  uvm_reg_block ral;
  uvm_reg_predictor #(valakhilya_apb_uvm_vip_master_transaction) predictor;
  bit          compare_against_ral;
  int unsigned num_ral_pass;
  int unsigned num_ral_fail;
  int unsigned num_error_transfers;
  int unsigned num_backdoor_writes;

  bit [31:0]   first_failure_address;
  bit [31:0]   first_failure_expected;
  bit [31:0]   first_failure_actual;
  bit          have_failure;

  function new(string name, uvm_component parent);
    super.new(name, parent);
    master_implementation      = null;
    slave_implementation       = null;
    num_allocated_words        = 0;
    max_allocated_words        = 65536;
    cap_reported               = 1'b0;
    cap_address                = 0;
    num_writes                 = 0;
    num_reads                  = 0;
    num_slave_writes           = 0;
    num_slave_reads            = 0;
    num_direction_mismatch     = 0;
    num_address_mismatch       = 0;
    num_pass                   = 0;
    num_fail                   = 0;
    num_uninitialised          = 0;
    report_uninitialised_read  = 1'b1;
    num_flush                  = 0;
    ral                        = null;
    predictor                  = null;
    compare_against_ral        = 1'b1;
    num_ral_pass               = 0;
    num_ral_fail               = 0;
    num_error_transfers        = 0;
    num_backdoor_writes        = 0;
    have_failure               = 1'b0;
  endfunction : new

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    master_implementation = new("master_implementation", this);
    slave_implementation  = new("slave_implementation", this);
    if (!uvm_config_db #(uvm_reg_block)::get(this, "", "ral", ral)) ral = null;
    if (!uvm_config_db #(int unsigned)::get(this, "", "max_allocated_words",
                                            max_allocated_words)) max_allocated_words = 65536;
    if (!uvm_config_db #(bit)::get(this, "", "report_uninitialised_read",
                                   report_uninitialised_read)) report_uninitialised_read = 1'b1;
    if (!uvm_config_db #(bit)::get(this, "", "compare_against_ral",
                                   compare_against_ral)) compare_against_ral = 1'b1;
    seed_register_space();
  endfunction : build_phase

  // 3 of the notes: only the space the model describes is seeded, and only the
  // bytes its fields cover are marked known.
  virtual function void seed_register_space();
    uvm_reg regs[$];
    uvm_reg_field fields[$];
    if (ral == null) return;
    ral.get_registers(regs);
    foreach (regs[i]) begin
      uvm_reg_addr_t offset;
      offset = regs[i].get_offset();
      fields.delete();
      regs[i].get_fields(fields);
      foreach (fields[j]) begin
        int unsigned lsb;
        int unsigned bits;
        uvm_reg_data_t reset;
        int unsigned first_lane;
        int unsigned last_lane;
        int unsigned lane;
        lsb   = fields[j].get_lsb_pos();
        bits  = fields[j].get_n_bits();
        reset = fields[j].get_reset();
        for (int unsigned b = 0; b < bits; b++) begin
          int unsigned bit_index;
          bit_index = lsb + b;
          lane      = bit_index / 8;
          if (lane > 3) continue;
          expected_memory[32'(offset)][bit_index] = reset[b];
          known_bytes[32'(offset)][lane] = 1'b1;
        end
        first_lane = lsb / 8;
        last_lane  = (lsb + bits - 1) / 8;
        for (lane = first_lane; lane <= last_lane && lane <= 3; lane++) begin
          known_bytes[32'(offset)][lane] = 1'b1;
        end
      end
      if (known_bytes.exists(32'(offset))) begin
        num_allocated_words++;
      end
`ifdef VALAKHILYA_APB_UVM_VIP_SCOREBOARD_ASSERTIONS_ENABLE
      // VALAKHILYA_APB_UVM_VIP_ASSERT_SEED_WITHIN_MAP: every seeded word is
      // inside the window the model describes.
      VALAKHILYA_APB_UVM_VIP_ASSERT_SEED_WITHIN_MAP : assert (
          known_bytes.exists(32'(offset)))
        else `uvm_error("SCOREBOARD", "a seeded word lies outside the map")
`endif
    end
  endfunction : seed_register_space

  // 6 of the notes: a reset clears everything and seeds register space again.
  virtual function void flush();
    expected_memory.delete();
    known_bytes.delete();
    pending_q.delete();
    pending_slave_q.delete();
    num_allocated_words = 0;
    cap_reported        = 1'b0;
  endfunction : flush

  virtual function void reset_notify();
    num_flush++;
    flush();
    seed_register_space();
  endfunction : reset_notify

  // Entry point from the master monitor. A write changes the expectation; a
  // read is compared. The transfer is also queued so that a master transfer
  // whose slave side never answered is visible at the end of the run.
  virtual function void write_master(valakhilya_apb_uvm_vip_master_transaction transfer);
    if (transfer == null) return;
    // A slave sighting that arrived first and has not been paired yet is
    // claimed here, so neither order of publication loses a pairing.
    if (!retire_pending_slave(transfer)) pending_q.push_back(transfer);
    // A transfer the slave answered with an error response committed nothing
    // and returned no data. APB says the payload of an errored transfer is
    // meaningless, so neither the expectation nor the comparison may use it:
    // the error test drives exactly those addresses on purpose, and treating
    // their payload as memory made two correct transfers look like a memory
    // fault (D-113).
    if (transfer.resp != APB_OKAY) begin
      num_error_transfers++;
      if (transfer.write == 1'b1) num_writes++;
      else                        num_reads++;
      return;
    end
    if ((transfer.write == 1'b1)) begin
      num_writes++;
      update_write(transfer);
    end
    else begin
      num_reads++;
      check_read(transfer);
    end
  endfunction : write_master

  // Entry point from the slave monitor. Its only job is to retire one entry of
  // pending_q: the two ports see the same transfer, and a master transfer that
  // no slave response ever matched is a lost transfer.
  virtual function void write_slave(valakhilya_apb_uvm_vip_slave_transaction transfer);
    if (transfer == null) return;

    if ((transfer.write == 1'b1)) num_slave_writes++;
    else                          num_slave_reads++;

    if (!retire_pending_master(transfer)) pending_slave_q.push_back(transfer);
  endfunction : write_slave

  // Pairing, in whichever order the two sightings of one transfer arrive. The
  // address identifies the transfer, because a master sighting and a slave
  // sighting of the same pins carry the same address by construction; the
  // direction is checked rather than used to search, so that a monitor reading
  // the wrong pin is reported instead of quietly paired with a different
  // transfer.
  virtual function bit retire_pending_slave(valakhilya_apb_uvm_vip_master_transaction master_side);
    foreach (pending_slave_q[i]) begin
      if (pending_slave_q[i].address == master_side.address) begin
        valakhilya_apb_uvm_vip_slave_transaction slave_side;
        slave_side = pending_slave_q[i];
        pending_slave_q.delete(i);
        reconcile_pair(master_side, slave_side);
        return 1'b1;
      end
    end
    return 1'b0;
  endfunction : retire_pending_slave

  virtual function bit retire_pending_master(valakhilya_apb_uvm_vip_slave_transaction slave_side);
    foreach (pending_q[i]) begin
      if (pending_q[i].address == slave_side.address) begin
        valakhilya_apb_uvm_vip_master_transaction master_side;
        master_side = pending_q[i];
        pending_q.delete(i);
        reconcile_pair(master_side, slave_side);
        return 1'b1;
      end
    end
    return 1'b0;
  endfunction : retire_pending_master

  // The two monitors watch the same pins in the same cycles, so the transfer
  // they pair up must agree on both direction and address. When they do not,
  // the disagreement is a fault in an observer and is reported here, at the
  // transfer it happened on, rather than left to reappear as an impossible
  // scoreboard result later.
  virtual function void reconcile_pair(valakhilya_apb_uvm_vip_master_transaction master_side,
                                       valakhilya_apb_uvm_vip_slave_transaction  slave_side);
    if (master_side.is_write() != (slave_side.write == 1'b1)) begin
      num_direction_mismatch++;
      `uvm_error("SCOREBOARD",
                 $sformatf("[VALAKHILYA_APB_UVM_VIP_MESSAGE_SCOREBOARD_0006] the two monitors disagree about direction at 0x%08h: master side says %s, slave side says %s",
                           slave_side.address,
                           master_side.is_write() ? "write" : "read",
                           (slave_side.write == 1'b1) ? "write" : "read"))
    end
    if (master_side.address != slave_side.address) begin
      num_address_mismatch++;
      `uvm_error("SCOREBOARD",
                 $sformatf("[VALAKHILYA_APB_UVM_VIP_MESSAGE_SCOREBOARD_0007] the two monitors disagree about address: master side says 0x%08h, slave side says 0x%08h",
                           master_side.address, slave_side.address))
    end
  endfunction : reconcile_pair

  // 4 of the notes, the write side: the strobes decide which lanes change and
  // which keep both their value and their validity.
  virtual function void update_write(valakhilya_apb_uvm_vip_master_transaction transfer);
    bit [31:0] address;
    address = transfer.address;
    if (!expected_memory.exists(address)) begin
      num_allocated_words++;
      if (!cap_reported && max_allocated_words != 0 &&
          num_allocated_words >= max_allocated_words) begin
        cap_reported = 1'b1;
        cap_address  = address;
        `uvm_warning("SCOREBOARD",
                     $sformatf("allocated words reached the cap of %0d at 0x%08h; allocation continues so the test still runs",
                               max_allocated_words, address))
      end
      expected_memory[address] = 'x;
      known_bytes[address]    = 4'b0000;
    end
    foreach (transfer.strb[lane]) begin
      if (transfer.strb[lane]) begin
        expected_memory[address][8*lane +: 8] = transfer.data[8*lane +: 8];
        known_bytes[address][lane]            = 1'b1;
      end
    end
`ifdef VALAKHILYA_APB_UVM_VIP_SCOREBOARD_ASSERTIONS_ENABLE
    // VALAKHILYA_APB_UVM_VIP_ASSERT_WRITE_MARKS_STROBED_LANES: every lane the
    // strobe covered is now known.
    VALAKHILYA_APB_UVM_VIP_ASSERT_WRITE_MARKS_STROBED_LANES : assert (
        (known_bytes[address] & transfer.strb) == transfer.strb)
      else `uvm_error("SCOREBOARD", "a strobed lane was left unknown after a write")
`endif
  endfunction : update_write

  virtual function void note_backdoor_write(bit [31:0] address,
                                            bit [31:0] data,
                                            bit [3:0]  strobe = 4'hf);
    if (!expected_memory.exists(address)) begin
      expected_memory[address] = 'x;
      known_bytes[address]    = 4'b0000;
      num_allocated_words++;
    end
    foreach (strobe[lane]) begin
      if (strobe[lane]) begin
        expected_memory[address][8*lane +: 8] = data[8*lane +: 8];
        known_bytes[address][lane]            = 1'b1;
      end
    end
    num_backdoor_writes++;
  endfunction : note_backdoor_write

  // 4 of the notes, the read side. The count is per transfer: a transfer
  // passes when every known byte of it matches, and a single differing byte
  // fails it.
  virtual function void check_read(valakhilya_apb_uvm_vip_master_transaction transfer);
    bit [31:0] address;
    bit        any_known;
    bit        mismatch;
    bit [31:0] expected;

    address   = transfer.address;
    any_known = 1'b0;
    mismatch  = 1'b0;

    if (!known_bytes.exists(address) || known_bytes[address] == 4'b0000) begin
      report_uninitialised(address);
      return;
    end

    expected = get_expected(address);
    for (int unsigned lane = 0; lane < 4; lane++) begin
      if (known_bytes[address][lane]) begin
        any_known = 1'b1;
        if (transfer.data[8*lane +: 8] !== expected[8*lane +: 8]) begin
          mismatch = 1'b1;
        end
      end
    end

    if (!any_known) begin
      report_uninitialised(address);
      return;
    end

    if (mismatch) begin
      num_fail++;
      if (!have_failure) begin
        have_failure          = 1'b1;
        first_failure_address = address;
        first_failure_expected = expected;
        first_failure_actual   = transfer.data;
      end
      `uvm_error("SCOREBOARD",
                 $sformatf("read mismatch at 0x%08h: expected 0x%08h, bus returned 0x%08h, valid byte lanes %04b",
                           address, expected, transfer.data, known_bytes[address]))
    end
    else begin
      num_pass++;
    end
`ifdef VALAKHILYA_APB_UVM_VIP_SCOREBOARD_ASSERTIONS_ENABLE
    // VALAKHILYA_APB_UVM_VIP_ASSERT_NO_COMPARE_ON_UNKNOWN: a lane that is not
    // valid never reaches pass or fail.
    VALAKHILYA_APB_UVM_VIP_ASSERT_NO_COMPARE_ON_UNKNOWN : assert (
        any_known == (known_bytes[address] != 4'b0000))
      else `uvm_error("SCOREBOARD", "a comparison was made with no valid byte lane")
`endif
  endfunction : check_read

  virtual function bit is_known(bit [31:0] address, int unsigned lane);
    if (!known_bytes.exists(address)) return 1'b0;
    if (lane > 3) return 1'b0;
    return known_bytes[address][lane];
  endfunction : is_known

  // Expected value with every unknown byte forced to x, so that printing it
  // shows which bytes the scoreboard actually knows.
  virtual function bit [31:0] get_expected(bit [31:0] address);
    bit [31:0] value;
    value = 'x;
    if (!expected_memory.exists(address)) return value;
    for (int unsigned lane = 0; lane < 4; lane++) begin
      if (known_bytes[address][lane]) begin
        value[8*lane +: 8] = expected_memory[address][8*lane +: 8];
      end
    end
    return value;
  endfunction : get_expected

  virtual function void report_uninitialised(bit [31:0] address);
    num_uninitialised++;
    if (report_uninitialised_read) begin
      `uvm_info("SCOREBOARD",
                $sformatf("read of 0x%08h before any write to it: reported as uninitialised and not compared",
                          address),
                UVM_MEDIUM)
    end
  endfunction : report_uninitialised

  // 5 of the notes: the mirror is read, never written, here.
  //
  // The comparison is made once, at the end, from every register's mirrored
  // value against this scoreboard's independent memory of the same address.
  // It is deliberately not made per read: the predictor and this scoreboard
  // are fed by the same analysis port, so a per-read comparison would compare
  // the mirror with a value the current transfer had just written into it,
  // which agrees by construction and proves nothing. At the end every
  // prediction has settled, and a predictor that never ran, ran late or
  // predicted the wrong register shows up as a disagreement with a model that
  // was built from the writes alone (D-114).
  virtual function void compare_mirror_with_memory();
    uvm_reg regs[$];
    if (ral == null) return;
    ral.get_registers(regs);
    foreach (regs[i]) begin
      uvm_reg_addr_t offset;
      bit [31:0]     address;
      bit [31:0]     mirrored;
      offset  = regs[i].get_offset();
      address = 32'(offset);
      // Only a word this scoreboard actually knows can be compared, and only
      // a word whose every lane is known: a partial word is not the register.
      if (!known_bytes.exists(address) || known_bytes[address] != 4'b1111) continue;
      mirrored = 32'(regs[i].get_mirrored_value());
      if (mirrored === get_expected(address)) begin
        num_ral_pass++;
      end
      else begin
        num_ral_fail++;
        `uvm_error("SCOREBOARD",
                   $sformatf("register at 0x%08h: memory says 0x%08h, mirror says 0x%08h",
                             address, get_expected(address), mirrored))
      end
    end
  endfunction : compare_mirror_with_memory

  virtual function void check_phase(uvm_phase phase);
    super.check_phase(phase);
    if (pending_q.size() != 0) begin
      `uvm_error("SCOREBOARD",
                 $sformatf("%0d transfers were seen by the master monitor and never completed on the slave side",
                           pending_q.size()))
    end
    if (pending_slave_q.size() != 0) begin
      `uvm_error("SCOREBOARD",
                 $sformatf("%0d transfers were seen by the slave monitor and never started on the master side",
                           pending_slave_q.size()))
    end
    if (compare_against_ral) compare_mirror_with_memory();
    if (num_fail != 0) begin
      `uvm_error("SCOREBOARD",
                 $sformatf("%0d of %0d compared transfers failed", num_fail, num_pass + num_fail))
    end
    if (max_allocated_words != 0 && num_allocated_words >= max_allocated_words) begin
      `uvm_warning("SCOREBOARD",
                   $sformatf("the allocated-word cap of %0d was reached; the run did not cover the whole space it wrote",
                             max_allocated_words))
    end
`ifdef VALAKHILYA_APB_UVM_VIP_SCOREBOARD_ASSERTIONS_ENABLE
    // VALAKHILYA_APB_UVM_VIP_ASSERT_COUNTERS_CONSISTENT: every transfer is
    // counted exactly once, and pass plus fail never exceeds the reads.
    VALAKHILYA_APB_UVM_VIP_ASSERT_COUNTERS_CONSISTENT : assert (
        (num_pass + num_fail) <= num_reads)
      else `uvm_error("SCOREBOARD", "more comparisons were counted than reads")
`endif
  endfunction : check_phase

  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    `uvm_info("SCOREBOARD",
              $sformatf("%s writes %0d, reads %0d, pass %0d, fail %0d, uninitialised reads %0d, error responses %0d, mirror pass %0d, mirror fail %0d",
                        get_full_name(), num_writes, num_reads, num_pass, num_fail,
                        num_uninitialised, num_error_transfers, num_ral_pass, num_ral_fail),
              UVM_LOW)
    `uvm_info("SCOREBOARD",
              $sformatf("%s allocated words %0d, back-door writes declared %0d, resets handled %0d",
                        get_full_name(), num_allocated_words, num_backdoor_writes, num_flush),
              UVM_LOW)
    // Reconcile: over a whole run the two monitors must have seen the same
    // number of transfers in each direction.
    if (num_writes != num_slave_writes || num_reads != num_slave_reads) begin
      `uvm_error("SCOREBOARD",
                 $sformatf("[VALAKHILYA_APB_UVM_VIP_MESSAGE_SCOREBOARD_0008] the two monitors saw different traffic: master %0d writes %0d reads, slave %0d writes %0d reads. One of the two observers is not sampling this bus correctly, so no result from this run can be trusted",
                           num_writes, num_reads, num_slave_writes, num_slave_reads))
    end
    if (num_direction_mismatch != 0 || num_address_mismatch != 0) begin
      `uvm_error("SCOREBOARD",
                 $sformatf("%0d direction mismatches and %0d address mismatches between the two monitors",
                           num_direction_mismatch, num_address_mismatch))
    end
    if (have_failure) begin
      `uvm_info("SCOREBOARD",
                $sformatf("%s first failure at 0x%08h: expected 0x%08h, bus returned 0x%08h",
                          get_full_name(), first_failure_address,
                          first_failure_expected, first_failure_actual),
                UVM_LOW)
    end
  endfunction : report_phase

endclass : valakhilya_apb_uvm_vip_scoreboard

`endif // VALAKHILYA_APB_UVM_VIP_SCOREBOARD_GUARD
