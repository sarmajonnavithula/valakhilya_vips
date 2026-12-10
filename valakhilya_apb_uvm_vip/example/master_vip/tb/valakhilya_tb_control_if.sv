// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_tb_control_if.sv
// Purpose : the testbench controls the design under test reaches that the bus cannot carry.
// Version : 3.0.1

// WHY THIS INTERFACE EXISTS
// =========================================================================
//
// Three properties of the design under test cannot be expressed by a bus
// transfer, because setting them over the bus would mean the bus had to work
// in order for them to be tested:
//
//   wait_states      the number of access-phase cycles the design inserts
//   never_ready      a design that never answers, for the timeout test
//   strobes_enable   APB4 byte-lane behaviour, or APB3 whole-word behaviour
//
// A test reaches them through this interface, obtained from the configuration
// database, and assigns the fields directly. The fields are variables, not
// nets, so a class may drive them.
//
// =========================================================================

interface valakhilya_tb_control_if;

  logic [3:0] wait_states;
  logic       never_ready;
  logic       strobes_enable;

endinterface : valakhilya_tb_control_if
