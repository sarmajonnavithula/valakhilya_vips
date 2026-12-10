// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_apb_uvm_vip_master_transaction.sv
// Purpose : the item a master sequence sends and a master monitor publishes.
// Version : 3.0.1

// ONE TRANSFER ON THE BUS
// =========================================================================
//
// This class is one APB transfer and nothing else. A sequence fills it, the
// master driver turns it into pin activity, the master monitor publishes a
// copy of it to the scoreboard and to coverage. Every field that describes
// the bus is random, so a sequence may state the whole transfer or let the
// solver choose it; every field below the random block is written by the
// driver or the monitor and is never randomized.
//
// The class refuses to build a transfer the bus cannot carry. The four
// constraints below are the whole of that refusal, and each one stands for a
// rule of the protocol rather than for a preference:
//
//   address inside the configured space   APB addresses address_bits wide
//   at least one byte strobe high         a transfer that moves no byte is
//                                         not a transfer
//   strobes only at or above the addressed byte
//                                         a lane below the address would move
//                                         a byte the transfer did not select
//   a timeout within the compiled ceiling the ceiling is what the user built
//
// pready_timeout_cycles is the one random field that is not a bus attribute.
// It belongs to this transfer alone: past that many access-phase cycles with
// psel and penable high and pready low, the master monitor reports the
// transfer as hung and ends the run. Zero means no check, and zero is the
// default, because a length of time is a property of the test and not of the
// protocol.
//
// =========================================================================
`ifndef VALAKHILYA_APB_UVM_VIP_MASTER_TRANSACTION_GUARD
`define VALAKHILYA_APB_UVM_VIP_MASTER_TRANSACTION_GUARD

class valakhilya_apb_uvm_vip_master_transaction extends uvm_sequence_item;

  // ---- what the sequence decides -----------------------------------------

  // Transfer address, masked by the driver through address_mask so that only
  // the configured address bits ever vary.
  rand bit [31:0] address;

  // Write data on a write, read data on a read. On a read the driver copies
  // the value the design returned into this same field, because a sequence
  // that issued the read is the only place the value is wanted.
  rand bit [31:0] data;

  // Direction: 1 is a write, 0 is a read.
  rand bit write;

  // Byte strobes, APB4 only. One bit per data byte; the master driver drives
  // them on pstrb in an APB4 build and holds them at zero in an APB3 build.
  rand bit [3:0] strb;

  // Protection attributes, APB4 only, driven on pprot. Zero in APB3.
  rand bit [2:0] prot;

  // Access-phase cycles this transfer may spend with psel and penable high
  // and pready low. Zero, the default, switches the hang check off for this
  // transfer. The field is per transfer and not per agent, so one transfer
  // can be guarded while the next is not.
  // Not rand, for the reason D-107 records about the sequence switches: a
  // randomizer overwrites constructor defaults, so a field whose default is
  // "off" and which is randomized becomes a random number between zero and the
  // ceiling, and one unguarded transfer becomes a hang report at a cycle the
  // test never chose. A sequence sets this; nothing randomizes it.
  int unsigned pready_timeout_cycles;

  // ---- what the driver and the monitor fill in ---------------------------

  // Only the configured address bits may vary. The driver copies this from
  // master_configuration before the item is randomized, so a sequence that
  // raises no objection still cannot address outside the bus it was given.
  bit [31:0] address_mask;

  // Direction in enumerated form, for code that prefers the enumeration to
  // the bit. It is not a random variable and it is not constrained: a
  // constraint on a non-random field has no effect, so the old c_dir silently
  // did nothing and the two fields were free to disagree. It is now derived
  // from write in post_randomize, which runs after every randomization and
  // after every copy, so dir and write cannot describe different transfers.
  valakhilya_apb_uvm_vip_transfer_direction dir;

  // Whether the sequence that started this item is waiting for it back. The
  // register layer is: the adapter-driven front door starts the item and then
  // calls get_response, so a driver that only calls item_done() leaves it
  // blocked for ever and the test stops at the first register access with no
  // error to say why. Ordinary sequences do not ask, and an unwanted response
  // in a sequence's queue helps nobody, so the driver returns the item only
  // when it is asked for. The register adapter sets this; nothing else does.
  bit response_required;

  // Response sampled with pready in the completing cycle.
  valakhilya_apb_uvm_vip_transfer_response resp;

  // Number of access-phase cycles the slave held pready low.
  int unsigned wait_cycles;

  // Start of the setup phase and the edge that completed the transfer, as
  // reported by the monitor. Timestamps are not compared.
  time begin_time;
  time end_time;

  // Protocol version of the agent that produced or accepted the item, so that
  // the scoreboard and coverage can tell an APB3 transfer from an APB4 one.
  valakhilya_apb_uvm_vip_apb_version version;

  `uvm_object_utils_begin(valakhilya_apb_uvm_vip_master_transaction)
    `uvm_field_int(address,                 UVM_ALL_ON)
    `uvm_field_int(data,                    UVM_ALL_ON)
    `uvm_field_int(write,                   UVM_ALL_ON)
    `uvm_field_int(strb,                    UVM_ALL_ON)
    `uvm_field_int(prot,                    UVM_ALL_ON)
    `uvm_field_int(pready_timeout_cycles,   UVM_ALL_ON)
    `uvm_field_int(address_mask,            UVM_ALL_ON)
    `uvm_field_enum(valakhilya_apb_uvm_vip_transfer_direction, dir, UVM_ALL_ON)
    `uvm_field_enum(valakhilya_apb_uvm_vip_transfer_response,  resp, UVM_ALL_ON)
    `uvm_field_int(wait_cycles,             UVM_ALL_ON)
    `uvm_field_enum(valakhilya_apb_uvm_vip_apb_version, version, UVM_ALL_ON)
  `uvm_object_utils_end

  // ---- constraints -------------------------------------------------------

  // The address stays inside the configured space. address_mask is all ones
  // above the configured width, so this is an honest bound for any width from
  // 12 to 32 bits and needs no second field to describe it.
  constraint c_addr_range {
    address <= address_mask;
  }

  // An APB transfer moves at least one byte. A strobe of zero would ask the
  // slave for a transfer that carries no data, which the protocol has no way
  // to express.
  constraint c_strb_nonzero {
    strb != 4'b0000;
  }

  // The strobes address the byte lanes at or above the addressed byte inside
  // the word. A lane below address[1:0] would move a byte the transfer never
  // selected, and the slave would either ignore it or, worse, store it.
  //
  // Written as one implication per lane rather than as a shift by a variable.
  // On a four-lane bus the two forms are identical, but a shift by a variable
  // is not one the solver can always invert, and it gave up on some seeds.
  constraint c_strb_aligned {
    (address[1:0] == 2'd0) || (strb[0] == 1'b0);
    (address[1:0] <= 2'd1) || (strb[1] == 1'b0);
    (address[1:0] <= 2'd2) || (strb[2] == 1'b0);
  }

  // The per-transfer timeout never exceeds what the build allows. Zero stays
  // available, so a run can leave one transfer unguarded on purpose without
  // changing the compiled ceiling for the others.
  constraint c_pready_timeout_range {
    pready_timeout_cycles <= `VALAKHILYA_APB_UVM_VIP_PREADY_TIMEOUT_CYCLES_MAX;
  }

  // ---- construction ------------------------------------------------------

  function new(string name = "master_transaction");
    super.new(name);
    // Defaults that describe an idle, legal transfer before anything is
    // randomized: address zero, full strobes, no protection, check off.
    address               = 32'h0000_0000;
    data                  = 32'h0000_0000;
    write                 = 1'b1;
    strb                  = 4'b1111;
    prot                  = 3'b000;
    pready_timeout_cycles = 0;
    address_mask          = 32'hffff_ffff;
    dir                   = APB_WRITE;
    resp                  = APB_OKAY;
    wait_cycles           = 0;
    begin_time            = 0;
    end_time              = 0;
    version               = APB4;
  endfunction

  // dir follows write. post_randomize is the only place it is set, so a
  // sequence cannot leave a stale direction behind on an item it reuses.
  function void post_randomize();
    dir = (write == 1'b1) ? APB_WRITE : APB_READ;
  endfunction : post_randomize

  // ---- printing ----------------------------------------------------------

  // One line that names every field a reader needs to identify the transfer
  // in a log: direction, address, data, strobes, response and wait states.
  virtual function string convert2string();
    string direction_name;
    direction_name = (write == 1'b1) ? "WRITE" : "READ";
    return $sformatf("%s addr=0x%08h data=0x%08h strb=0x%0h resp=%s waits=%0d",
                     direction_name, address, data, strb, resp.name(), wait_cycles);
  endfunction

  // Predicate used by the scoreboard and by coverage. It exists so that the
  // meaning of the write bit is written down in one place instead of being
  // re-derived, differently, in every reader.
  function bit is_write();
    return (write == 1'b1);
  endfunction

  // A strobe for a 1, 2 or 4 byte access at the given offset inside the word.
  // A sequence that wants to move a named number of bytes calls this rather
  // than writing a constant, so the strobe and the address cannot drift apart.
  function bit [3:0] strb_for_size(int unsigned num_bytes);
    bit [3:0] lane_mask;
    case (num_bytes)
      1:       lane_mask = 4'b0001;
      2:       lane_mask = 4'b0011;
      4:       lane_mask = 4'b1111;
      default: lane_mask = 4'b1111;
    endcase
    return lane_mask << (address[1:0]);
  endfunction

  // ---- copying and comparing ---------------------------------------------

  // A deep copy of the bus fields, used when a sequence stores an item to
  // compare against later.
  virtual function void do_copy(uvm_object rhs);
    valakhilya_apb_uvm_vip_master_transaction source;
    super.do_copy(rhs);
    if (!$cast(source, rhs)) begin
      return;
    end
    address               = source.address;
    data                  = source.data;
    write                 = source.write;
    strb                  = source.strb;
    prot                  = source.prot;
    pready_timeout_cycles = source.pready_timeout_cycles;
    address_mask          = source.address_mask;
    dir                   = source.dir;
    resp                  = source.resp;
    wait_cycles           = source.wait_cycles;
    version               = source.version;
  endfunction

  // Comparison covers the bus fields only. begin_time and end_time are
  // deliberately left out: two runs of the same test differ in when each
  // transfer happened, and a difference in time is not a difference in what
  // the bus carried.
  virtual function bit do_compare(uvm_object rhs, uvm_comparer comparer);
    valakhilya_apb_uvm_vip_master_transaction source;
    if (!$cast(source, rhs)) begin
      return 1'b0;
    end
    return (address == source.address) &&
           (data    == source.data)    &&
           (write   == source.write)   &&
           (strb    == source.strb)    &&
           (prot    == source.prot)    &&
           (resp    == source.resp);
  endfunction

endclass

`endif // VALAKHILYA_APB_UVM_VIP_MASTER_TRANSACTION_GUARD
