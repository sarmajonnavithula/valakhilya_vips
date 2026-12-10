// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_apb_uvm_vip_defines.sv
// Purpose : every compile-time constant of the VIP.
// Version : 3.0.1

// WHAT THIS FILE HOLDS
// =========================================================================
//
// 1. Protocol constants.
//    Fixed by the AMBA APB specification or by the width of the bus. They are
//    not guarded, because a value other than the one written here would
//    change the pin set of the interface and break the APB contract. A wrong
//    value at this level must be a compile error, never a silent override.
//
// 2. User-settable defines.
//    Values a user of the VIP may need for a particular testbench. Each one
//    is wrapped in an `ifndef guard, so a value given on the compiler command
//    line, or in a user compilation unit compiled before this file, wins. The
//    value written here is only the fallback.
//
// 3. A presence switch.
//    VALAKHILYA_APB_UVM_VIP_INTERFACE_ASSERTIONS_ENABLE has no value at all.
//    Only its being defined is tested, by the interface. It is deliberately
//    not defined here: leaving it undefined is the default, and defining it is
//    the user's request for the simulation-only checks.
//
// 4. Nothing that declares a name.
//    A `define is a substitution and belongs to no scope; a typedef is a
//    declaration and belongs to exactly one. The four enumerations this file
//    used to hold are declarations, so they are in the types file, which the
//    package reads. Keeping them here put them at compilation-unit scope and
//    left the package referring to a compilation-unit item.
//
// =========================================================================

`ifndef VALAKHILYA_APB_UVM_VIP_DEFINES_GUARD
`define VALAKHILYA_APB_UVM_VIP_DEFINES_GUARD

// ---- protocol constants: fixed by the APB specification, not user-settable

`define VALAKHILYA_APB_UVM_VIP_DATA_BITS 32
`define VALAKHILYA_APB_UVM_VIP_STRB_BITS 4
`define VALAKHILYA_APB_UVM_VIP_PROT_BITS 3
`define VALAKHILYA_APB_UVM_VIP_MAX_ADDR_BITS 32
`define VALAKHILYA_APB_UVM_VIP_MIN_ADDR_BITS 12

// ---- user-settable defines: guarded, so a value set outside the VIP wins

// Upper bound checked on the number of master agents in an environment, and
// the size of the master agent array inside the environment.
`ifndef VALAKHILYA_APB_UVM_VIP_MAX_MASTERS
  `define VALAKHILYA_APB_UVM_VIP_MAX_MASTERS 4
`endif

// Upper bound checked on the number of slave agents, and the size of the slave
// agent array inside the environment.
`ifndef VALAKHILYA_APB_UVM_VIP_MAX_SLAVES
  `define VALAKHILYA_APB_UVM_VIP_MAX_SLAVES 4
`endif

// Ceiling a single transfer may ask for in its pready_timeout_cycles field.
// The define is not a timeout: each transfer carries its own, defaulting to 0,
// which switches the hang check off. This value only bounds what a randomized
// transfer may request, so no item can ask for a wait longer than the
// testbench allows.
`ifndef VALAKHILYA_APB_UVM_VIP_PREADY_TIMEOUT_CYCLES_MAX
  `define VALAKHILYA_APB_UVM_VIP_PREADY_TIMEOUT_CYCLES_MAX 256
`endif

// ---- feature switch: presence only, never given a value, never defined here

// Define this macro to compile the assertions and cover properties of
// valakhilya_apb_uvm_vip_interface in. Leave it undefined and the interface is
// a signal bundle with three clocking blocks and three modports, which is what
// a DUT-side or synthesis-lint build wants.
//
// THE USER MUST SUPPLY THIS DEFINE HIMSELF. The VIP does not define it, and the
// line below is a comment, not a definition: uncommenting it is the one way to
// switch the assertions on from inside the VIP, and it is offered only so the
// syntax is visible. The supported ways are the compiler command line and the
// testbench defines file, both of which leave every VIP file untouched:
//
//   command line : +define+VALAKHILYA_APB_UVM_VIP_INTERFACE_ASSERTIONS_ENABLE
//   tb_defines.sv: `define VALAKHILYA_APB_UVM_VIP_INTERFACE_ASSERTIONS_ENABLE
//
// and in either case the file that defines it must be read before
// valakhilya_apb_uvm_vip_interface.sv is compiled, otherwise the interface is
// read first and the assertions are left out with no diagnostic at all.
//
// `define VALAKHILYA_APB_UVM_VIP_INTERFACE_ASSERTIONS_ENABLE

// ---- feature switch: the callbacks, presence only ---------------------------
//
// Define this to compile the callback call sites into the VIP. Like the
// assertion switch above it is a presence switch: never give it a value and
// never define it here. While it is undefined every call site disappears at
// compile time, so an environment that does not use callbacks carries no cost
// at all. The seven callback classes are compiled in either case, because a
// test that subclasses one must still be able to name it.
//
//   `define VALAKHILYA_APB_UVM_VIP_CALLBACKS_ENABLE

`endif // VALAKHILYA_APB_UVM_VIP_DEFINES_GUARD
