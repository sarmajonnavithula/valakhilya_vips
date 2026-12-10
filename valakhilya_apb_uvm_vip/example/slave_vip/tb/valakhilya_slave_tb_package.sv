// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_slave_tb_package.sv
// Purpose : the judge and the tests of the slave example, in one unit.
// Version : 3.0.1

// THE SLAVE EXAMPLE PACKAGE
// =========================================================================
//
// The VIP package is compiled before this one and imported here. The master
// example and the slave example are compiled separately and never together,
// so both may name their own package, their own top module and their own
// control interface without colliding.
//
// =========================================================================

`ifndef VALAKHILYA_SLAVE_TB_PACKAGE_GUARD
`define VALAKHILYA_SLAVE_TB_PACKAGE_GUARD

package valakhilya_slave_tb_package;

  import uvm_pkg::*;
  `include "uvm_macros.svh"
  import valakhilya_apb_uvm_vip_package::*;

  // The judge of what the master design under test observed.
  `include "valakhilya_slave_checker.sv"

  // Tests. The base first: every other test extends it.
  `include "valakhilya_slave_base_test.sv"
  `include "valakhilya_slave_single_transfer_test.sv"
  `include "valakhilya_slave_wait_state_test.sv"
  `include "valakhilya_slave_error_response_test.sv"
  `include "valakhilya_slave_strobe_test.sv"
  `include "valakhilya_slave_apb3_test.sv"
  `include "valakhilya_slave_reset_during_transfer_test.sv"

endpackage : valakhilya_slave_tb_package

`endif // VALAKHILYA_SLAVE_TB_PACKAGE_GUARD
