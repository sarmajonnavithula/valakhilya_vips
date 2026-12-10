// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_apb_uvm_vip_interface.sv
// Purpose : the single APB interface of the VIP.
// Version : 3.0.1

// HOW THE INTERFACE WORKS
// =========================================================================
//
// 1. One bundle, both versions.
//    Every APB3 and every APB4 pin is declared here, whatever the version of
//    the build. An APB3 build does not remove pstrb and pprot: the master
//    driver holds them at zero and the monitor ignores them. That keeps one
//    interface type for every configuration, so a testbench never has to
//    choose between two incompatible handles.
//
// 2. Drive at the edge, sample before it.
//    All driving and all sampling happens on the rising edge of pclk through
//    the clocking blocks below. Every block uses the skews of the UVM
//    convention: output #0 and input #1step. A driver therefore schedules its
//    new value into the same edge through a non-blocking assignment, which
//    settles after the design has sampled that edge, and a reader sees the
//    value that was settled before the edge.
//
//    This matters more than it looks. An input skew of a fixed time unit
//    samples after the edge, in the same time step in which a driver's value
//    lands, so which of the two happened first is decided by the scheduler and
//    not by the protocol. On this bus that showed up as a monitor latching the
//    previous transfer's direction, and as a driver seeing a response to a
//    transfer it had not yet offered. Input #1step removes the race: there is
//    no "before" and "after" a single edge to arbitrate, only the value that
//    the whole previous cycle settled on.
//
// 3. Three clocking blocks, one per direction of use.
//    master_clocking_block drives the request pins and samples the response
//    pins. slave_clocking_block does the opposite. monitor_clocking_block is
//    read-only and is shared by both monitors, so that neither monitor can
//    race a driver by reading a pin at the wrong moment.
//
// 4. Three modports, one per role.
//    A master agent is bound through modport master, a slave agent through
//    modport slave, and a passive agent or the reset watcher through modport
//    monitor. The same interface instance can therefore be reached by all
//    three roles at once, which is what allows an active master and a passive
//    monitor to watch the same bus.
//
// 5. The assertion block is optional.
//    The assertions and cover properties at the end of the file are compiled
//    only when VALAKHILYA_APB_UVM_VIP_INTERFACE_ASSERTIONS_ENABLE is defined.
//    Nothing else in the file depends on them, and they are written against
//    the raw pins rather than against a class, so they hold whether or not any
//    agent is active. A DUT-side build leaves the define out and gets a pure
//    signal bundle.
//
// =========================================================================

// The defines file is included before the file guard, not inside it, so that a
// tool which compiles the interface on its own still sees the widths. The two
// guards are independent; neither depends on the other.
`include "valakhilya_apb_uvm_vip_defines.sv"

`ifndef VALAKHILYA_APB_UVM_VIP_INTERFACE_GUARD
`define VALAKHILYA_APB_UVM_VIP_INTERFACE_GUARD

interface valakhilya_apb_uvm_vip_interface
  (input logic pclk);

  // Reset. It is a variable of the interface, not an input port, because a
  // sequence may pulse it: valakhilya_apb_uvm_vip_virtual_sequence_base::reset_bus
  // does exactly that. An input port is a net, and SystemVerilog does not allow
  // a net to be assigned from a procedural context, so a reset port could be
  // driven by a module and by nothing else. As a variable it can be assigned
  // from the testbench (vif.presetn = 1'b0) and from a sequence, which is what
  // a reset test needs; the design under test connects to vif.presetn.
  logic presetn;

  // ---- the pins ----------------------------------------------------------

  // Address, at the widest width the VIP supports. Only address_bits of it are
  // checked by an agent; the rest are driven as zero.
  logic [`VALAKHILYA_APB_UVM_VIP_MAX_ADDR_BITS-1:0] paddr;

  // Select. High from the setup phase to the end of the access phase.
  logic psel;

  // Enable. High in the access phase only, one cycle after psel rose.
  logic penable;

  // Direction. 1 is a write, 0 is a read.
  logic pwrite;

  // Byte strobes. An APB4 pin. Held at zero by an APB3 master, ignored by an
  // APB3 slave.
  logic [`VALAKHILYA_APB_UVM_VIP_STRB_BITS-1:0] pstrb;

  // Protection attributes, {instruction, non-secure, privileged}. An APB4 pin,
  // treated the same way as pstrb in an APB3 build.
  logic [`VALAKHILYA_APB_UVM_VIP_PROT_BITS-1:0] pprot;

  // Write data, driven by the master and held for the whole transfer.
  logic [`VALAKHILYA_APB_UVM_VIP_DATA_BITS-1:0] pwdata;

  // Read data, driven by the slave in the cycle it completes the transfer.
  logic [`VALAKHILYA_APB_UVM_VIP_DATA_BITS-1:0] prdata;

  // Transfer completion from the slave. Low for each wait state.
  logic pready;

  // Error response from the slave. Valid only in a cycle where pready is high.
  logic pslverr;

  // ---- clocking blocks ---------------------------------------------------

  // A drive lands one time unit AFTER the clock edge and a sample is taken
  // just BEFORE it. Those are the two skews that leave nothing to the
  // scheduler: the design is clocked on the same edge, so it reads every pin
  // in the cycle it was driven for, and no observer can see a pin change in
  // the same time step as the edge that caused it.
  //
  // output #0 was tried and is wrong: the drive then arrives in the same time
  // step as the edge, the always_ff of a posedge design evaluates before that
  // value is applied, and every pin is seen one cycle late -- which turns
  // psel into a one-cycle pulse that never keeps penable high and stores
  // nothing. output #1 removes the race in both directions.
  //
  // Neither skew depends on the time unit of the testbench: the VIP contains
  // no `timescale and this file does not need one. presetn is sampled in every
  // block so that a driver and a monitor cannot disagree about which cycle
  // reset was seen in.
  //
  // Driven by a master agent. The request pins are outputs, the response pins
  // are inputs, so a master can never read back a value it has just written
  // and mistake its own drive for the slave's answer.
  clocking master_clocking_block @(posedge pclk);
    default input #1step output #1;
    output psel;
    output penable;
    output pwrite;
    output paddr;
    output pwdata;
    output pstrb;
    output pprot;
    input presetn;
    input pready;
    input prdata;
    input pslverr;
  endclocking

  // Driven by a slave agent. The mirror image of the block above.
  clocking slave_clocking_block @(posedge pclk);
    default input #1step output #1;
    input psel;
    input penable;
    input pwrite;
    input paddr;
    input pwdata;
    input pstrb;
    input pprot;
    input presetn;
    output pready;
    output prdata;
    output pslverr;
  endclocking

  // Read-only view of every pin, shared by both monitors. There are no
  // outputs here at all, which is what makes it safe to hand to a passive
  // agent.
  clocking monitor_clocking_block @(posedge pclk);
    default input #1step;
    input psel;
    input penable;
    input pwrite;
    input paddr;
    input pwdata;
    input pstrb;
    input pprot;
    input presetn;
    input pready;
    input prdata;
    input pslverr;
  endclocking

  // ---- modports ----------------------------------------------------------

  modport master (clocking master_clocking_block, input pclk, presetn);
  modport slave (clocking slave_clocking_block, input pclk, presetn);
  modport monitor (clocking monitor_clocking_block, input pclk, presetn);

  // ---- wait-state counter used by the cover properties -------------------

  // The number of access-phase cycles the current transfer has spent with
  // pready low. The monitors count wait states for their own reporting; this
  // counter exists so that the cover properties can classify a transfer by
  // its length without repeating the counting logic in every property.
  //
  // It is cleared at reset, incremented once per waiting cycle, and cleared
  // again on the completing cycle, so a property that samples it in the
  // completing cycle reads the length of that transfer and nothing earlier.
  logic [31:0] access_wait_cycles;

  always_ff @(posedge pclk) begin
    if (!presetn) begin
      access_wait_cycles <= 32'd0;
    end else if (psel && penable && !pready) begin
      access_wait_cycles <= access_wait_cycles + 32'd1;
    end else if (psel && penable && pready) begin
      access_wait_cycles <= 32'd0;
    end
  end

  // ---- optional pin trace ------------------------------------------------

  // One line per clock cycle while a plusarg asks for it. The VIP runs on
  // machines the author of the VIP cannot reach, so the log is the only
  // evidence that comes back; a trace of the pins turns "a transfer was
  // counted twice" into "here is the cycle it was counted in".
  //
  // It is ON by default: a log that has to be asked for is a log that is
  // missing exactly when a fault is being chased. +apb_pin_trace=N stops it
  // after N completed transfers, +apb_pin_trace=0 prints the whole run, and
  // +no_apb_pin_trace turns it off.
  //
  // The trace reads the raw pins rather than a clocking block: it is reporting
  // what the wires did, not what any agent believed, so it is useful precisely
  // when an agent and the wires disagree.
`ifndef SYNTHESIS
  bit          pin_trace_enabled = 1'b1;
  int unsigned pin_trace_limit   = 16;
  int unsigned pin_trace_done    = 0;

  initial begin
    pin_trace_enabled = !$test$plusargs("no_apb_pin_trace");
    if (!$value$plusargs("apb_pin_trace=%d", pin_trace_limit)) pin_trace_limit = 16;
  end

  always @(posedge pclk) begin
    if (pin_trace_enabled && (pin_trace_limit == 0 || pin_trace_done < pin_trace_limit)) begin
      $display("[VALAKHILYA_APB_UVM_VIP_PIN_TRACE] t=%0t rst=%b psel=%b penable=%b pwrite=%b paddr=0x%08h pwdata=0x%08h pstrb=0x%0h pprot=0x%0h pready=%b prdata=0x%08h pslverr=%b",
               $time, presetn, psel, penable, pwrite, paddr, pwdata, pstrb, pprot,
               pready, prdata, pslverr);
      if (psel && penable && pready) pin_trace_done = pin_trace_done + 1;
    end
  end
`endif

`ifdef VALAKHILYA_APB_UVM_VIP_INTERFACE_ASSERTIONS_ENABLE

  // ---- assertions --------------------------------------------------------
  //
  // Fourteen concurrent assertions, written against the pins and against
  // posedge pclk, never against a class. Each label carries the VALAKHILYA_
  // prefix, and each failure names the message identifier the user should
  // look up.

  // A selected transfer always enters its access phase on the next cycle. The
  // setup phase is never skipped and never extended.
  VALAKHILYA_APB_UVM_VIP_ASSERTION_PENABLE_MINIMUM_TWO_CYCLES:
    assert property (@(posedge pclk) disable iff (!presetn)
                     psel && !penable |=> penable)
    else $error("[VALAKHILYA_APB_UVM_VIP_MESSAGE_ASSERTION_0001] interface assertion failed: VALAKHILYA_APB_UVM_VIP_ASSERTION_PENABLE_MINIMUM_TWO_CYCLES at time %0t: penable did not rise in the cycle after psel", $time);

  // penable is only ever asserted in the cycle after psel. This is the other
  // half of the same rule and catches an access phase with no setup phase.
  VALAKHILYA_APB_UVM_VIP_ASSERTION_PENABLE_FOLLOWS_PSEL:
    assert property (@(posedge pclk) disable iff (!presetn)
                     penable |-> $past(psel))
    else $error("[VALAKHILYA_APB_UVM_VIP_MESSAGE_ASSERTION_0001] interface assertion failed: VALAKHILYA_APB_UVM_VIP_ASSERTION_PENABLE_FOLLOWS_PSEL at time %0t: penable is high in a cycle where psel was low before it", $time);

  // The address does not move while the slave is still inserting wait states.
  VALAKHILYA_APB_UVM_VIP_ASSERTION_PADDR_STABLE_DURING_ACCESS:
    assert property (@(posedge pclk) disable iff (!presetn)
                     psel && penable && !pready |=> $stable(paddr))
    else $error("[VALAKHILYA_APB_UVM_VIP_MESSAGE_ASSERTION_0001] interface assertion failed: VALAKHILYA_APB_UVM_VIP_ASSERTION_PADDR_STABLE_DURING_ACCESS at time %0t: paddr moved while the access phase was extended", $time);

  // The direction does not change during a transfer.
  VALAKHILYA_APB_UVM_VIP_ASSERTION_PWRITE_STABLE_DURING_ACCESS:
    assert property (@(posedge pclk) disable iff (!presetn)
                     psel && penable && !pready |=> $stable(pwrite))
    else $error("[VALAKHILYA_APB_UVM_VIP_MESSAGE_ASSERTION_0001] interface assertion failed: VALAKHILYA_APB_UVM_VIP_ASSERTION_PWRITE_STABLE_DURING_ACCESS at time %0t: pwrite moved while the access phase was extended", $time);

  // Write data is held until the transfer completes, so a slave that samples
  // late still sees the value the master intended.
  VALAKHILYA_APB_UVM_VIP_ASSERTION_PWDATA_STABLE_DURING_ACCESS:
    assert property (@(posedge pclk) disable iff (!presetn)
                     psel && penable && pwrite && !pready |=> $stable(pwdata))
    else $error("[VALAKHILYA_APB_UVM_VIP_MESSAGE_ASSERTION_0001] interface assertion failed: VALAKHILYA_APB_UVM_VIP_ASSERTION_PWDATA_STABLE_DURING_ACCESS at time %0t: pwdata moved while the write was wait-stated", $time);

  // pready is driven whenever the bus is selected, so the master is never left
  // waiting on an undriven pin.
  VALAKHILYA_APB_UVM_VIP_ASSERTION_PREADY_KNOWN_WHEN_SELECTED:
    assert property (@(posedge pclk) disable iff (!presetn)
                     psel |-> !$isunknown(pready))
    else $error("[VALAKHILYA_APB_UVM_VIP_MESSAGE_ASSERTION_0003] unknown value on pready while the bus is selected at time %0t", $time);

  // Read data is fully driven in the cycle the transfer completes.
  VALAKHILYA_APB_UVM_VIP_ASSERTION_PRDATA_KNOWN_WHEN_PREADY:
    assert property (@(posedge pclk) disable iff (!presetn)
                     psel && penable && pready && !pwrite |-> !$isunknown(prdata))
    else $error("[VALAKHILYA_APB_UVM_VIP_MESSAGE_ASSERTION_0003] unknown value on prdata in the completing cycle of a read at time %0t", $time);

  // The error flag is only valid on the completing cycle of a transfer, never
  // on an idle or a waiting cycle.
  VALAKHILYA_APB_UVM_VIP_ASSERTION_PSLVERR_ONLY_WITH_PREADY:
    assert property (@(posedge pclk) disable iff (!presetn)
                     pslverr |-> pready && penable)
    else $error("[VALAKHILYA_APB_UVM_VIP_MESSAGE_ASSERTION_0001] interface assertion failed: VALAKHILYA_APB_UVM_VIP_ASSERTION_PSLVERR_ONLY_WITH_PREADY at time %0t: pslverr is high outside the completing cycle of a transfer", $time);

  // Nothing is selected while reset is asserted, so a transfer can neither
  // begin nor continue through reset.
  VALAKHILYA_APB_UVM_VIP_ASSERTION_NO_SELECT_DURING_RESET:
    assert property (@(posedge pclk) !presetn |-> !psel && !penable)
    else $error("[VALAKHILYA_APB_UVM_VIP_MESSAGE_ASSERTION_0001] interface assertion failed: VALAKHILYA_APB_UVM_VIP_ASSERTION_NO_SELECT_DURING_RESET at time %0t: psel or penable is high while presetn is low", $time);

  // A completed transfer ends the access phase. A new transfer must start
  // again with a setup phase.
  VALAKHILYA_APB_UVM_VIP_ASSERTION_PSEL_LOW_AFTER_COMPLETION:
    assert property (@(posedge pclk) disable iff (!presetn)
                     psel && penable && pready |=> !penable)
    else $error("[VALAKHILYA_APB_UVM_VIP_MESSAGE_ASSERTION_0001] interface assertion failed: VALAKHILYA_APB_UVM_VIP_ASSERTION_PSEL_LOW_AFTER_COMPLETION at time %0t: penable stayed high after the transfer completed", $time);

  // The address is word aligned on a 32-bit data bus. Enforced here because
  // this phase of the VIP fixes the data width at 32 bits.
  VALAKHILYA_APB_UVM_VIP_ASSERTION_ADDRESS_WORD_ALIGNED:
    assert property (@(posedge pclk) disable iff (!presetn)
                     psel |-> (paddr[1:0] == 2'b00))
    else $error("[VALAKHILYA_APB_UVM_VIP_MESSAGE_ASSERTION_0001] interface assertion failed: VALAKHILYA_APB_UVM_VIP_ASSERTION_ADDRESS_WORD_ALIGNED at time %0t: paddr is not word aligned", $time);

`ifdef VALAKHILYA_APB_UVM_VIP_APB4

  // ---- APB4 only: pstrb and pprot exist in this build -------------------
  //
  // An APB3 build does not compile these five assertions, so it cannot fail
  // on pins that its DUT does not have.

  // The byte strobes are held for the whole transfer.
  VALAKHILYA_APB_UVM_VIP_ASSERTION_PSTRB_STABLE_DURING_ACCESS:
    assert property (@(posedge pclk) disable iff (!presetn)
                     psel && penable && !pready |=> $stable(pstrb))
    else $error("[VALAKHILYA_APB_UVM_VIP_MESSAGE_ASSERTION_0001] interface assertion failed: VALAKHILYA_APB_UVM_VIP_ASSERTION_PSTRB_STABLE_DURING_ACCESS at time %0t: pstrb moved while the transfer was wait-stated", $time);

  // The protection attributes are held for the whole transfer.
  VALAKHILYA_APB_UVM_VIP_ASSERTION_PPROT_STABLE_DURING_ACCESS:
    assert property (@(posedge pclk) disable iff (!presetn)
                     psel && penable && !pready |=> $stable(pprot))
    else $error("[VALAKHILYA_APB_UVM_VIP_MESSAGE_ASSERTION_0001] interface assertion failed: VALAKHILYA_APB_UVM_VIP_ASSERTION_PPROT_STABLE_DURING_ACCESS at time %0t: pprot moved while the transfer was wait-stated", $time);

  // A read carries no byte strobes. A non-zero strobe on a read is meaningless
  // and a common design slip, so it is reported as advice rather than as an
  // error.
  VALAKHILYA_APB_UVM_VIP_ASSERTION_PSTRB_ZERO_ON_READ:
    assert property (@(posedge pclk) disable iff (!presetn)
                     psel && penable && !pwrite |-> pstrb == '0)
    else $warning("[VALAKHILYA_APB_UVM_VIP_MESSAGE_ASSERTION_0002] advisory interface check: VALAKHILYA_APB_UVM_VIP_ASSERTION_PSTRB_ZERO_ON_READ at time %0t: pstrb is not zero on a read", $time);

  // pstrb is driven whenever the bus is selected.
  VALAKHILYA_APB_UVM_VIP_ASSERTION_PSTRB_KNOWN_WHEN_SELECTED:
    assert property (@(posedge pclk) disable iff (!presetn)
                     psel |-> !$isunknown(pstrb))
    else $error("[VALAKHILYA_APB_UVM_VIP_MESSAGE_ASSERTION_0003] unknown value on pstrb while the bus is selected at time %0t", $time);

  // pprot is driven whenever the bus is selected.
  VALAKHILYA_APB_UVM_VIP_ASSERTION_PPROT_KNOWN_WHEN_SELECTED:
    assert property (@(posedge pclk) disable iff (!presetn)
                     psel |-> !$isunknown(pprot))
    else $error("[VALAKHILYA_APB_UVM_VIP_MESSAGE_ASSERTION_0003] unknown value on pprot while the bus is selected at time %0t", $time);

`endif // VALAKHILYA_APB_UVM_VIP_APB4

  // ---- cover properties --------------------------------------------------
  //
  // Thirteen cover properties, one for each protocol situation worth knowing
  // about. A transfer is classified by its direction, its length and its
  // response, all read in the completing cycle.

  // A write transfer completes.
  VALAKHILYA_APB_UVM_VIP_COVER_WRITE_TRANSFER:
    cover property (@(posedge pclk) disable iff (!presetn)
                    psel && penable && pready && pwrite);

  // A read transfer completes.
  VALAKHILYA_APB_UVM_VIP_COVER_READ_TRANSFER:
    cover property (@(posedge pclk) disable iff (!presetn)
                    psel && penable && pready && !pwrite);

  // A transfer completes with pready high in its first access cycle: the fast
  // path every design must have.
  VALAKHILYA_APB_UVM_VIP_COVER_ZERO_WAIT_STATES:
    cover property (@(posedge pclk) disable iff (!presetn)
                    psel && penable && pready && (access_wait_cycles == 32'd0));

  // A transfer completes after one to three wait states: the ordinary slow
  // path.
  VALAKHILYA_APB_UVM_VIP_COVER_ONE_TO_THREE_WAIT_STATES:
    cover property (@(posedge pclk) disable iff (!presetn)
                    psel && penable && pready
                    && (access_wait_cycles >= 32'd1)
                    && (access_wait_cycles <= 32'd3));

  // A transfer completes after sixteen or more wait states: the design can
  // hold the bus for a long time without breaking the protocol.
  VALAKHILYA_APB_UVM_VIP_COVER_MANY_WAIT_STATES:
    cover property (@(posedge pclk) disable iff (!presetn)
                    psel && penable && pready && (access_wait_cycles >= 32'd16));

  // A transfer completes with pslverr high: the error path was exercised on
  // the bus, not only in the scoreboard.
  VALAKHILYA_APB_UVM_VIP_COVER_ERROR_RESPONSE:
    cover property (@(posedge pclk) disable iff (!presetn)
                    psel && penable && pready && pslverr);

  // A new setup phase begins in the cycle after a transfer completes:
  // back-to-back operation.
  VALAKHILYA_APB_UVM_VIP_COVER_BACK_TO_BACK_TRANSFERS:
    cover property (@(posedge pclk) disable iff (!presetn)
                    psel && penable && pready |=> psel && !penable);

  // psel stays low for at least one cycle between two transfers: the idle
  // path, and the only place a bus may be released.
  VALAKHILYA_APB_UVM_VIP_COVER_IDLE_GAP_PRESENT:
    cover property (@(posedge pclk) disable iff (!presetn)
                    !psel && $past(psel));

  // A write carries byte strobes that are neither all ones nor all zeros:
  // byte-lane control, the feature most often left untested.
  VALAKHILYA_APB_UVM_VIP_COVER_PARTIAL_BYTE_STROBES:
    cover property (@(posedge pclk) disable iff (!presetn)
                    psel && penable && pready && pwrite
                    && (pstrb != '1) && (pstrb != '0));

  // A transfer with the privileged protection bit set completes.
  VALAKHILYA_APB_UVM_VIP_COVER_PRIVILEGED_ACCESS:
    cover property (@(posedge pclk) disable iff (!presetn)
                    psel && penable && pready && pprot[0]);

  // A transfer with the secure protection bit set completes.
  VALAKHILYA_APB_UVM_VIP_COVER_SECURE_ACCESS:
    cover property (@(posedge pclk) disable iff (!presetn)
                    psel && penable && pready && pprot[1]);

  // A transfer with the instruction protection bit set completes.
  VALAKHILYA_APB_UVM_VIP_COVER_INSTRUCTION_ACCESS:
    cover property (@(posedge pclk) disable iff (!presetn)
                    psel && penable && pready && pprot[2]);

  // Reset falls while a transfer is in its access phase: the path inside a
  // transfer that the drop logic in both drivers exists for.
  VALAKHILYA_APB_UVM_VIP_COVER_RESET_DURING_ACCESS:
    cover property (@(posedge pclk) disable iff ($isunknown(presetn))
                    !presetn && $past(psel && penable));

`endif // VALAKHILYA_APB_UVM_VIP_INTERFACE_ASSERTIONS_ENABLE

endinterface

`endif // VALAKHILYA_APB_UVM_VIP_INTERFACE_GUARD
