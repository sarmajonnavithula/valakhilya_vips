// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_reset_recovery_sequence.sv
// Purpose : pulses reset during a live transfer, then proves the bus works again.
// Version : 3.0.1

// RESET DURING TRAFFIC
// =========================================================================
//
// Two sequences run at once: one issues a steady stream of writes, the other
// waits a few cycles and pulses reset through the interface. The traffic
// sequence is killed at the pulse, so nothing is expected of the transfers
// that were in flight.
//
// Afterwards the design is written and read once. Each register is cleared by
// reset, so the read must return the value just written and no other; a design
// that resumed an abandoned transfer would fail that check.
//
// =========================================================================

`ifndef VALAKHILYA_RESET_RECOVERY_SEQUENCE_GUARD
`define VALAKHILYA_RESET_RECOVERY_SEQUENCE_GUARD

class valakhilya_reset_recovery_sequence extends valakhilya_apb_uvm_vip_virtual_sequence_base;

  `uvm_object_utils(valakhilya_reset_recovery_sequence)

  rand int unsigned settle_cycles;

  constraint c_settle { settle_cycles inside {[2 : 40]}; }

  function new(string name = "valakhilya_reset_recovery_sequence");
    super.new(name);
  endfunction : new

  virtual task body();
    valakhilya_apb_uvm_vip_write_sequence traffic;
    bit [31:0] value;

    // The environment configuration, and through it the interface the reset is
    // driven through, is fetched by the base class from the sequencer it runs
    // on. A sequence is not a component, so the configuration database is not
    // the place to ask: its context argument is a component.
    if (environment_configuration == null) begin
      `uvm_fatal("RESET_SEQ", "the environment configuration was not given to the sequence")
      return;
    end

    traffic = valakhilya_apb_uvm_vip_write_sequence::type_id::create("traffic");
    if (!traffic.randomize() with { num_transactions == 1000;
                                    addr_min == 32'h0000_0000;
                                    addr_max == 32'h0000_0700; }) begin
      `uvm_fatal("RESET_SEQ", "the traffic sequence could not be randomized")
    end

    fork
      run_master_sequence(traffic, 0);
      begin
        repeat (settle_cycles) @(posedge environment_configuration.masters[0].vif.pclk);
        reset_bus();
        disable fork;
      end
    join

    // The design is cleared by the reset; one write and one read prove the bus
    // is usable again and the read returns the write and nothing older.
    value = $urandom();
    begin
      valakhilya_apb_uvm_vip_write_sequence one_write;
      one_write = valakhilya_apb_uvm_vip_write_sequence::type_id::create("one_write");
      // Assigned, never through an inline `local::` block: this simulator
      // accepts one and applies nothing, which is how a recovery write of a
      // random value became a write of zero to zero (D-105).
      one_write.num_transactions = 1;
      one_write.fixed_addr_en    = 1'b1;
      one_write.fixed_addr       = 32'h0000_0200;
      one_write.fixed_data_en    = 1'b1;
      one_write.fixed_data       = value;
      run_master_sequence(one_write, 0);
    end
    begin
      valakhilya_apb_uvm_vip_read_sequence one_read;
      one_read = valakhilya_apb_uvm_vip_read_sequence::type_id::create("one_read");
      one_read.num_transactions = 1;
      one_read.fixed_addr_en    = 1'b1;
      one_read.fixed_addr       = 32'h0000_0200;
      run_master_sequence(one_read, 0);
      // The read sequence keeps the last value it read, which is the value
      // this check compares with the one written after the reset.
      if (one_read.get_last_data() !== value) begin
        `uvm_error("RESET_SEQ",
                   $sformatf("after reset the word read 0x%08h, expected 0x%08h",
                             one_read.get_last_data(), value))
      end
    end
  endtask : body

endclass : valakhilya_reset_recovery_sequence

`endif // VALAKHILYA_RESET_RECOVERY_SEQUENCE_GUARD
