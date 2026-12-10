// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_single_transfer_test.sv
// Purpose : one write and one read, as the smallest complete use of the VIP.
// Version : 3.0.1

`ifndef VALAKHILYA_SINGLE_TRANSFER_TEST_GUARD
`define VALAKHILYA_SINGLE_TRANSFER_TEST_GUARD

class valakhilya_single_transfer_test extends valakhilya_base_test;

  `uvm_component_utils(valakhilya_single_transfer_test)

  function new(string name = "valakhilya_single_transfer_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction : new

  virtual task run_test_body();
    valakhilya_apb_uvm_vip_write_sequence write_seq;
    valakhilya_apb_uvm_vip_read_sequence  read_seq;
    bit [31:0] actual;

    write_seq = valakhilya_apb_uvm_vip_write_sequence::type_id::create("write_seq");
    // The two switches are assigned, not constrained. They are configuration,
    // not traffic, and this simulator discards constructor defaults when it
    // randomizes a field declared rand (D-107).
    write_seq.fixed_addr_en = 1'b1;
    write_seq.fixed_data_en = 1'b1;
    if (!write_seq.randomize() with { num_transactions == 1;
                                      fixed_addr == 32'h0000_0040;
                                      fixed_data == 32'hCAFE_F00D; }) begin
      `uvm_fatal("TEST", "the write sequence could not be randomized")
    end
    write_seq.start(env.master_agt[0].sequencer);

    // The write is checked before its value is used as the expectation for the
    // read. A write that was refused or answered with an error means the word
    // was never stored, so a zero read afterwards is the correct behaviour of
    // the design and a fault of the test: it must not be reported as a read
    // that returned the wrong data.
    if (write_seq.last_resp != APB_OKAY) begin
      `uvm_error("TEST",
                 $sformatf("the write to 0x%08h of 0x%08h was answered with %s, so the value was never stored and the read below cannot be compared against it",
                           write_seq.last_addr, write_seq.last_data, write_seq.last_resp.name()))
    end

    read_seq = valakhilya_apb_uvm_vip_read_sequence::type_id::create("read_seq");
    read_seq.fixed_addr_en = 1'b1;
    read_seq.expected_en   = 1'b1;
    if (!read_seq.randomize() with { num_transactions == 1;
                                     fixed_addr == 32'h0000_0040;
                                     expected_data == 32'hCAFE_F00D; }) begin
      `uvm_fatal("TEST", "the read sequence could not be randomized")
    end
    read_seq.start(env.master_agt[0].sequencer);

    actual = read_seq.get_last_data();
    if (actual !== write_seq.last_data) begin
      `uvm_error("TEST",
                 $sformatf("the word at 0x%08h read 0x%08h; the write that preceded it stored 0x%08h",
                           write_seq.last_addr, actual, write_seq.last_data))
    end
  endtask : run_test_body

endclass : valakhilya_single_transfer_test

`endif // VALAKHILYA_SINGLE_TRANSFER_TEST_GUARD
