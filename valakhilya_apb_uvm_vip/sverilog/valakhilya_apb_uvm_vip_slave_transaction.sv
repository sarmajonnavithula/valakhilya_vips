// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_apb_uvm_vip_slave_transaction.sv
// Purpose : the answer a slave gives, and the record of what it gave.
// Version : 3.0.1

// ONE ANSWER ON THE BUS
// =========================================================================
//
// The slave side of a transfer. It serves two purposes and they are worth
// keeping apart:
//
//   the plan     in reactive mode a response sequence objects this class to
//                say what the slave should answer: the data, the delay before
//                pready and whether the answer is an error
//
//   the record   a slave monitor publishes this class to describe what the
//                answering side actually did, including the wait states that
//                were measured rather than planned
//
// pready_delay is the random field that matters here. It is constrained
// between the two limits the slave configuration holds, so the requirement
// that a slave may delay pready is met by configuration and not by a new
// class. The limits are copied in with set_delay_range before the item is
// randomized; a sequence that forgets to call it still gets a legal delay,
// because the fields start at the configuration defaults.
//
// inject_error is not random. It is a bit a sequence states, and only the
// error sequence states it. The reason is reproducibility: an error that
// appears because the solver chose it cannot be reproduced from a seed that
// no longer exists, and an error a test asked for by name can. The default
// constraint c_slverr_off holds the bit at zero, and the one sequence that
// wants an error turns that constraint off.
//
// =========================================================================
`ifndef VALAKHILYA_APB_UVM_VIP_SLAVE_TRANSACTION_GUARD
`define VALAKHILYA_APB_UVM_VIP_SLAVE_TRANSACTION_GUARD

class valakhilya_apb_uvm_vip_slave_transaction extends uvm_sequence_item;

  // ---- what the slave is asked or reports --------------------------------

  // Address of the sampled or requested transfer.
  rand bit [31:0] address;

  // Read data to return on a read; write data on a write.
  rand bit [31:0] data;

  // Direction of the transfer.
  rand bit write;

  // Byte strobes of the transfer, APB4 only.
  rand bit [3:0] strb;

  // Protection attributes of the transfer, APB4 only.
  rand bit [2:0] prot;

  // Extra access-phase cycles before pready rises. This is the field the
  // requirement about delays to pready in slave mode is met by.
  rand int unsigned pready_delay;

  // Asks for an error response on this transfer. Not random: see the note at
  // the top of the file. Only the error sequence sets it.
  rand bit inject_error;

  // ---- set from the configuration or from the bus ------------------------

  // Bounds copied from slave_configuration by set_delay_range. They start at
  // zero and three so that an item used before the copy still randomizes.
  int unsigned min_pready_delay;
  int unsigned max_pready_delay;

  // Response actually driven.
  valakhilya_apb_uvm_vip_transfer_response resp;

  // Wait cycles measured on the bus by the monitor.
  int unsigned wait_cycles;

  // Setup start and completion edge, as reported by the monitor.
  time begin_time;
  time end_time;

  // Protocol version of the agent that produced or answered the item.
  valakhilya_apb_uvm_vip_apb_version version;

  `uvm_object_utils_begin(valakhilya_apb_uvm_vip_slave_transaction)
    `uvm_field_int(address,      UVM_ALL_ON)
    `uvm_field_int(data,         UVM_ALL_ON)
    `uvm_field_int(write,        UVM_ALL_ON)
    `uvm_field_int(strb,         UVM_ALL_ON)
    `uvm_field_int(prot,         UVM_ALL_ON)
    `uvm_field_int(pready_delay, UVM_ALL_ON)
    `uvm_field_int(inject_error, UVM_ALL_ON)
    `uvm_field_enum(valakhilya_apb_uvm_vip_transfer_response, resp, UVM_ALL_ON)
    `uvm_field_int(wait_cycles,  UVM_ALL_ON)
    `uvm_field_enum(valakhilya_apb_uvm_vip_apb_version, version, UVM_ALL_ON)
  `uvm_object_utils_end

  // ---- constraints -------------------------------------------------------

  // The delay stays inside the range the configuration allows. A slave that
  // answered faster or slower than its configuration says would make the
  // delay coverage describe a design that is not the one under test.
  constraint c_delay {
    pready_delay inside {[min_pready_delay : max_pready_delay]};
  }

  // No error unless a sequence asks for one. This is what makes every error
  // in a regression reproducible.
  constraint c_slverr_off {
    inject_error == 1'b0;
  }

  // A transfer moves at least one byte, exactly as on the master side.
  constraint c_strb {
    strb != 4'b0000;
  }

  // ---- construction ------------------------------------------------------

  function new(string name = "slave_transaction");
    super.new(name);
    address          = 32'h0000_0000;
    data             = 32'h0000_0000;
    write            = 1'b0;
    strb             = 4'b1111;
    prot             = 3'b000;
    pready_delay     = 0;
    inject_error     = 1'b0;
    min_pready_delay = 0;
    max_pready_delay = 3;
    resp             = APB_OKAY;
    wait_cycles      = 0;
    begin_time       = 0;
    end_time         = 0;
    version          = APB4;
  endfunction

  // ---- helpers -----------------------------------------------------------

  // Copies the two limits from the configuration. Called before the item is
  // randomized, so the constraint c_delay has real bounds to work with.
  function void set_delay_range(int unsigned lo, int unsigned hi);
    min_pready_delay = lo;
    max_pready_delay = hi;
  endfunction

  // True when the answer carried SLVERR.
  function bit is_error();
    return (resp == APB_SLVERR);
  endfunction

  // One line naming the direction, the address, the data, the delay and the
  // response, so a log line is enough to identify the answer.
  virtual function string convert2string();
    string direction_name;
    direction_name = (write == 1'b1) ? "WRITE" : "READ";
    return $sformatf("%s addr=0x%08h data=0x%08h delay=%0d resp=%s waits=%0d",
                     direction_name, address, data, pready_delay, resp.name(), wait_cycles);
  endfunction

  // Deep copy of the fields a slave item carries.
  virtual function void do_copy(uvm_object rhs);
    valakhilya_apb_uvm_vip_slave_transaction source;
    super.do_copy(rhs);
    if (!$cast(source, rhs)) begin
      return;
    end
    address          = source.address;
    data             = source.data;
    write            = source.write;
    strb             = source.strb;
    prot             = source.prot;
    pready_delay     = source.pready_delay;
    inject_error     = source.inject_error;
    min_pready_delay = source.min_pready_delay;
    max_pready_delay = source.max_pready_delay;
    resp             = source.resp;
    wait_cycles      = source.wait_cycles;
    version          = source.version;
  endfunction

endclass

`endif // VALAKHILYA_APB_UVM_VIP_SLAVE_TRANSACTION_GUARD
