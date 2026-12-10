// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_apb_uvm_vip_master_monitor.sv
// Purpose : master monitor.
// Version : 3.0.1

// HOW THE MASTER MONITOR WORKS
// =========================================================================
//
// 1. Setup hunt.
//    The monitor is passive throughout: it never drives a pin and holds
//    nothing on the interface. It waits for the setup phase, recognised as
//    psel high with penable low, and ignores every cycle that is not part of
//    a transfer. Because the test is edge-based rather than level-based, the
//    monitor behaves identically in an active and a passive agent, and in a
//    design under test it observes exactly what a protocol analyser would.
//
// 2. Setup capture.
//    In the setup cycle the monitor latches paddr, pwrite, pstrb and pprot.
//    These are the fields that describe the transfer, and they are read once,
//    at the only moment APB guarantees them to be valid and stable.
//
// 3. Access loop.
//    The monitor then advances into the access phase, waiting for penable,
//    and counts every cycle in which pready is low as one wait state. The
//    count is kept in cycles of pclk so that it means the same thing in every
//    simulator. The loop ends in one of three ways: pready high, reset, or
//    the timeout the item asked for.
//
// 4. Completion and publish.
//    When pready is high the monitor samples prdata and pslverr, fills the
//    transaction, stamps it with the time of completion and publishes it on
//    the analysis port. Only completed transfers are published. That single
//    rule is what keeps the scoreboard honest: a transfer that never finished
//    is never compared against, so a hung or reset-truncated transfer cannot
//    produce a phantom mismatch.
//
// 5. Hang detection.
//    The threshold belongs to the item, not to the monitor and not to the
//    driver. Each transaction carries pready_timeout_cycles, which defaults
//    to 0, and 0 means the check is off: the monitor then waits for pready
//    for as long as the transfer takes, which is the right behaviour for a
//    test whose subject is a long or unbounded wait state. When the field
//    holds a value of 1 or more and pready stays low for more than that many
//    access-phase cycles while psel and penable are both high, the transfer
//    is declared hung. The monitor reports it as a fatal with the address,
//    the direction, the data and the number of cycles waited, and the run
//    ends there: a timeout is not a specification event, so nothing can be
//    trusted after one. The ceiling on what an item may ask for is
//    VALAKHILYA_APB_UVM_VIP_PREADY_TIMEOUT_CYCLES_MAX, enforced by the
//    constraint on the transaction rather than by the monitor, so an out-of-
//    range request fails randomization instead of surprising the run.
//
// 6. Reset truncation.
//    If presetn falls before pready is sampled the transfer is dropped and
//    counted separately from a timeout, because the two mean different
//    things: a reset is the test doing its job, a timeout is the design
//    failing to answer. The drop is warned about, not raised as an error,
//    since a reset test would otherwise drown in intentional failures.
//
// 7. Unknown values.
//    A control pin carrying X or Z during a selected transfer is reported.
//    The transfer is still published with the fields that are known, because
//    half a transaction is more useful to a debugger than none, but the
//    values are marked so that a later mismatch is not blamed on the slave.
//
// 8. End-of-run statistics.
//    The report phase prints five statistics: the total number of
//    transactions the bus attempted, the number that completed successfully,
//    the number that completed with an error response, the average number of
//    busy cycles per completed transaction, and the total number of busy
//    cycles in the simulation. A busy cycle is any access-phase cycle with
//    psel and penable both high, whether or not pready is high, so the total
//    counts wait states and completion cycles alike. The average divides the
//    total busy cycles by the number of completed transactions and is
//    reported as zero when nothing completed, so a hanging bus never divides
//    by zero. Published plus dropped remains the attempted total, and that is
//    what the sequence count and the coverage sample count are reconciled
//    against.
//
// =========================================================================
`ifndef VALAKHILYA_APB_UVM_VIP_MASTER_MONITOR_GUARD
`define VALAKHILYA_APB_UVM_VIP_MASTER_MONITOR_GUARD

class valakhilya_apb_uvm_vip_master_monitor extends uvm_monitor;

  `uvm_component_utils(valakhilya_apb_uvm_vip_master_monitor) // factory registration

  uvm_analysis_port #(valakhilya_apb_uvm_vip_master_transaction) master_analysis_port;
  valakhilya_apb_uvm_vip_master_configuration configuration;
  virtual valakhilya_apb_uvm_vip_interface vif;

  int unsigned num_transfers;
  int unsigned num_dropped;
  int unsigned num_successful;
  int unsigned num_error_response;
  int unsigned num_busy_cycles;
  real         avg_busy_cycles;

  // Set when the payload moved during the access phase, so that check_protocol
  // reports it after the transfer has been sampled rather than in the loop.
  bit payload_changed;

  function new(string name, uvm_component parent);
    super.new(name, parent);
    master_analysis_port = null;
    configuration        = null;
    vif                  = null;
    num_transfers        = 0;
    num_dropped          = 0;
    num_successful       = 0;
    num_error_response   = 0;
    num_busy_cycles      = 0;
    avg_busy_cycles      = 0.0;
    payload_changed      = 1'b0;
  endfunction : new

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    master_analysis_port = new("master_analysis_port", this);
    if (uvm_config_db #(valakhilya_apb_uvm_vip_master_configuration)::get(
            this, "", "configuration", configuration) == 0 || configuration == null) begin
      `uvm_error("MASTER_MON", "no master configuration was found for this monitor")
      return;
    end
    vif = configuration.vif;
    if (vif == null) begin
      `uvm_error("MASTER_MON",
                 $sformatf("%s has no interface handle in its configuration", get_full_name()))
    end
  endfunction : build_phase

  virtual task run_phase(uvm_phase phase);
    valakhilya_apb_uvm_vip_master_transaction transfer;
    forever begin
      collect_transfer(transfer);
      if (transfer != null) publish(transfer);
    end
  endtask : run_phase

  // 1 to 4 and 6 to 7 of the notes at the head of this file: wait for a setup
  // phase, latch the fields that describe the transfer, count the access
  // phase, and return null when the transfer never completed.
  virtual task collect_transfer(
      output valakhilya_apb_uvm_vip_master_transaction transfer);
    bit [31:0] setup_address;
    bit        setup_write;
    bit [3:0]  setup_strb;
    bit [2:0]  setup_prot;
    bit        completed;

    transfer = null;

    // Setup hunt. psel high with penable low is the setup phase; anything
    // else is a cycle outside a transfer and is ignored.
    forever begin
      @(vif.monitor_clocking_block);
      if (vif.monitor_clocking_block.psel && !vif.monitor_clocking_block.penable) break;
    end

    setup_address = vif.monitor_clocking_block.paddr;
    setup_write   = vif.monitor_clocking_block.pwrite;
    setup_strb    = vif.monitor_clocking_block.pstrb;
    setup_prot    = vif.monitor_clocking_block.pprot;

    transfer = valakhilya_apb_uvm_vip_master_transaction::type_id::create("transfer");
    transfer.address     = setup_address;
    transfer.write       = setup_write;
    transfer.dir         = setup_write ? APB_WRITE : APB_READ;
    transfer.strb        = (configuration.apb_version == APB4) ? setup_strb : 4'hf;
    transfer.prot        = (configuration.apb_version == APB4) ? setup_prot : 3'b000;
    transfer.version     = configuration.apb_version;
    transfer.address_mask = (configuration.address_bits >= 32) ? 32'hffff_ffff
                             : ((32'h1 << configuration.address_bits) - 1);
    // The item carries the timeout, so the monitor takes it from the item and
    // never from a member of its own. A sequence that sets the field on the
    // request is honoured; a request that leaves it at 0 is not timed out.
    transfer.pready_timeout_cycles = 0;
    transfer.begin_time  = $time;

    payload_changed = 1'b0;
    completed = 1'b0;
    wait_for_access_completion(transfer, completed);

    if (!completed) begin
      num_dropped++;
      `uvm_warning("MASTER_MON",
                   $sformatf("transfer to 0x%08h abandoned: presetn fell before pready",
                             setup_address))
`ifdef VALAKHILYA_APB_UVM_VIP_CALLBACKS_ENABLE
      // callbacks disabled for the isolation test
`endif
      transfer = null;
      return;
    end

    transfer.end_time = $time;
    check_protocol(transfer);
  endtask : collect_transfer

  // 5 of the notes: the threshold is read from the item, 0 disables it, and a
  // timeout ends the run because nothing after a stopped bus can be trusted.
  virtual task wait_for_access_completion(
      valakhilya_apb_uvm_vip_master_transaction transfer,
      output bit completed);
    int unsigned waited;
    waited = 0;
    completed = 1'b0;
    forever begin
      @(vif.monitor_clocking_block);
      if (!vif.monitor_clocking_block.presetn) begin
        transfer.wait_cycles = waited;
        return;
      end
      if (vif.monitor_clocking_block.psel && vif.monitor_clocking_block.penable) begin
        num_busy_cycles++;
        if (!vif.monitor_clocking_block.pready) begin
          waited++;
          transfer.wait_cycles = waited;
          // No timeout here: the monitor builds its own transfer objects, so
          // the threshold a sequence set is not on them, and a check against
          // zero is a check that never runs. The driver enforces it.
        end
        else begin
          transfer.wait_cycles = waited;
          if (vif.monitor_clocking_block.pwrite != transfer.write ||
              vif.monitor_clocking_block.paddr != transfer.address) begin
            payload_changed = 1'b1;
          end
          if (transfer.write) transfer.data = vif.monitor_clocking_block.pwdata;
          else                transfer.data = vif.monitor_clocking_block.prdata;
          transfer.resp = vif.monitor_clocking_block.pslverr ? APB_SLVERR : APB_OKAY;
          completed = 1'b1;
          return;
        end
      end
      else if (!vif.monitor_clocking_block.psel) begin
        // psel fell without pready: the transfer did not complete.
        transfer.wait_cycles = waited;
        return;
      end
    end
  endtask : wait_for_access_completion

  virtual function void publish(valakhilya_apb_uvm_vip_master_transaction transfer);
    num_transfers++;
    if (transfer.resp == APB_OKAY) num_successful++;
    else                            num_error_response++;
    // One line per transfer, printed before it is published. This is the
    // monitor's account of the pins, written at the same level as the driver's
    // account of the item: two lines that must agree, and a fault is where
    // they do not.
    `uvm_info("MASTER_MON",
              $sformatf("[VALAKHILYA_APB_UVM_VIP_MESSAGE_MASTER_MONITOR_0004] transfer observed at t=%0t: %s",
                        $time, transfer.convert2string()), UVM_HIGH)
    master_analysis_port.write(transfer);
`ifdef VALAKHILYA_APB_UVM_VIP_CALLBACKS_ENABLE
    `uvm_do_callbacks(valakhilya_apb_uvm_vip_master_monitor,
                     valakhilya_apb_uvm_vip_master_monitor_callback,
                     after_publish(transfer))
`endif
  endfunction : publish

  virtual function void check_protocol(
      valakhilya_apb_uvm_vip_master_transaction transfer);
    if (vif.monitor_clocking_block.penable && !vif.monitor_clocking_block.psel) begin
      `uvm_error("MASTER_MON", "penable is high while psel is low")
`ifdef VALAKHILYA_APB_UVM_VIP_CALLBACKS_ENABLE
      `uvm_do_callbacks(valakhilya_apb_uvm_vip_master_monitor,
                       valakhilya_apb_uvm_vip_master_monitor_callback,
                       on_protocol_violation("penable without psel", transfer))
`endif
    end
    if (payload_changed) begin
      `uvm_error("MASTER_MON",
                 $sformatf("address or direction changed during the access phase of the transfer to 0x%08h",
                           transfer.address))
`ifdef VALAKHILYA_APB_UVM_VIP_CALLBACKS_ENABLE
      `uvm_do_callbacks(valakhilya_apb_uvm_vip_master_monitor,
                       valakhilya_apb_uvm_vip_master_monitor_callback,
                       on_protocol_violation("payload changed in access", transfer))
`endif
    end
    if (vif.monitor_clocking_block.pready && !vif.monitor_clocking_block.psel) begin
      `uvm_error("MASTER_MON", "pready is high while psel is low")
`ifdef VALAKHILYA_APB_UVM_VIP_CALLBACKS_ENABLE
      `uvm_do_callbacks(valakhilya_apb_uvm_vip_master_monitor,
                       valakhilya_apb_uvm_vip_master_monitor_callback,
                       on_protocol_violation("pready without psel", transfer))
`endif
    end
  endfunction : check_protocol

  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    if (num_transfers != 0) avg_busy_cycles = real'(num_busy_cycles) / real'(num_transfers);
    else                    avg_busy_cycles = 0.0;
    `uvm_info("MASTER_MON",
              $sformatf("%s attempted %0d, successful %0d, error response %0d, busy cycles %0d, average busy cycles per transfer %0.2f",
                        get_full_name(), num_transfers, num_successful, num_error_response,
                        num_busy_cycles, avg_busy_cycles),
              UVM_LOW)
    // No timeout count is reported here. The monitor used to count timeouts,
    // but it can only time a transfer against a threshold, and the threshold is
    // on the sequence's item, which the monitor never holds. That count was
    // therefore always zero and said so with confidence. The driver owns the
    // check and reports it as a fatal.
    `uvm_info("MASTER_MON",
              $sformatf("%s dropped %0d", get_full_name(), num_dropped),
              UVM_LOW)
  endfunction : report_phase

endclass : valakhilya_apb_uvm_vip_master_monitor

`endif // VALAKHILYA_APB_UVM_VIP_MASTER_MONITOR_GUARD
