// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_tb_package.sv
// Purpose : the sequences and tests of the example, in one compilation unit.
// Version : 3.0.1

// THE EXAMPLE PACKAGE
// =========================================================================
//
// The VIP package is compiled before this one and imported here, so a test
// names the VIP's classes through one import and nothing else. Sequences come
// before the tests that start them; the virtual reset sequence comes before
// the test that starts it.
//
// =========================================================================

`ifndef VALAKHILYA_TB_PACKAGE_GUARD
`define VALAKHILYA_TB_PACKAGE_GUARD

package valakhilya_tb_package;

  import uvm_pkg::*;
  `include "uvm_macros.svh"
  import valakhilya_apb_uvm_vip_package::*;

  // Sequences.
  `include "valakhilya_back_to_back_sequence.sv"
  `include "valakhilya_strobe_sequence.sv"
  `include "valakhilya_random_sequence.sv"
  `include "valakhilya_error_response_sequence.sv"
  `include "valakhilya_pready_timeout_sequence.sv"
  `include "valakhilya_reset_recovery_sequence.sv"

  // The register model of the design under test, the form the VIP expects.
  `include "valakhilya_example_ral.sv"

  // Tests. The base first: every other test extends it.
  `include "valakhilya_base_test.sv"
  `include "valakhilya_single_transfer_test.sv"
  `include "valakhilya_back_to_back_test.sv"
  `include "valakhilya_strobe_test.sv"
  `include "valakhilya_wait_state_test.sv"
  `include "valakhilya_error_response_test.sv"
  `include "valakhilya_reset_during_transfer_test.sv"
  `include "valakhilya_pready_timeout_test.sv"
  `include "valakhilya_apb3_test.sv"
  `include "valakhilya_apb4_test.sv"
  `include "valakhilya_random_regression_test.sv"
  `include "valakhilya_callback_test.sv"
  `include "valakhilya_ral_test.sv"

endpackage : valakhilya_tb_package

`endif // VALAKHILYA_TB_PACKAGE_GUARD
