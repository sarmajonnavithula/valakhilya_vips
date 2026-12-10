// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_apb_uvm_vip_master_driver.sv
// Purpose : master driver.
// Version : 3.0.1

// HOW THE MASTER DRIVER WORKS
// =========================================================================
//
// 1. Reset gate.
//    The run phase begins by waiting for presetn to rise, and it does not
//    take a sequence item before it does. Nothing is driven while reset is
//    low: psel, penable and pwrite are held low and paddr and pwdata at zero,
//    which is the idle state of the bus and not a special reset state.
//    Waiting here rather than inside the transfer path means a sequence that
//    starts with the reset still asserted is simply served late, and never
//    contends with the reset.
//
// 2. Item fetch.
//    Once reset is released the driver takes one item at a time from the
//    sequencer with get_next_item. One item is one transfer: the driver never
//    splits an item and never merges two. Pipelining is deliberately absent,
//    because APB offers no way to overlap two transfers, and a driver that
//    accepted a second item early would have nowhere to keep it without
//    silently changing the timing the sequence asked for.
//
// 3. Idle gap.
//    Before the setup phase the driver idles for a number of cycles drawn
//    uniformly between min_idle_cycles and max_idle_cycles, both taken from
//    the configuration. The gap is what creates the psel-low period between
//    transfers, so the idle path of the design is exercised rather than
//    assumed. Setting both to zero produces back-to-back transfers, which is
//    the other case worth testing.
//
// 4. Setup phase.
//    The driver raises psel, sets pwrite, paddr, pwdata, pstrb and pprot from
//    the item, and leaves penable low. The payload is valid in this cycle and
//    stays valid until the transfer completes; this is the one cycle in which
//    a slave learns that a transfer is addressed to it. The phase lasts
//    exactly one clock. A slave that raises pready here is behaving
//    illegally, and that is reported rather than obeyed.
//
// 5. Access phase.
//    On the next cycle penable rises and the driver samples pready on every
//    rising edge. Each cycle in which pready is low is one wait state,
//    counted and written back into the item so that coverage can measure it.
//    The driver does not time out here: the hang is detected by the monitor,
//    from the threshold the item itself carries in pready_timeout_cycles, so
//    that the two do not disagree about how long a transfer took.
//
// 6. Response capture.
//    In the cycle where pready is high the driver samples prdata and pslverr,
//    copies them into the item, maps pslverr onto APB_OKAY or APB_SLVERR and
//    completes the item. Everything the sequence sees about the transfer is
//    set here, in one place, so a response sequence and a library sequence
//    observe the bus identically.
//
// 7. Reset in mid-transfer.
//    presetn is sampled in the access loop as well as before the transfer. If
//    it falls, the transfer is abandoned: the pins return to their idle
//    values, the item is completed with APB_OKAY so that no sequence can hang
//    waiting, and a warning is issued. The transfer is not published to the
//    analysis port, because it never completed, so the scoreboard never
//    expects data for it.
//
// 8. End-of-run accounting.
//    The check phase reports any transfer abandoned because of reset. A non-
//    zero count in a run that was not a reset test means the reset arrived
//    while the bus was busy, which is a test-sequencing fault rather than a
//    design fault.
//
// =========================================================================
`ifndef VALAKHILYA_APB_UVM_VIP_MASTER_DRIVER_GUARD
`define VALAKHILYA_APB_UVM_VIP_MASTER_DRIVER_GUARD

class valakhilya_apb_uvm_vip_master_driver
    extends uvm_driver #(valakhilya_apb_uvm_vip_master_transaction);

  `uvm_component_utils(valakhilya_apb_uvm_vip_master_driver) // factory registration

  // Configuration of the owning agent, fetched in the build phase.
  valakhilya_apb_uvm_vip_master_configuration configuration;

  // Interface handle. Every pin access goes through master_clocking_block, so a
  // drive and a sample are separated by the one time unit of skew and never
  // race the edge.
  virtual valakhilya_apb_uvm_vip_interface vif;

  // High while presetn is low. A transfer is never started in this state.
  bit in_reset;

  // Set for the duration of an abandoned transfer, so a reader of the class can
  // tell "this transfer is being dropped" from "no transfer is running".
  bit abort_transfer;

  // Cycles drawn for the idle gap before the next transfer.
  int unsigned idle_cycles;

  // Transfers abandoned because presetn fell in their access phase. Reported
  // once, in check_phase, because a reset in the middle of a transfer is
  // invisible in the pass/fail of the run: the item is completed so no
  // sequence hangs, and the transfer is never published.
  int unsigned num_abandoned_transfers;

  // Items taken from the sequencer and driven. Counted where the item is taken,
  // so that a report of zero means the stimulus never reached the bus rather
  // than that the counter was never wired up.
  int unsigned num_items_driven;
  int unsigned num_items_deferred;

  function new(string name = "valakhilya_apb_uvm_vip_master_driver",
               uvm_component parent = null);
    super.new(name, parent);
    configuration            = null;
    vif                      = null;
    in_reset                 = 1'b1;
    abort_transfer           = 1'b0;
    idle_cycles              = 0;
    num_abandoned_transfers  = 0;
    num_items_driven         = 0;
    num_items_deferred       = 0;
  endfunction : new

  // ---- 1. reset gate -------------------------------------------------------

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (uvm_config_db #(valakhilya_apb_uvm_vip_master_configuration)::get(
            this, "", "configuration", configuration) == 0) begin
      `uvm_fatal("MASTER_DRIVER",
                 "[VALAKHILYA_APB_UVM_VIP_MESSAGE_CONFIGURATION_0001] neither master_configuration nor slave_configuration is set for %m")
    end
    if (uvm_config_db #(virtual valakhilya_apb_uvm_vip_interface)::get(
            this, "", "vif", vif) == 0) begin
      `uvm_fatal("MASTER_DRIVER",
                 "no interface handle was supplied to the master driver of %m")
    end
    // The configuration refuses values the bus cannot carry. Calling it here
    // means a bad setting stops the run at time zero rather than at the first
    // transfer that depends on it.
    configuration.check_config();
  endfunction : build_phase

  // Constructor, build phase, then the run loop. Nothing is taken from the
  // sequencer until apply_reset has returned, so a sequence that starts with
  // the reset still asserted is served late rather than contended with.
  virtual task run_phase(uvm_phase phase);
    super.run_phase(phase);
    apply_reset();
    `uvm_info("MASTER_DRIVER",
              "[VALAKHILYA_APB_UVM_VIP_MESSAGE_MASTER_DRIVER_0001] master driver for %m released from reset; waiting for items",
              UVM_LOW)
    forever begin
      seq_item_port.get_next_item(req);
      num_items_driven = num_items_driven + 1;
      // The item as it arrives from the sequence. Printed at UVM_HIGH, which
      // is the example's default level: one line per transfer, written before
      // a pin moves, so that the log says what was asked for and the trace
      // says what the wires did. Between them a fault is a disagreement
      // between two printed lines rather than a wave to be inspected.
      `uvm_info("MASTER_DRIVER",
                $sformatf("[VALAKHILYA_APB_UVM_VIP_MESSAGE_MASTER_DRIVER_0007] item received: %s",
                          req.convert2string()), UVM_HIGH)
      // A reset that began while the driver was waiting for an item is dealt
      // with here, before any pin moves.
      // An item that arrives while reset is asserted is legal: the reset test
      // pulses presetn in the middle of a sequence and the sequence carries on.
      // The transfer is deferred and then driven, so this is a fact about the
      // run, not a fault in it (D-115).
      if (in_reset) begin
        num_items_deferred = num_items_deferred + 1;
        `uvm_info("MASTER_DRIVER",
                  "[VALAKHILYA_APB_UVM_VIP_MESSAGE_MASTER_DRIVER_0005] item received while presetn is low; transfer deferred until reset is released",
                  UVM_MEDIUM)
        apply_reset();
      end
      drive_transfer(req);
      // A sequence that is waiting for its item back gets it. The register
      // front door is the one that is: it starts an item and calls
      // get_response, and an item_done() with no argument leaves it blocked
      // for ever, which is a hang with no failure attached to it.
      if (req.response_required) seq_item_port.item_done(req);
      else                       seq_item_port.item_done();
    end
  endtask : run_phase

  // Drive the idle state of the bus and hold it until presetn is high. The
  // idle state is not a reset state: the pins carry the values an unselected
  // bus carries, which is what the design sees between transfers all run long.
  virtual task apply_reset();
    in_reset       = 1'b1;
    abort_transfer = 1'b0;
    vif.master_clocking_block.psel    <= 1'b0;
    vif.master_clocking_block.penable <= 1'b0;
    vif.master_clocking_block.pwrite  <= 1'b0;
    vif.master_clocking_block.paddr   <= '0;
    vif.master_clocking_block.pwdata  <= '0;
    vif.master_clocking_block.pstrb   <= '0;
    vif.master_clocking_block.pprot   <= '0;
    wait (vif.presetn === 1'b1);
    @(vif.master_clocking_block);
    in_reset = 1'b0;
  endtask : apply_reset

  // ---- 2. item fetch, 3. idle gap -----------------------------------------

  // One item, one transfer. The prepare_request callback runs first, so a test
  // can rewrite the address, data, strobe or protection of the item before a
  // single pin moves; the address is then masked, because the bus the agent
  // was given decides how many bits exist and no callback may widen it.
  virtual task drive_transfer(valakhilya_apb_uvm_vip_master_transaction transfer);
    uvm_callback_iter #(valakhilya_apb_uvm_vip_master_driver,
                        valakhilya_apb_uvm_vip_master_driver_callback) iterator;
    valakhilya_apb_uvm_vip_master_driver_callback handler;
    bit allowed;

`ifdef VALAKHILYA_APB_UVM_VIP_CALLBACKS_ENABLE
    `uvm_do_callbacks(valakhilya_apb_uvm_vip_master_driver,
                      valakhilya_apb_uvm_vip_master_driver_callback,
                      prepare_request(transfer))
`endif

    transfer.address_mask = configuration.get_address_mask();
    transfer.address      = transfer.address & transfer.address_mask;
    transfer.version      = configuration.apb_version;
    transfer.wait_cycles  = 0;

    // before_setup_phase may veto the transfer. Any registered callback that
    // returns 0 refuses it: a veto is not outvoted by a later callback that
    // would have allowed it, because a callback that says "do not drive this"
    // is stating a fact about the design under test, not a preference.
    allowed = 1'b1;
`ifdef VALAKHILYA_APB_UVM_VIP_CALLBACKS_ENABLE
    iterator = new(this);
    handler = iterator.first();
    while (handler != null) begin
      if (handler.before_setup_phase(transfer) == 1'b0) begin
        allowed = 1'b0;
      end
      handler = iterator.next();
    end
`endif
    if (!allowed) begin
      `uvm_info("MASTER_DRIVER",
                $sformatf("transfer to address 0x%08h dropped by before_setup_phase",
                          transfer.address), UVM_MEDIUM)
      return;
    end

    drive_idle();
    drive_setup(transfer);
    drive_access(transfer);
  endtask : drive_transfer
  // The gap between two transfers. The payload pins are left exactly as the
  // completed transfer left them: APB says the payload is valid until the
  // transfer completes, and there is no rule about what follows, so the one
  // value that must never appear here is a payload zeroed at the same time as
  // a setup phase begins. Only psel and penable are released.
  //
  // At least one cycle of psel low is always inserted, whatever the idle bound
  // draws. Without it a back-to-back transfer starts on the same clocking
  // event as the teardown of the one before, both drives are non-blocking
  // assignments to the same variable in one time step, and which one wins is a
  // scheduling question rather than a protocol one. A slave that sees psel
  // never fall cannot close the transfer it just answered.
  virtual task drive_idle();
    idle_cycles = $urandom_range(configuration.max_idle_cycles,
                                 configuration.min_idle_cycles);
    vif.master_clocking_block.psel    <= 1'b0;
    vif.master_clocking_block.penable <= 1'b0;
    repeat (idle_cycles + 1) @(vif.master_clocking_block);
  endtask : drive_idle

  // ---- 4. setup phase -----------------------------------------------------

  // One clock with psel high and penable low. pstrb and pprot carry the item
  // only in an APB4 build; in APB3 they are held at zero, because a pin the
  // protocol does not define must not carry a value that means something.
  virtual task drive_setup(valakhilya_apb_uvm_vip_master_transaction transfer);
    uvm_callback_iter #(valakhilya_apb_uvm_vip_master_driver,
                        valakhilya_apb_uvm_vip_master_driver_callback) iterator;
    valakhilya_apb_uvm_vip_master_driver_callback handler;

    vif.master_clocking_block.psel    <= 1'b1;
    vif.master_clocking_block.penable <= 1'b0;
    vif.master_clocking_block.pwrite  <= transfer.write;
    vif.master_clocking_block.paddr   <= transfer.address & transfer.address_mask;
    vif.master_clocking_block.pwdata  <= transfer.write ? transfer.data : '0;
    vif.master_clocking_block.pstrb   <= (transfer.write && configuration.uses_apb4_pins()) ? transfer.strb : '0;
    vif.master_clocking_block.pprot   <= configuration.uses_apb4_pins() ? transfer.prot : '0;

    `uvm_info("MASTER_DRIVER",
              $sformatf("[VALAKHILYA_APB_UVM_VIP_MESSAGE_MASTER_DRIVER_0008] setup phase driven: psel=1 penable=0 pwrite=%b paddr=0x%08h pwdata=0x%08h pstrb=0x%0h",
                        transfer.write, transfer.address & transfer.address_mask,
                        transfer.write ? transfer.data : 32'h0,
                        (transfer.write && configuration.uses_apb4_pins()) ? transfer.strb : 4'h0),
              UVM_HIGH)

    // An item that asks for more than the build allows is brought down to the
    // ceiling and told so. The value is assigned by a sequence, not randomized,
    // so the constraint on it does not apply and this is the only place the
    // ceiling can be kept.
    if (transfer.pready_timeout_cycles > `VALAKHILYA_APB_UVM_VIP_PREADY_TIMEOUT_CYCLES_MAX) begin
      `uvm_error("MASTER_DRIVER",
                 $sformatf("the transfer at 0x%08h asks for a pready timeout of %0d cycles, above the build ceiling of %0d; the ceiling is used",
                           transfer.address, transfer.pready_timeout_cycles,
                           `VALAKHILYA_APB_UVM_VIP_PREADY_TIMEOUT_CYCLES_MAX))
      transfer.pready_timeout_cycles = `VALAKHILYA_APB_UVM_VIP_PREADY_TIMEOUT_CYCLES_MAX;
    end

    // wait_state_count decides how many access-phase cycles this transfer will
    // wait before the monitor calls it hung. It is asked once, here, and the
    // answer is written back into the item so the monitor and the driver read
    // one number. Each registered callback may raise or lower the bound and the
    // last one asked wins, which is the order UVM's own iterator returns.
`ifdef VALAKHILYA_APB_UVM_VIP_CALLBACKS_ENABLE
    iterator = new(this);
    handler = iterator.first();
    while (handler != null) begin
      transfer.pready_timeout_cycles = handler.wait_state_count(transfer);
      handler = iterator.next();
    end
`endif

    @(vif.master_clocking_block);
    if (vif.master_clocking_block.pready === 1'b1) begin
      `uvm_error("MASTER_DRIVER",
                 "[VALAKHILYA_APB_UVM_VIP_MESSAGE_MASTER_DRIVER_0003] pready sampled high during the setup phase: the slave accepted a transfer it was never offered")
    end
  endtask : drive_setup

  // ---- 5. access phase, 6. response capture -------------------------------

  // penable rises and stays high for as long as the slave holds pready low.
  // The driver counts the wait states, writes the count into the item, and
  // enforces the item's pready_timeout_cycles: it is the only component that
  // holds both the threshold and the count. A timeout is a hang, so it is
  // reported as UVM_FATAL at the transfer rather than left to the test's
  // timeout, which names no transfer and no reason.
  virtual task drive_access(valakhilya_apb_uvm_vip_master_transaction transfer);
    transfer.begin_time = $time;
    vif.master_clocking_block.penable <= 1'b1;
    forever begin
      @(vif.master_clocking_block);
      // ---- 7. reset in mid-transfer ----
      if (vif.master_clocking_block.presetn !== 1'b1) begin
        abandon_transfer_now(transfer);
        return;
      end
      if (vif.master_clocking_block.pready === 1'b1) begin
        sample_response(transfer);
        break;
      end
      transfer.wait_cycles = transfer.wait_cycles + 1;
      // The hang check lives here because this is the only component that has
      // both the item and the cycle count. It used to live in the monitor,
      // which builds its own transfer objects and therefore never saw the
      // threshold the sequence set: every transfer was checked against zero,
      // which means never, and a design that stopped answering held the test
      // at the timeout instead of failing at the transfer. The threshold, its
      // default and its ceiling are unchanged.
      if (transfer.pready_timeout_cycles != 0 &&
          transfer.wait_cycles > transfer.pready_timeout_cycles) begin
        `uvm_fatal("MASTER_DRIVER",
                   $sformatf("[VALAKHILYA_APB_UVM_VIP_MESSAGE_MASTER_DRIVER_0010] the transfer at 0x%08h has held psel and penable high for %0d cycles with pready low, past the %0d this item allows; the bus is hung",
                             transfer.address, transfer.wait_cycles,
                             transfer.pready_timeout_cycles))
        vif.master_clocking_block.psel    <= 1'b0;
        vif.master_clocking_block.penable <= 1'b0;
        return;
      end
    end
    transfer.end_time = $time;
    `uvm_info("MASTER_DRIVER",
              $sformatf("[VALAKHILYA_APB_UVM_VIP_MESSAGE_MASTER_DRIVER_0009] transfer complete: %s at t=%0t after %0d wait cycle(s)",
                        transfer.convert2string(), $time, transfer.wait_cycles), UVM_HIGH)
    vif.master_clocking_block.psel    <= 1'b0;
    vif.master_clocking_block.penable <= 1'b0;
  endtask : drive_access

  // Everything the sequence learns about the transfer is decided here, in one
  // place, so a sequence sees the same item a monitor sees.
  virtual function void sample_response(valakhilya_apb_uvm_vip_master_transaction transfer);
    logic [31:0] captured;
    logic [31:0] replaced;
    uvm_callback_iter #(valakhilya_apb_uvm_vip_master_driver,
                        valakhilya_apb_uvm_vip_master_driver_callback) iterator;
    valakhilya_apb_uvm_vip_master_driver_callback handler;

    captured = vif.master_clocking_block.prdata;

    // The item arrives carrying what the test expected. If the pin contradicts
    // it, the two views of one transfer disagree and the warning says which one
    // was believed: the pin, because it is what the design did.
    if (vif.master_clocking_block.pslverr === 1'b1 && transfer.resp == APB_OKAY) begin
      `uvm_warning("MASTER_DRIVER",
                   $sformatf("[VALAKHILYA_APB_UVM_VIP_MESSAGE_MASTER_DRIVER_0004] pslverr returned with response APB_OKAY: address 0x%08h",
                             transfer.address))
    end
    transfer.resp = (vif.master_clocking_block.pslverr === 1'b1) ? APB_SLVERR : APB_OKAY;

    if (transfer.write == 1'b0) begin
      replaced = captured;
`ifdef VALAKHILYA_APB_UVM_VIP_CALLBACKS_ENABLE
      iterator = new(this);
      handler = iterator.first();
      while (handler != null) begin
        replaced = handler.substitute_read_data(replaced);
        handler = iterator.next();
      end
`endif
      if (replaced !== captured) begin
        // Printed at UVM_NONE so the substitution appears in every log: its
        // whole purpose is to make an otherwise invisible rewrite visible.
        `uvm_info("MASTER_DRIVER",
                  $sformatf("[VALAKHILYA_APB_UVM_VIP_MESSAGE_MASTER_DRIVER_0006] substitute_read_data callback replaced the captured value: address 0x%08h captured 0x%08h replaced 0x%08h",
                            transfer.address, captured, replaced), UVM_NONE)
      end
      transfer.data = replaced;
    end
  endfunction : sample_response

  // The transfer never completed, so the item is completed as OKAY and nothing
  // is published. The sequence is released rather than left waiting on a
  // transfer the bus has already forgotten.
  virtual function void abandon_transfer_now(valakhilya_apb_uvm_vip_master_transaction transfer);
    abort_transfer = 1'b1;
    `uvm_warning("MASTER_DRIVER",
                 $sformatf("[VALAKHILYA_APB_UVM_VIP_MESSAGE_MASTER_DRIVER_0002] transfer abandoned because presetn fell in its access phase: address 0x%08h direction %s data 0x%08h",
                           transfer.address,
                           transfer.write ? "WRITE" : "READ",
                           transfer.data))
`ifdef VALAKHILYA_APB_UVM_VIP_CALLBACKS_ENABLE
    `uvm_do_callbacks(valakhilya_apb_uvm_vip_master_driver,
                      valakhilya_apb_uvm_vip_master_driver_callback,
                      on_reset_during_transfer(transfer))
`endif
    vif.master_clocking_block.psel    <= 1'b0;
    vif.master_clocking_block.penable <= 1'b0;
    vif.master_clocking_block.paddr   <= '0;
    vif.master_clocking_block.pwdata  <= '0;
    transfer.resp = APB_OKAY;
    num_abandoned_transfers = num_abandoned_transfers + 1;
    in_reset       = 1'b1;
    abort_transfer = 1'b0;
  endfunction : abandon_transfer_now

  // ---- 8. end-of-run accounting -------------------------------------------

  virtual function void check_phase(uvm_phase phase);
    super.check_phase(phase);
    if (num_items_driven == 0) begin
      `uvm_error("MASTER_DRIVER",
                 $sformatf("%s drove no items: no sequence reached this driver during the run",
                           get_full_name()))
    end
    else begin
      `uvm_info("MASTER_DRIVER",
                $sformatf("%s drove %0d items, deferred %0d that arrived while reset was asserted",
                          get_full_name(), num_items_driven, num_items_deferred), UVM_LOW)
    end
    if (num_abandoned_transfers != 0) begin
      `uvm_warning("MASTER_DRIVER",
                   $sformatf("%0d transfers were abandoned because presetn fell in their access phase; in a run that was not a reset test the reset arrived while the bus was busy",
                             num_abandoned_transfers))
    end
  endfunction : check_phase

endclass : valakhilya_apb_uvm_vip_master_driver


`endif // VALAKHILYA_APB_UVM_VIP_MASTER_DRIVER_GUARD
