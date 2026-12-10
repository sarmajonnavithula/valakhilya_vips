// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_wait_state_test.sv
// Purpose : every wait-state setting the design can insert, one after another.
// Version : 3.0.1

`ifndef VALAKHILYA_WAIT_STATE_TEST_GUARD
`define VALAKHILYA_WAIT_STATE_TEST_GUARD

class valakhilya_wait_state_test extends valakhilya_base_test;

  `uvm_component_utils(valakhilya_wait_state_test)

  function new(string name = "valakhilya_wait_state_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction : new

  virtual task run_test_body();
    valakhilya_apb_uvm_vip_write_sequence write_seq;
    valakhilya_apb_uvm_vip_read_sequence  read_seq;
    bit [31:0] actual;

    // Zero wait states first, then every other setting the design offers.
    for (int unsigned waits = 0; waits < 16; waits++) begin
      control.wait_states = waits[3:0];
      `uvm_info("TEST", $sformatf("wait_states = %0d", waits), UVM_MEDIUM)

      write_seq = valakhilya_apb_uvm_vip_write_sequence::type_id::create("write_seq");
      if (!write_seq.randomize() with { num_transactions == 4;
                                        addr_min == 32'h0000_0600;
                                        addr_max == 32'h0000_06F0; }) begin
        `uvm_fatal("TEST", "the write sequence could not be randomized")
      end
      write_seq.start(env.master_agt[0].sequencer);

      read_seq = valakhilya_apb_uvm_vip_read_sequence::type_id::create("read_seq");
      read_seq.expected_en = 1'b0;
      if (!read_seq.randomize() with { num_transactions == 4;
                                       addr_min == 32'h0000_0600;
                                       addr_max == 32'h0000_06F0; }) begin
        `uvm_fatal("TEST", "the read sequence could not be randomized")
      end
      read_seq.start(env.master_agt[0].sequencer);

      if (read_seq.num_mismatch != 0) begin
        `uvm_error("TEST", $sformatf("wait_states = %0d produced %0d mismatches", waits, read_seq.num_mismatch))
      end
    end
  endtask : run_test_body

endclass : valakhilya_wait_state_test

`endif // VALAKHILYA_WAIT_STATE_TEST_GUARD
