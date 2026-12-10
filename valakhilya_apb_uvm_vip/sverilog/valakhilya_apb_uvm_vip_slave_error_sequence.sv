// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_apb_uvm_vip_slave_error_sequence.sv
// Purpose : the response sequence of a reactive slave; injects SLVERR.
// Version : 3.0.1
`ifndef VALAKHILYA_APB_UVM_VIP_SLAVE_ERROR_SEQUENCE_GUARD
`define VALAKHILYA_APB_UVM_VIP_SLAVE_ERROR_SEQUENCE_GUARD

class valakhilya_apb_uvm_vip_slave_error_sequence
    extends uvm_sequence #(valakhilya_apb_uvm_vip_slave_transaction);

  `uvm_object_utils(valakhilya_apb_uvm_vip_slave_error_sequence)

  int unsigned num_errors;
  int unsigned num_transfers;
  bit [31:0]   error_addresses[$];
  int unsigned pready_delay_min;
  int unsigned pready_delay_max;
  int unsigned error_count;

  `uvm_declare_p_sequencer(valakhilya_apb_uvm_vip_slave_sequencer)

  function new(string name = "slave_error_sequence");
    super.new(name);
    num_errors       = 1;
    num_transfers    = 0;
    pready_delay_min = 32'hffff_ffff;
    pready_delay_max = 32'hffff_ffff;
    error_count      = 0;
  endfunction : new

  virtual task body();
    int unsigned served;
    served = 0;
    forever begin
      valakhilya_apb_uvm_vip_slave_transaction transfer;
      if (num_transfers != 0 && served >= num_transfers) break;
      transfer = valakhilya_apb_uvm_vip_slave_transaction::type_id::create("transfer");
      if (!transfer.randomize()) begin
        `uvm_fatal("SLAVE_ERR_SEQ", "the response item could not be randomized")
      end
      // The error decision is taken here and carried on the item, not driven
      // as a pin: the driver then raises pslverr from the item, so the
      // transaction and the pins agree and the monitor can report a response
      // that was asked for rather than one that merely happened.
      transfer.inject_error = select_error(transfer.address);
      if (transfer.inject_error) error_count++;
      set_delay(transfer);
      start_item(transfer);
      finish_item(transfer);
      served++;
    end
  endtask : body

  virtual function bit select_error(bit [31:0] address);
    if (error_addresses.size() != 0) begin
      foreach (error_addresses[i]) if (error_addresses[i] == address) return 1'b1;
      return 1'b0;
    end
    return (error_count < num_errors);
  endfunction : select_error

  virtual function void set_delay(valakhilya_apb_uvm_vip_slave_transaction transfer);
    int unsigned lo;
    int unsigned hi;
    lo = pready_delay_min;
    hi = pready_delay_max;
    if (lo == 32'hffff_ffff || hi == 32'hffff_ffff) begin
      if (p_sequencer != null && p_sequencer.configuration != null) begin
        lo = p_sequencer.configuration.min_pready_delay;
        hi = p_sequencer.configuration.max_pready_delay;
      end
      else begin
        lo = 0;
        hi = 0;
      end
    end
    if (lo > hi) hi = lo;
    transfer.pready_delay     = $urandom_range(lo, hi);
    transfer.min_pready_delay = lo;
    transfer.max_pready_delay = hi;
  endfunction : set_delay

  // A sequence has no phases, so the check that the requested number of
  // errors was driven runs at the end of its own body rather than in a
  // check_phase it cannot have.
  virtual task post_body();
    super.post_body();
    if (error_count != num_errors) begin
      `uvm_error("SLAVE_ERR_SEQ",
                 $sformatf("%0d errors were driven and %0d were asked for",
                           error_count, num_errors))
    end
  endtask : post_body

endclass : valakhilya_apb_uvm_vip_slave_error_sequence

`endif // VALAKHILYA_APB_UVM_VIP_SLAVE_ERROR_SEQUENCE_GUARD
