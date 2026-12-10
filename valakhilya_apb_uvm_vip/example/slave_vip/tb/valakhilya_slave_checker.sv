// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_slave_checker.sv
// Purpose : judges what the master design under test observed on the bus.
// Version : 3.0.1

// THE JUDGE
// =========================================================================
//
// The scoreboard of the master example asks whether the design answered what
// the VIP asked for. In the slave example the roles are reversed: the VIP is
// the slave and the design under test is the master, so the judge reads the
// master's own counters and asks whether the slave behaved as configured.
//
// Three questions, and each is a UVM error when the answer is wrong:
//
//   1. did every transfer complete?          completed_transfers != requested
//   2. did the slave insert the wait states it was configured to?  waits
//   3. did it return the data and the response it was told to?     data, error
//
// The checker reads the counters in check_phase, after the design has stopped
// and one cycle of grace has passed, so no counter is read mid-transfer.
// =========================================================================

`ifndef VALAKHILYA_SLAVE_CHECKER_GUARD
`define VALAKHILYA_SLAVE_CHECKER_GUARD

class valakhilya_slave_checker extends uvm_component;

  `uvm_component_utils(valakhilya_slave_checker)

  virtual valakhilya_slave_control_if control;

  // What the test asked the master to do, recorded here as well so that the
  // checker can name the request in a failure rather than only the result.
  int unsigned requested_transfers;
  int unsigned expected_waits;
  bit            expected_error;

  function new(string name = "valakhilya_slave_checker", uvm_component parent = null);
    super.new(name, parent);
  endfunction : new

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (uvm_config_db #(virtual valakhilya_slave_control_if)::get(
            this, "", "tb_control", control) == 0) begin
      `uvm_fatal("SLAVE_CHECK", "no control interface was found; tb_top sets it before run_test")
    end
  endfunction : build_phase

  // Called by the test after the run, so that the numbers in the failure are
  // the numbers that were requested.
  virtual function void record_request(int unsigned transfers,
                                       int unsigned waits,
                                       bit          error);
    requested_transfers = transfers;
    expected_waits      = waits;
    expected_error      = error;
  endfunction : record_request

  virtual function void check_phase(uvm_phase phase);
    super.check_phase(phase);

    `uvm_info("SLAVE_CHECK",
              $sformatf("master design completed %0d transfers, last wait %0d cycles, %0d wait, %0d data and %0d response mismatches",
                        control.completed_transfers, control.observed_wait_states,
                        control.wait_mismatch_count, control.data_mismatch_count,
                        control.error_mismatch_count), UVM_LOW)

    if (control.completed_transfers != requested_transfers) begin
      `uvm_error("SLAVE_CHECK",
                 $sformatf("the master design completed %0d of the %0d transfers it was asked to run",
                           control.completed_transfers, requested_transfers))
    end
    if (control.wait_mismatch_count != 0) begin
      `uvm_error("SLAVE_CHECK",
                 $sformatf("the slave inserted other wait states than the %0d it was configured for, on %0d transfers",
                           expected_waits, control.wait_mismatch_count))
    end
    if (control.data_mismatch_count != 0) begin
      `uvm_error("SLAVE_CHECK",
                 $sformatf("the slave returned other data than the master wrote, on %0d reads",
                           control.data_mismatch_count))
    end
    if (control.error_mismatch_count != 0) begin
      `uvm_error("SLAVE_CHECK",
                 $sformatf("the slave returned a response other than the %s the test expected, on %0d transfers",
                           expected_error ? "SLVERR" : "OKAY",
                           control.error_mismatch_count))
    end
  endfunction : check_phase

endclass : valakhilya_slave_checker

`endif // VALAKHILYA_SLAVE_CHECKER_GUARD
