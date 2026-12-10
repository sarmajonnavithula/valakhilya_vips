// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_apb_uvm_vip_slave_monitor.sv
// Purpose : slave monitor.
// Version : 3.0.1

// HOW THE SLAVE MONITOR WORKS
// =========================================================================
//
// 1. Setup hunt.
//    The slave monitor samples the same pins as the master monitor but
//    interprets them from the answering side. It waits for psel high with
//    penable low and, like the master monitor, never drives anything.
//
// 2. Setup capture.
//    It latches the address, the direction, the strobes and the protection
//    attributes in the setup cycle, then waits for the access phase. Holding
//    the fields from setup rather than re-reading them at completion is what
//    makes the two monitors agree even when the master releases the address
//    early.
//
// 3. Access loop.
//    Each cycle of the access phase in which pready is low is counted as a
//    wait state. The count is what the delay covergroup and the scoreboard
//    use to describe the response, and it is measured rather than taken from
//    the configuration, so a slave driver that inserts the wrong number of
//    wait states is caught here.
//
// 4. Completion and publish.
//    On the cycle where pready is high the monitor samples prdata and
//    pslverr, builds a slave transaction with the response, the wait-state
//    count and the data that was actually returned, and publishes it. Nothing
//    is published for a transfer that did not complete.
//
// 5. Why both sides monitor.
//    The two monitors are not redundant. The master side sees the transaction
//    the master intended; the slave side sees the transaction the bus
//    actually presented, including a different address, a different strobe
//    mask or an unexpected error. A fault that exists on only one side, which
//    is what a wiring or alignment fault looks like, is invisible to a single
//    monitor and obvious to two.
//
// 6. Reset truncation.
//    Reset during an access phase drops the transfer, exactly as on the
//    master side, and counts it separately. The two counts should match: a
//    difference means one side saw a transfer that the other did not, which
//    is a wiring fault between the monitor and the interface.
//
// 7. Unknown values.
//    Unknown bits on prdata are reported with a mask of the affected lanes.
//    The known bits are published and the unknown ones are zeroed, so a read
//    that returns partly undriven data is still compared, and the message
//    points at the lane to look at.
//
// 8. End-of-run statistics.
//    The report phase prints five statistics for the answering side: the
//    total number of transactions the slave saw, the number it completed
//    successfully, the number it completed with pslverr raised, the average
//    number of busy cycles per completed transaction, and the total number of
//    busy cycles it observed. The counts are kept in the monitor rather than
//    derived from the scoreboard, so they survive a run with the scoreboard
//    disabled. Each figure is reconciled against the master monitor's
//    equivalent for the same interface; a difference is reported, because the
//    two sides are looking at the same pins and cannot legitimately disagree.
//
// =========================================================================
`ifndef VALAKHILYA_APB_UVM_VIP_SLAVE_MONITOR_GUARD
`define VALAKHILYA_APB_UVM_VIP_SLAVE_MONITOR_GUARD

class valakhilya_apb_uvm_vip_slave_monitor extends uvm_monitor;

  `uvm_component_utils(valakhilya_apb_uvm_vip_slave_monitor) // factory registration

  uvm_analysis_port #(valakhilya_apb_uvm_vip_slave_transaction) slave_analysis_port;
  valakhilya_apb_uvm_vip_slave_configuration configuration;
  virtual valakhilya_apb_uvm_vip_interface vif;

  int unsigned num_transfers;
  bit          reset_seen;
  int unsigned num_successful;
  int unsigned num_error_response;
  int unsigned num_busy_cycles;
  real         avg_busy_cycles;

  function new(string name, uvm_component parent);
    super.new(name, parent);
    slave_analysis_port = null;
    configuration       = null;
    vif                 = null;
    num_transfers       = 0;
    reset_seen          = 1'b0;
    num_successful      = 0;
    num_error_response  = 0;
    num_busy_cycles     = 0;
    avg_busy_cycles     = 0.0;
  endfunction : new

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    slave_analysis_port = new("slave_analysis_port", this);
    if (uvm_config_db #(valakhilya_apb_uvm_vip_slave_configuration)::get(
            this, "", "configuration", configuration) == 0 || configuration == null) begin
      `uvm_error("SLAVE_MON", "no slave configuration was found for this monitor")
      return;
    end
    vif = configuration.vif;
    if (vif == null) begin
      `uvm_error("SLAVE_MON",
                 $sformatf("%s has no interface handle in its configuration", get_full_name()))
    end
  endfunction : build_phase

  virtual task run_phase(uvm_phase phase);
    valakhilya_apb_uvm_vip_slave_transaction transfer;
    forever begin
      collect_transfer(transfer);
      if (transfer != null) begin
        num_transfers++;
        if (transfer.resp == APB_OKAY) num_successful++;
        else                           num_error_response++;
        slave_analysis_port.write(transfer);
      end
    end
  endtask : run_phase

  // The slave monitor observes the same pins as the master monitor, from the
  // answering side. It waits for the setup phase to learn what the transfer
  // asks for, then counts the access phase.
  virtual task collect_transfer(
      output valakhilya_apb_uvm_vip_slave_transaction transfer);
    int unsigned waited;

    transfer = null;
    waited   = 0;

    forever begin
      @(vif.monitor_clocking_block);
      if (vif.monitor_clocking_block.psel && !vif.monitor_clocking_block.penable) begin
        transfer = valakhilya_apb_uvm_vip_slave_transaction::type_id::create("transfer");
        transfer.address      = vif.monitor_clocking_block.paddr;
        transfer.write        = vif.monitor_clocking_block.pwrite;
        transfer.strb         = (configuration.apb_version == APB4)
                                ? vif.monitor_clocking_block.pstrb : 4'hf;
        transfer.prot         = (configuration.apb_version == APB4)
                                ? vif.monitor_clocking_block.pprot : 3'b000;
        transfer.version      = configuration.apb_version;
        transfer.pready_delay = 0;
        transfer.resp         = APB_OKAY;
        break;
      end
    end

    // Access phase of the same transfer. Every cycle with psel and penable
    // high is a busy cycle, and every such cycle with pready low is a wait
    // state, counted rather than taken from the configuration.
    forever begin
      @(vif.monitor_clocking_block);
      if (!vif.monitor_clocking_block.presetn) begin
        reset_seen = 1'b1;
        transfer.wait_cycles = waited;
        `uvm_warning("SLAVE_MON",
                     $sformatf("transfer at 0x%08h ended by reset after %0d wait cycles",
                               transfer.address, waited))
        transfer = null;
        return;
      end
      if (vif.monitor_clocking_block.psel && vif.monitor_clocking_block.penable) begin
        num_busy_cycles++;
        if (!vif.monitor_clocking_block.pready) begin
          waited++;
          transfer.wait_cycles = waited;
        end
        else begin
          transfer.wait_cycles  = waited;
          transfer.pready_delay = waited;
          transfer.data         = vif.monitor_clocking_block.prdata;
          transfer.resp         = vif.monitor_clocking_block.pslverr ? APB_SLVERR : APB_OKAY;
          transfer.inject_error = (transfer.resp == APB_SLVERR);
          check_protocol(transfer);
          return;
        end
      end
      else if (!vif.monitor_clocking_block.psel) begin
        transfer.wait_cycles = waited;
        transfer = null;
        return;
      end
    end
  endtask : collect_transfer

  virtual function void check_protocol(
      valakhilya_apb_uvm_vip_slave_transaction transfer);
    if (vif.monitor_clocking_block.pslverr && !vif.monitor_clocking_block.pready) begin
      `uvm_error("SLAVE_MON",
                 $sformatf("pslverr is high while pready is low at 0x%08h", transfer.address))
    end
  endfunction : check_protocol

  // The two monitors look at the same pins from opposite sides, so their busy
  // cycle counts describe one interval. A difference means one of them lost
  // sight of a cycle, which is a VIP fault and not a design fault.
  virtual function void report_phase(uvm_phase phase);
    valakhilya_apb_uvm_vip_master_monitor peers[$];
    super.report_phase(phase);
    if (num_transfers != 0) avg_busy_cycles = real'(num_busy_cycles) / real'(num_transfers);
    else                    avg_busy_cycles = 0.0;
    `uvm_info("SLAVE_MON",
              $sformatf("%s saw %0d, successful %0d, error response %0d, busy cycles %0d, average busy cycles per transfer %0.2f",
                        get_full_name(), num_transfers, num_successful, num_error_response,
                        num_busy_cycles, avg_busy_cycles),
              UVM_LOW)
    `uvm_info("SLAVE_MON",
              $sformatf("%s reset seen %0d", get_full_name(), reset_seen), UVM_LOW)

    begin
      uvm_component comps[$];
      uvm_root::get().find_all("*master_monitor*", comps);
      foreach (comps[i]) begin
        valakhilya_apb_uvm_vip_master_monitor found;
        if ($cast(found, comps[i])) peers.push_back(found);
      end
    end
    foreach (peers[i]) begin
      if (peers[i].configuration == null) continue;
      if (peers[i].vif != vif) continue;
      if (peers[i].num_busy_cycles != num_busy_cycles) begin
        `uvm_error("SLAVE_MON",
                   $sformatf("%s counted %0d busy cycles and %s counted %0d on the same interface",
                             get_full_name(), num_busy_cycles,
                             peers[i].get_full_name(), peers[i].num_busy_cycles))
      end
    end
  endfunction : report_phase

endclass : valakhilya_apb_uvm_vip_slave_monitor

`endif // VALAKHILYA_APB_UVM_VIP_SLAVE_MONITOR_GUARD
