// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_apb_uvm_vip_package.sv
// Purpose : the single compilation unit of the VIP.
// Version : 3.0.1

// ONE PACKAGE, ONE IMPORT
// =========================================================================
//
// A user imports this package and nothing else. Every class file of the VIP
// is included here, in dependency order, and the whole VIP therefore shares
// one namespace and one copy of every type.
//
// The order is not cosmetic. SystemVerilog compiles a class when it meets the
// include, so a class may only be included after everything it names: an item
// before the driver that takes it, a configuration before the agent that
// reads it, a sequencer before the sequence that declares it. The groups
// below follow the class reference exactly, so the document and the compiler
// agree on what depends on what.
//
// The interface is deliberately outside this package. UVM requires a virtual
// interface handle to name a type declared at compilation-unit scope, and a
// type inside a package cannot be reached that way. The interface, its
// clocking blocks and its modports are therefore compiled before the package,
// and the package refers to them through virtual interface handles.
//
// =========================================================================
`ifndef VALAKHILYA_APB_UVM_VIP_PACKAGE_GUARD
`define VALAKHILYA_APB_UVM_VIP_PACKAGE_GUARD

package valakhilya_apb_uvm_vip_package;

  // The UVM library and its macros. Every class of the VIP needs both.
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  // Compile-time constants and the user-settable defines. A `define has no
  // scope, so this file may also be read before the interface, which is what
  // gives the interface its widths.
  `include "valakhilya_apb_uvm_vip_defines.sv"

  // The two analysis implementation types shared by the scoreboard and the
  // coverage report. Both receive the same two item types and both forward to
  // write_master() and write_slave(), so the types are declared once, here, and
  // used by name. A macro inside an included file would declare a second class
  // of the same name in this package.
  `uvm_analysis_imp_decl(_master)
  `uvm_analysis_imp_decl(_slave)

  // The enumerations. They are declarations, so they live in the package and
  // are read only here; see the file itself for why they left the defines
  // file.
  `include "valakhilya_apb_uvm_vip_types.sv"

  // Transactions: what a transfer is, on both sides of the bus.
  `include "valakhilya_apb_uvm_vip_master_transaction.sv"
  `include "valakhilya_apb_uvm_vip_slave_transaction.sv"

  // Configurations: what is fixed before the run, one object per agent.
  `include "valakhilya_apb_uvm_vip_master_configuration.sv"
  `include "valakhilya_apb_uvm_vip_slave_configuration.sv"
  `include "valakhilya_apb_uvm_vip_environment_configuration.sv"

  // Callbacks: the hooks a test may override, one class per component that
  // calls one.  They come after the transactions and the configurations,
  // because their arguments name both, and before the components that call
  // them, because a component must be able to declare a handle to its own
  // callback class.
  `include "valakhilya_apb_uvm_vip_master_driver_callback.sv"
  `include "valakhilya_apb_uvm_vip_slave_driver_callback.sv"
  `include "valakhilya_apb_uvm_vip_master_monitor_callback.sv"
  `include "valakhilya_apb_uvm_vip_scoreboard_callback.sv"
  `include "valakhilya_apb_uvm_vip_environment_callback.sv"
  `include "valakhilya_apb_uvm_vip_coverage_callback.sv"
  `include "valakhilya_apb_uvm_vip_register_callback.sv"

  // Sequencers: the typed hand-over point of each agent, and the holder that
  // gives a virtual sequence one handle per agent.  They come after the
  // configurations they fetch and after the transaction each is typed on, and
  // before the sequences and the components that name them.
  `include "valakhilya_apb_uvm_vip_master_sequencer.sv"
  `include "valakhilya_apb_uvm_vip_slave_sequencer.sv"
  `include "valakhilya_apb_uvm_vip_virtual_sequencer.sv"

  // drivers name the transactions, the configurations and the driver callback
  // classes, so they come after all three and before the monitors, which do not
  // depend on them.
  `include "valakhilya_apb_uvm_vip_master_driver.sv"
  `include "valakhilya_apb_uvm_vip_slave_driver.sv"

  // Monitors. Included after the drivers because both sides refer to the same
  // interface struct, and before the agents that create them.
  `include "valakhilya_apb_uvm_vip_master_monitor.sv"
  `include "valakhilya_apb_uvm_vip_slave_monitor.sv"

  // Scoreboard and coverage. The report collects the two subscribers, so it
  // follows them; the environment creates all three.
  `include "valakhilya_apb_uvm_vip_scoreboard.sv"
  `include "valakhilya_apb_uvm_vip_coverage.sv"
  `include "valakhilya_apb_uvm_vip_master_coverage.sv"
  `include "valakhilya_apb_uvm_vip_slave_coverage.sv"
  `include "valakhilya_apb_uvm_vip_coverage_report.sv"

  // Sequences. base_sequence declares the window the others draw from, so it
  // comes first; the virtual base needs the sequencer it declares.
  `include "valakhilya_apb_uvm_vip_base_sequence.sv"
  `include "valakhilya_apb_uvm_vip_write_sequence.sv"
  `include "valakhilya_apb_uvm_vip_read_sequence.sv"
  `include "valakhilya_apb_uvm_vip_read_write_sequence.sv"
  `include "valakhilya_apb_uvm_vip_slave_error_sequence.sv"
  `include "valakhilya_apb_uvm_vip_virtual_sequence_base.sv"

  // Register layer. The adapter and the block base are user-facing utility
  // classes; nothing in the agents depends on them.
  `include "valakhilya_apb_uvm_vip_register_block_base.sv"
  `include "valakhilya_apb_uvm_vip_register_adapter.sv"

  // Agents before the environment that instantiates them.
  `include "valakhilya_apb_uvm_vip_master_agent.sv"
  `include "valakhilya_apb_uvm_vip_slave_agent.sv"

  // The environment last: it names every class above.
  `include "valakhilya_apb_uvm_vip_environment.sv"

endpackage

`endif // VALAKHILYA_APB_UVM_VIP_PACKAGE_GUARD
