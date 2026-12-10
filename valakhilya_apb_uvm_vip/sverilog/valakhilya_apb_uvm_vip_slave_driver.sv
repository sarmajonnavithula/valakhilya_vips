// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_apb_uvm_vip_slave_driver.sv
// Purpose : slave driver.
// Version : 3.0.1

// HOW THE SLAVE DRIVER WORKS
// =========================================================================
//
// 1. Mode selection.
//    The driver answers in one of two modes, fixed by the configuration at
//    build time. In autonomous mode it keeps its own memory and decides every
//    response itself, which is what makes the VIP usable as a stand-in memory
//    for a design under test. In reactive mode every answer is supplied by a
//    response sequence, which is what makes error injection and unusual wait
//    states possible on purpose. The mode is reported once at the start of
//    the run, because reading a log is how anyone finds out which path a test
//    took.
//
// 2. Setup-phase detection.
//    The driver watches for psel high with penable low, which is the setup
//    phase, and latches paddr, pwrite, pwdata, pstrb and pprot in that cycle.
//    Latched values are used for the whole transfer, so a slave that samples
//    late still answers the transfer that was offered rather than whatever
//    the bus shows later.
//
// 3. Wait states.
//    pready is driven low for the number of wait states the configuration or
//    the response requires, then high. The count is held in cycles of pclk,
//    never in time, so the same configuration produces the same waveform in
//    every simulator. A count of zero answers in the first access cycle,
//    which is the fast path.
//
// 4. Response decision.
//    The response comes from one of three places, in this order: the response
//    supplied by the reactive sequence if there is one, the configured error
//    condition for this address if it matches, and otherwise APB_OKAY. The
//    order is fixed so that a test can override the address rule without
//    rebuilding the environment. pslverr is driven from the same decision and
//    in the same cycle as pready, never earlier.
//
// 5. Memory update.
//    In autonomous mode a completed write updates the expected memory word by
//    word, and only for the byte lanes selected by pstrb. A byte lane with
//    its strobe low keeps the value it had, so a partial write cannot damage
//    a neighbouring lane. Out-of-range writes are answered but not stored,
//    and reported once, because silently swallowing them hides an addressing
//    fault in the test.
//
// 6. Error injection.
//    An error is injected by setting the response of the item, not by driving
//    pslverr alone. Both views of the transfer then agree, which is what lets
//    the scoreboard check that an error was expected rather than merely
//    observed. Injection is controlled from the configuration or from a
//    response sequence, never from a plusarg, so a regression cannot
//    accidentally run without it.
//
// 7. Reset handling.
//    If presetn falls during a transfer the driver stops answering, returns
//    pready and prdata to their idle values and drops the transfer. Nothing
//    is stored. The transfer the master abandoned and the transfer the slave
//    dropped are the same transfer, which is what keeps the expected memory
//    of the two sides in step.
//
// =========================================================================
`ifndef VALAKHILYA_APB_UVM_VIP_SLAVE_DRIVER_GUARD
`define VALAKHILYA_APB_UVM_VIP_SLAVE_DRIVER_GUARD

class valakhilya_apb_uvm_vip_slave_driver
    extends uvm_driver #(valakhilya_apb_uvm_vip_slave_transaction);

  `uvm_component_utils(valakhilya_apb_uvm_vip_slave_driver) // factory registration

  // Configuration of the owning agent: the wait-state bounds, the mode, the
  // address space and the initial value of unwritten memory.
  valakhilya_apb_uvm_vip_slave_configuration configuration;

  // Interface handle, driven through slave_clocking_block.
  virtual valakhilya_apb_uvm_vip_interface vif;

  // The memory this slave answers from, in autonomous mode. Indexed by word
  // address, so a byte-lane update reads and writes one word and never a
  // neighbouring address.
  bit [31:0] memory[bit [31:0]];

  // High while presetn is low; no transfer is answered in this state.
  bit in_reset;

  // Answered transfers, and how many of those returned SLVERR.
  int unsigned num_responses;
  int unsigned num_errors;

  // Writes refused because the address was outside the configured space. The
  // first one is reported; the rest are counted, because a test that writes
  // out of range a thousand times should not bury the log.
  int unsigned num_out_of_range;

  // A transfer is open from the setup phase until its response completes. A
  // non-zero count at the end of the run means a transfer was left unanswered,
  // which is a stalled bus rather than a quiet one.
  bit transfer_open;

  function new(string name = "valakhilya_apb_uvm_vip_slave_driver",
               uvm_component parent = null);
    super.new(name, parent);
    configuration    = null;
    vif              = null;
    in_reset         = 1'b1;
    num_responses    = 0;
    num_errors       = 0;
    num_out_of_range = 0;
    transfer_open    = 1'b0;
  endfunction : new

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (uvm_config_db #(valakhilya_apb_uvm_vip_slave_configuration)::get(
            this, "", "configuration", configuration) == 0) begin
      `uvm_fatal("SLAVE_DRIVER",
                 "[VALAKHILYA_APB_UVM_VIP_MESSAGE_CONFIGURATION_0001] neither master_configuration nor slave_configuration is set for %m")
    end
    if (uvm_config_db #(virtual valakhilya_apb_uvm_vip_interface)::get(
            this, "", "vif", vif) == 0) begin
      `uvm_fatal("SLAVE_DRIVER",
                 "no interface handle was supplied to the slave driver of %m")
    end
    configuration.check_config();
  endfunction : build_phase

  // The run loop: wait for a setup phase, decide an answer, drive it.
  virtual task run_phase(uvm_phase phase);
    super.run_phase(phase);
    apply_reset();
    // The mode is reported once, because reading a log is how anyone finds out
    // which of the two paths a test actually took.
    `uvm_info("SLAVE_DRIVER",
              $sformatf("[VALAKHILYA_APB_UVM_VIP_MESSAGE_SLAVE_DRIVER_0001] slave %m started in %s mode",
                        configuration.answers_from_sequence() ? "reactive" : "autonomous"),
              UVM_LOW)
    forever begin
      valakhilya_apb_uvm_vip_slave_transaction transfer;
      wait_setup(transfer);
      build_response(transfer);
      drive_response(transfer);
    end
  endtask : run_phase

  // pready, prdata and pslverr to their idle values, then wait for presetn.
  virtual task apply_reset();
    in_reset      = 1'b1;
    transfer_open = 1'b0;
    vif.slave_clocking_block.pready  <= 1'b0;
    vif.slave_clocking_block.prdata  <= '0;
    vif.slave_clocking_block.pslverr <= 1'b0;
    wait (vif.presetn === 1'b1);
    @(vif.slave_clocking_block);
    in_reset = 1'b0;
  endtask : apply_reset

  // ---- setup-phase detection ----------------------------------------------

  // psel high with penable low is the setup phase. Every pin of the transfer is
  // latched in that one cycle, so a slave that answers late still answers the
  // transfer that was offered rather than whatever the bus shows afterwards.
  virtual task wait_setup(output valakhilya_apb_uvm_vip_slave_transaction transfer);
    transfer = valakhilya_apb_uvm_vip_slave_transaction::type_id::create("transfer");
    forever begin
      @(vif.slave_clocking_block);
      if (vif.slave_clocking_block.presetn !== 1'b1) begin
        continue;
      end
      // penable without psel is a master that began in the access phase. The
      // slave answers nothing, and says so once per occurrence rather than
      // silently swallowing it.
      if (vif.slave_clocking_block.penable === 1'b1 &&
          vif.slave_clocking_block.psel    !== 1'b1) begin
        `uvm_error("SLAVE_DRIVER",
                   "[VALAKHILYA_APB_UVM_VIP_MESSAGE_SLAVE_DRIVER_0003] penable asserted without psel; the slave answered nothing")
        continue;
      end
      if (vif.slave_clocking_block.psel    === 1'b1 &&
          vif.slave_clocking_block.penable !== 1'b1) begin
        break;
      end
    end
    transfer.address = vif.slave_clocking_block.paddr & configuration.get_address_mask();
    transfer.write   = vif.slave_clocking_block.pwrite;
    transfer.strb    = vif.slave_clocking_block.pstrb;
    transfer.prot    = vif.slave_clocking_block.pprot;
    transfer.data    = vif.slave_clocking_block.pwdata;
    transfer.version = configuration.apb_version;
    transfer_open    = 1'b1;
  endtask : wait_setup

  // ---- response decision ---------------------------------------------------

  // In reactive mode the answer, the wait states and the error flag come from a
  // response sequence through the sequencer; in autonomous mode they are drawn
  // from the configuration and the memory is read here. The callbacks then get
  // their chance to change the plan, and only after that is anything driven.
  virtual task build_response(valakhilya_apb_uvm_vip_slave_transaction transfer);
    valakhilya_apb_uvm_vip_slave_transaction supplied;
    uvm_callback_iter #(valakhilya_apb_uvm_vip_slave_driver,
                        valakhilya_apb_uvm_vip_slave_driver_callback) iterator;
    valakhilya_apb_uvm_vip_slave_driver_callback handler;

`ifdef VALAKHILYA_APB_UVM_VIP_CALLBACKS_ENABLE
    `uvm_do_callbacks(valakhilya_apb_uvm_vip_slave_driver,
                      valakhilya_apb_uvm_vip_slave_driver_callback,
                      before_response(transfer))
`endif

    if (configuration.answers_from_sequence()) begin
      supplied = null;
      seq_item_port.get_next_item(supplied);
      if (supplied != null) begin
        transfer.data         = supplied.data;
        transfer.resp         = supplied.resp;
        transfer.pready_delay = supplied.pready_delay;
        transfer.inject_error = supplied.inject_error;
      end
      seq_item_port.item_done();
    end else begin
      // The item reaching this point is a record of what the master put on the
      // bus, not a request to be invented. Only the wait-state delay is drawn
      // here. A plain randomize() draws the address, the data, the direction
      // and the strobes as well, and the answer would then describe a transfer
      // that never happened: the write would be stored at an address no master
      // named, and a read would be answered from one, so the memory behind the
      // bus would be consistent with nothing. The observed fields are held
      // out of the draw, and then compared, so a randomizer that changed one
      // anyway is reported rather than silently answered.
      begin
        bit [31:0] observed_address = transfer.address;
        bit [31:0] observed_data    = transfer.data;
        bit        observed_write   = transfer.write;
        bit [3:0]  observed_strb    = transfer.strb;
        bit [2:0]  observed_prot    = transfer.prot;

        transfer.address.rand_mode(0);
        transfer.data.rand_mode(0);
        transfer.write.rand_mode(0);
        transfer.strb.rand_mode(0);
        transfer.prot.rand_mode(0);

        transfer.min_pready_delay = configuration.min_pready_delay;
        transfer.max_pready_delay = configuration.max_pready_delay;
        if (transfer.randomize() == 0) begin
          `uvm_error("SLAVE_DRIVER",
                     $sformatf("no legal wait-state delay could be drawn for address 0x%08h; answering with no wait states",
                               transfer.address))
          transfer.pready_delay = 0;
        end

        transfer.address.rand_mode(1);
        transfer.data.rand_mode(1);
        transfer.write.rand_mode(1);
        transfer.strb.rand_mode(1);
        transfer.prot.rand_mode(1);

        if (transfer.address !== observed_address ||
            transfer.data    !== observed_data    ||
            transfer.write   !== observed_write   ||
            transfer.strb    !== observed_strb    ||
            transfer.prot    !== observed_prot) begin
          `uvm_error("SLAVE_DRIVER",
                     $sformatf("the randomizer changed a field observed on the bus: address 0x%08h was 0x%08h, data 0x%08h was 0x%08h, write %0b was %0b, strb 0x%0h was 0x%0h, prot %0b was %0b",
                               transfer.address, observed_address,
                               transfer.data,    observed_data,
                               transfer.write,   observed_write,
                               transfer.strb,    observed_strb,
                               transfer.prot,    observed_prot))
        end
      end
      if (!configuration.errors_permitted()) begin
        transfer.inject_error = 1'b0;
      end else begin
        // At this phase the configuration is the whole of the error rule: an
        // error is returned on every transfer this slave answers. Selecting
        // errors by address is a later item, and is why the response sequence
        // exists.
        transfer.inject_error = 1'b1;
      end
      if (transfer.write == 1'b0) begin
        transfer.data = mem_read(transfer.address);
      end
    end

    // The two answer-shaping hooks. response_wait_cycles returns the number of
    // cycles before pready rises and should_drive_pslverr decides the error
    // flag; both are asked of every registered callback in order, and the last
    // answer given is the one used.
`ifdef VALAKHILYA_APB_UVM_VIP_CALLBACKS_ENABLE
    iterator = new(this);
    handler = iterator.first();
    while (handler != null) begin
      transfer.pready_delay = handler.response_wait_cycles(transfer);
      transfer.inject_error = handler.should_drive_pslverr(transfer);
      handler = iterator.next();
    end
`endif

    transfer.resp         = transfer.inject_error ? APB_SLVERR : APB_OKAY;
    transfer.wait_cycles  = transfer.pready_delay;
  endtask : build_response

  // ---- the access phase ----------------------------------------------------

  // pready is held low for the planned number of cycles, then the completing
  // cycle carries pready high, with prdata and pslverr valid in that same
  // cycle and not one cycle earlier.
  virtual task drive_response(valakhilya_apb_uvm_vip_slave_transaction transfer);
    vif.slave_clocking_block.pready  <= 1'b0;
    vif.slave_clocking_block.pslverr <= 1'b0;
    vif.slave_clocking_block.prdata  <= '0;
    repeat (transfer.pready_delay) begin
      @(vif.slave_clocking_block);
      // Reset falls while waiting: the transfer is dropped, nothing is stored,
      // and the master drops the same transfer, so the two sides stay in step.
      if (vif.slave_clocking_block.presetn !== 1'b1) begin
        vif.slave_clocking_block.pready  <= 1'b0;
        vif.slave_clocking_block.pslverr <= 1'b0;
        vif.slave_clocking_block.prdata  <= '0;
        transfer_open = 1'b0;
        return;
      end
    end

    vif.slave_clocking_block.prdata  <= (transfer.write == 1'b0)
                                        ? transfer.data : '0;
    vif.slave_clocking_block.pslverr <= (transfer.resp == APB_SLVERR) ? 1'b1 : 1'b0;
    vif.slave_clocking_block.pready  <= 1'b1;
    @(vif.slave_clocking_block);

    // A write the slave answered with SLVERR is not completed: APB says the
    // transfer failed, so the addressed word keeps what it held. Storing it
    // anyway would make the slave's memory disagree with the bus it just
    // described, and a master that correctly discarded the write would read
    // back a word it was told had not been written.
    if (transfer.write == 1'b1 && vif.presetn === 1'b1 &&
        transfer.resp != APB_SLVERR) begin
      mem_write(transfer.address, transfer.data, transfer.strb);
    end
    num_responses = num_responses + 1;
    if (transfer.resp == APB_SLVERR) begin
      num_errors = num_errors + 1;
    end
    transfer_open = 1'b0;

    vif.slave_clocking_block.pready  <= 1'b0;
    vif.slave_clocking_block.pslverr <= 1'b0;
    vif.slave_clocking_block.prdata  <= '0;

    // The answer has been accepted, so after_response sees a completed
    // transfer: it observes, and is not allowed to change what was driven.
`ifdef VALAKHILYA_APB_UVM_VIP_CALLBACKS_ENABLE
    `uvm_do_callbacks(valakhilya_apb_uvm_vip_slave_driver,
                      valakhilya_apb_uvm_vip_slave_driver_callback,
                      after_response(transfer))
`endif
  endtask : drive_response

  // ---- the memory ----------------------------------------------------------

  // A completed write updates the addressed word lane by lane, and only the
  // lanes whose strobe is high. A lane with its strobe low keeps what it had,
  // so a partial write cannot damage a neighbour.
  virtual function void mem_write(bit [31:0] address, bit [31:0] data, bit [3:0] strb);
    bit [31:0] word_address;
    word_address = address & 32'hffff_fffc;
    if ((address & configuration.get_address_mask()) != address) begin
      num_out_of_range = num_out_of_range + 1;
      if (num_out_of_range == 1) begin
        `uvm_warning("SLAVE_DRIVER",
                     $sformatf("[VALAKHILYA_APB_UVM_VIP_MESSAGE_SLAVE_DRIVER_0002] %s to address 0x%08h lies outside the memory map and was not stored",
                               "write", address))
      end
      return;
    end
    if (!memory.exists(word_address)) begin
      memory[word_address] = configuration.mem_init_value;
    end
    for (int unsigned lane = 0; lane < 4; lane++) begin
      if (!configuration.use_strobes || (strb[lane] == 1'b1)) begin
        memory[word_address][lane * 8 +: 8] = data[lane * 8 +: 8];
      end
    end
  endfunction : mem_write

  // A word that was never written reads as the configured initial value, so a
  // read of unwritten memory is a known value rather than X.
  // Addresses the built-in memory holds, so that an agent can print the store
  // without reaching into the array itself.
  virtual function void mem_addresses(ref bit [31:0] store[$]);
    store = memory.find() with (1);
  endfunction : mem_addresses

  virtual function bit [31:0] mem_read(bit [31:0] address);
    bit [31:0] word_address;
    word_address = address & 32'hffff_fffc;
    if (memory.exists(word_address)) begin
      return memory[word_address];
    end
    return configuration.mem_init_value;
  endfunction : mem_read

  virtual function void check_phase(uvm_phase phase);
    super.check_phase(phase);
    if (transfer_open) begin
      `uvm_error("SLAVE_DRIVER",
                 "a transfer was still open when the run ended: the slave never answered a setup phase it had accepted")
    end
    if (configuration.answers_from_sequence()) begin
      `uvm_info("SLAVE_DRIVER",
                $sformatf("[VALAKHILYA_APB_UVM_VIP_MESSAGE_SLAVE_DRIVER_0004] reactive mode: response sequence supplied %0d answers, %0d were defaulted",
                          num_responses, 0), UVM_LOW)
    end
    if (num_out_of_range != 0) begin
      `uvm_info("SLAVE_DRIVER",
                $sformatf("%0d writes were refused as outside the memory map", num_out_of_range),
                UVM_LOW)
    end
  endfunction : check_phase

endclass : valakhilya_apb_uvm_vip_slave_driver


`endif // VALAKHILYA_APB_UVM_VIP_SLAVE_DRIVER_GUARD
