// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_ral_test.sv
// Purpose : the register layer, used the way a user's test uses it.
// Version : 3.0.1

// THE REGISTER LAYER, FRONT DOOR
// =========================================================================
//
// Every access in this test goes through the register model: uvm_reg::write and
// uvm_reg::read build an item, the adapter turns it into a bus transfer, the
// master driver puts it on the pins, and the predictor updates the mirror from
// what the bus actually carried. Nothing here calls a sequence directly, so a
// pass means the model, the adapter, the predictor and the bus agree.
//
// The read-only window is included on purpose. A model that is only ever asked
// about writable storage hides a wrong read-only expectation; the derived value
// the design returns is exactly the kind of thing that is easy to get wrong and
// impossible to notice.
//
// =========================================================================

`ifndef VALAKHILYA_RAL_TEST_GUARD
`define VALAKHILYA_RAL_TEST_GUARD

class valakhilya_ral_test extends valakhilya_base_test;

  `uvm_component_utils(valakhilya_ral_test)

  function new(string name = "valakhilya_ral_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction : new

  virtual function bit ral_enabled();
    return 1'b1;
  endfunction : ral_enabled

  // One front-door write followed by one front-door read, through the model.
  virtual task check_register(uvm_reg_addr_t offset, uvm_reg_data_t value, string what);
    uvm_reg       rg;
    uvm_reg_data_t readback;
    uvm_status_e   status;

    rg = ral_model.default_map.get_reg_by_offset(offset);
    if (rg == null) begin
      `uvm_error("RAL_TEST",
                 $sformatf("the register model has no register at 0x%08h; %s cannot be checked",
                           offset, what))
      return;
    end

    rg.write(status, value, UVM_FRONTDOOR);
    if (status != UVM_IS_OK) begin
      `uvm_error("RAL_TEST",
                 $sformatf("the front-door write of 0x%08h to 0x%08h returned status %s",
                           value, offset, status.name()))
      return;
    end

    rg.read(status, readback, UVM_FRONTDOOR);
    if (status != UVM_IS_OK) begin
      `uvm_error("RAL_TEST",
                 $sformatf("the front-door read of 0x%08h returned status %s",
                           offset, status.name()))
      return;
    end

    if (readback !== value) begin
      `uvm_error("RAL_TEST",
                 $sformatf("%s at 0x%08h: wrote 0x%08h, read 0x%08h",
                           what, offset, value, readback))
    end
    else begin
      `uvm_info("RAL_TEST",
                $sformatf("%s at 0x%08h: 0x%08h written and read back", what, offset, value), UVM_LOW)
    end
  endtask : check_register

  // A read-only word, compared against the value the model computes from the
  // address, which is the same expression the design uses.
  virtual task check_read_only(uvm_reg_addr_t offset);
    uvm_reg        rg;
    uvm_reg_data_t readback;
    uvm_reg_data_t expected;
    uvm_status_e   status;

    rg = ral_model.default_map.get_reg_by_offset(offset);
    if (rg == null) begin
      `uvm_error("RAL_TEST",
                 $sformatf("the register model has no register at 0x%08h", offset))
      return;
    end

    rg.read(status, readback, UVM_FRONTDOOR);
    if (status != UVM_IS_OK) begin
      `uvm_error("RAL_TEST",
                 $sformatf("the front-door read of 0x%08h returned status %s",
                           offset, status.name()))
      return;
    end

    expected = valakhilya_example_ral_block::read_only_value(offset);
    if (readback !== expected) begin
      `uvm_error("RAL_TEST",
                 $sformatf("read-only word at 0x%08h: the design returned 0x%08h, the value derived from the address is 0x%08h",
                           offset, readback, expected))
    end
    else begin
      `uvm_info("RAL_TEST",
                $sformatf("read-only word at 0x%08h: 0x%08h, as derived from the address", offset, readback), UVM_LOW)
    end
  endtask : check_read_only

  virtual task run_test_body();
    // The first and last writable words, so that the whole window is bracketed
    // rather than one address in the middle of it.
    check_register(12'h000, 32'hCAFE_F00D, "first read-write word");
    check_register(12'h004, 32'h1234_5678, "second read-write word");
    check_register(12'h7F8, 32'hA5A5_5A5A, "last read-write word before the slow address");
    check_register(12'h7FC, 32'hDEAD_10CC, "the slow read-write word");

    // Two read-only words, at the two ends of their window.
    check_read_only(12'h800);
    check_read_only(12'h83C);
  endtask : run_test_body

endclass : valakhilya_ral_test

`endif // VALAKHILYA_RAL_TEST_GUARD
