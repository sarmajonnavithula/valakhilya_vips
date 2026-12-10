// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_apb_register_block.sv
// Purpose : the design under test: an APB register file with programmable wait states.
// Version : 3.0.1

// THE DESIGN UNDER TEST
// =========================================================================
//
// A plain APB slave, written without UVM and without any part of the VIP, so
// that the two sides of the bus are independent implementations and a passing
// test says something about the protocol rather than about a shared habit.
//
// Address map, on 12 address bits and word-aligned addresses:
//
//   0x000 - 0x7FF   512 read-write words, cleared to zero at reset
//   0x7FC           read-write, and answered eight wait states later than the
//                   rest of the map, so that a transfer of known length exists
//   0x800 - 0x83F   64 read-only words, a constant derived from the address,
//                   writes ignored without an error
//   0x840 - 0xFFF   unmapped: pslverr on the completing cycle, prdata zero
//
// Two control inputs come from the testbench rather than from the bus, because
// a register the test can only reach over the bus cannot be changed when the
// bus is the thing being tested:
//
//   wait_states    0 to 15 access-phase cycles inserted before every response
//   never_ready    pready is never asserted; a transfer started here never ends
//   strobes_enable 1 honours pstrb byte lanes, 0 writes whole words (APB3)
//
// =========================================================================

module valakhilya_apb_register_block #(
  parameter int unsigned ADDR_BITS    = 12,
  parameter int unsigned DATA_BITS    = 32,
  parameter int unsigned RW_WORDS     = 512,
  parameter int unsigned RO_WORDS     = 64
) (
  input  logic                      pclk,
  input  logic                      presetn,

  input  logic [ADDR_BITS-1:0]      paddr,
  input  logic                      psel,
  input  logic                      penable,
  input  logic                      pwrite,
  input  logic [DATA_BITS-1:0]      pwdata,
  input  logic [3:0]                pstrb,
  input  logic [2:0]                pprot,

  output logic [DATA_BITS-1:0]      prdata,
  output logic                      pready,
  output logic                      pslverr,

  input  logic [3:0]                wait_states,
  input  logic                      never_ready,
  input  logic                      strobes_enable
);

  localparam int unsigned RW_LAST = 12'h7FF;
  localparam int unsigned RO_FIRST = 12'h800;
  localparam int unsigned RO_LAST = 12'h83F;
  localparam int unsigned SLOW_ADDRESS = 12'h7FC;

  logic [DATA_BITS-1:0] memory [0:RW_WORDS-1];
  logic [15:0]          wait_count;
  logic [15:0]          wait_target;
  logic [DATA_BITS-1:0] read_data;
  logic                 ready;
  logic                 error;

  // Set in the completing cycle and cleared when a new setup phase begins. It
  // makes the design answer a transfer exactly once, even if a testbench holds
  // penable high for several cycles after the response: without it the
  // completing branch re-runs, a write commits twice and pready stays high
  // into the next transfer's setup phase, which is not what the protocol says
  // a slave does.
  logic                 completed;

  logic in_read_write;
  logic in_read_only;
  logic in_unmapped;

  assign in_read_write = (paddr <= ADDR_BITS'(RW_LAST));
  assign in_read_only  = (paddr >= ADDR_BITS'(RO_FIRST)) && (paddr <= ADDR_BITS'(RO_LAST));
  assign in_unmapped   = (paddr >  ADDR_BITS'(RO_LAST));

  // The response the address asks for, whether or not it is legal to read it.
  function automatic logic [DATA_BITS-1:0] read_value(input logic [ADDR_BITS-1:0] address);
    if (in_unmapped) read_value = '0;
    else if (address >= ADDR_BITS'(RO_FIRST) && address <= ADDR_BITS'(RO_LAST))
      read_value = {8'hA5, 4'h0, address, 8'h5A};
    else read_value = memory[address[ADDR_BITS-1:2]];
  endfunction

  // How many access-phase cycles this transfer waits before its response.
  function automatic logic [15:0] wait_length(input logic [ADDR_BITS-1:0] address);
    if (never_ready) wait_length = 16'hFFFF;
    else if (address == ADDR_BITS'(SLOW_ADDRESS)) wait_length = {12'd0, wait_states} + 16'd8;
    else wait_length = {12'd0, wait_states};
  endfunction

  always_ff @(posedge pclk or negedge presetn) begin
    if (!presetn) begin
      for (int unsigned i = 0; i < RW_WORDS; i++) memory[i] <= '0;
      wait_count  <= 16'd0;
      wait_target <= 16'd0;
      read_data   <= '0;
      ready       <= 1'b0;
      error       <= 1'b0;
      completed   <= 1'b0;
    end
    else begin
      ready <= 1'b0;
      error <= 1'b0;

      if (psel && !penable) begin
        // Setup phase: the transfer has begun. Latch what the response will be
        // and how long it will take, so that a change on the pins mid-transfer
        // cannot alter either.
        completed   <= 1'b0;
        wait_count  <= 16'd0;
        wait_target <= wait_length(paddr);
        read_data   <= read_value(paddr);
        // pslverr is not touched here. It is only valid in a cycle where
        // pready is high, and a setup phase has no response yet: asserting it
        // now would put an error on the bus one cycle before the transfer it
        // belongs to is answered.
      end
      else if (psel && penable) begin
        if (!completed && wait_count >= wait_target) begin
          // Completing cycle. It runs once per transfer; a penable that
          // outlives the response cannot repeat it.
          completed <= 1'b1;
          ready <= 1'b1;
          error <= in_unmapped || (paddr[1:0] != 2'b00);
          read_data <= read_value(paddr);
          if (pwrite && in_read_write) begin
            if (strobes_enable) begin
              for (int lane = 0; lane < 4; lane++) begin
                if (pstrb[lane]) memory[paddr[ADDR_BITS-1:2]][8*lane +: 8] <= pwdata[8*lane +: 8];
              end
            end
            else begin
              memory[paddr[ADDR_BITS-1:2]] <= pwdata;
            end
          end
        end
        else begin
          wait_count <= wait_count + 16'd1;
        end
      end
      else begin
        wait_count <= 16'd0;
      end
    end
  end

  assign prdata  = read_data;
  assign pready  = ready;
  assign pslverr = error;

endmodule : valakhilya_apb_register_block
