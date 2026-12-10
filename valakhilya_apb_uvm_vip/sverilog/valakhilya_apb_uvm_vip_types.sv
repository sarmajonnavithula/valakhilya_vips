// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_apb_uvm_vip_types.sv
// Purpose : the enumerations every class of the VIP shares.
// Version : 3.0.1

// WHY THESE LIVE HERE AND NOT IN THE DEFINES FILE
// =========================================================================
//
// A `define is a preprocessor substitute and belongs to no scope, so the
// defines file can be read anywhere: before the interface, inside the
// package, twice in one compilation unit. A typedef is a declaration and
// belongs to exactly one scope, and that is where the two part company.
//
// The interface is compiled outside the package, so it is the defines file
// that it reads first, and the file is then guarded against a second reading.
// While the enumerations sat in that file they were therefore declared at
// compilation-unit scope, and the package that went on to name them was
// referring to a compilation-unit item from inside a package. IEEE 1800 does
// not allow that, whatever a particular simulator tolerates, and the fault
// was invisible for as long as it was only ever compiled one way.
//
// These four declarations are read by the package and by nothing else, so
// they are declared in the package and the defines file keeps only the
// preprocessor definitions that have no scope at all.
//
// =========================================================================

`ifndef VALAKHILYA_APB_UVM_VIP_TYPES_GUARD
`define VALAKHILYA_APB_UVM_VIP_TYPES_GUARD

// Protocol version of the bus an agent is configured for. The numeric values
// are the APB revision numbers, not an ordering of our choosing, so that a
// version field is never left at an uninitialised or accidental third value.
typedef enum bit [1:0] {
  APB3 = 2'd0,
  APB4 = 2'd1
} valakhilya_apb_uvm_vip_apb_version;

// The two responses a slave may give on the completing cycle of a transfer.
typedef enum bit {
  APB_OKAY   = 1'b0,
  APB_SLVERR = 1'b1
} valakhilya_apb_uvm_vip_transfer_response;

// Direction of a transfer, kept in step with the pwrite bit by a constraint in
// the transaction, so that both representations can never disagree.
typedef enum bit {
  APB_READ  = 1'b0,
  APB_WRITE = 1'b1
} valakhilya_apb_uvm_vip_transfer_direction;

// The phase of the bus a monitor is sampling. The names appear in messages and
// in the coverage code, so they are spelled here once.
typedef enum bit [1:0] {
  APB_IDLE   = 2'd0,
  APB_SETUP  = 2'd1,
  APB_ACCESS = 2'd2
} valakhilya_apb_uvm_vip_bus_phase;

`endif // VALAKHILYA_APB_UVM_VIP_TYPES_GUARD
