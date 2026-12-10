// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_slave_control_if.sv
// Purpose : the pins between a test and the master design under test.
// Version : 3.0.1

// THE CONTROL BUNDLE
// =========================================================================
//
// In the master example the design is the slave and the tests configure it
// through a control interface. Here the design is the master, so the control
// bundle is the other way round: the test tells the design what to do and
// reads back what the design observed. Nothing here touches the APB pins; the
// bundle is the test's hand on the design, and the design's evidence back to
// the test.
//
//   what the test sets       start, num_transfers, base_address,
//                            expected_wait_states, expect_error,
//                            partial_writes
//   what the design reports  done, completed_transfers, observed_wait_states,
//                            wait_mismatch_count, data_mismatch_count,
//                            error_mismatch_count
//
// =========================================================================

`ifndef VALAKHILYA_SLAVE_CONTROL_IF_GUARD
`define VALAKHILYA_SLAVE_CONTROL_IF_GUARD

interface valakhilya_slave_control_if;

  logic        start;
  int unsigned num_transfers;
  logic [31:0] base_address;
  int unsigned expected_wait_states;
  logic        expect_error;
  logic        partial_writes;

  logic        done;
  int unsigned completed_transfers;
  int unsigned observed_wait_states;
  int unsigned wait_mismatch_count;
  int unsigned data_mismatch_count;
  int unsigned error_mismatch_count;

  modport test_side (output start, num_transfers, base_address,
                     expected_wait_states, expect_error, partial_writes,
                     input  done, completed_transfers, observed_wait_states,
                     wait_mismatch_count, data_mismatch_count,
                     error_mismatch_count);

  modport design_side (input  start, num_transfers, base_address,
                       expected_wait_states, expect_error, partial_writes,
                       output done, completed_transfers, observed_wait_states,
                       wait_mismatch_count, data_mismatch_count,
                       error_mismatch_count);

endinterface : valakhilya_slave_control_if

`endif // VALAKHILYA_SLAVE_CONTROL_IF_GUARD
