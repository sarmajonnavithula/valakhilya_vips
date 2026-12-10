// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_apb_master_stimulus.sv
// Purpose : the design under test of the slave example: an APB master.
// Version : 3.0.1

// THE DESIGN UNDER TEST
// =========================================================================
//
// The slave example turns the master example around. Here the design is the
// master and the VIP is the slave, so what is being proved is the slave: that
// it holds pready low for exactly the wait states it was told to insert, that
// it returns the data it stored, that it returns pslverr when it was told to,
// that strobes select byte lanes, and that it drops a transfer that reset
// interrupts.
//
// The master here is deliberately simple and deliberately self-checking. For
// every address it writes a known word and reads it back, and it keeps its own
// model of the memory so that it can say what the read should have returned.
// It counts three things a test then judges:
//
//   wait_mismatch_count   the slave held pready low for a number of cycles
//                         other than the one the test configured
//   data_mismatch_count   a read returned a word other than the one written
//   error_mismatch_count  pslverr disagreed with what the test expected
//
// The master drives through no clocking block: it is a design, not part of the
// testbench, and a design samples the bus at the clock edge. The VIP drives
// and samples through its own clocking blocks, so the two never contend.
// =========================================================================

`ifndef VALAKHILYA_APB_MASTER_STIMULUS_GUARD
`define VALAKHILYA_APB_MASTER_STIMULUS_GUARD

module valakhilya_apb_master_stimulus #(
  parameter int unsigned ADDR_BITS = 12
) (
  input  logic                    pclk,
  input  logic                    presetn,

  output logic [ADDR_BITS-1:0]    paddr,
  output logic                    psel,
  output logic                    penable,
  output logic                    pwrite,
  output logic [31:0]             pwdata,
  output logic [3:0]              pstrb,
  output logic [2:0]              pprot,

  input  logic [31:0]             prdata,
  input  logic                    pready,
  input  logic                    pslverr,

  // ---- what the test asks this master to do ----------------------------

  input  logic                    start,
  input  int unsigned             num_transfers,
  input  logic [31:0]             base_address,
  input  int unsigned             expected_wait_states,
  input  logic                    expect_error,
  input  logic                    partial_writes,

  // ---- what this master observed ---------------------------------------

  output logic                    done,
  output int unsigned             completed_transfers,
  output int unsigned             observed_wait_states,
  output int unsigned             wait_mismatch_count,
  output int unsigned             data_mismatch_count,
  output int unsigned             error_mismatch_count
);

  // The word this master writes at index i. A recognisable pattern with no
  // two neighbouring words alike, so a read that returns its neighbour's data
  // is a mismatch rather than a coincidence.
  function automatic logic [31:0] write_data(int unsigned index);
    return 32'hCAFE_F00D ^ (index * 32'h0001_0101);
  endfunction

  // The byte strobe for index i when partial writes are on: the low half, then
  // the high half, alternating, so both halves of the merge are exercised.
  function automatic logic [3:0] write_strb(int unsigned index);
    if (!partial_writes) return 4'b1111;
    return (index % 2 == 0) ? 4'b0011 : 4'b1100;
  endfunction

  // What a word holds after a write of data through strb. A lane whose strobe
  // is low keeps what it had.
  function automatic logic [31:0] merge(logic [31:0] old_word,
                                        logic [31:0] new_data,
                                        logic [3:0]  strb);
    logic [31:0] merged;
    merged = old_word;
    for (int unsigned lane = 0; lane < 4; lane++) begin
      if (strb[lane]) merged[lane*8 +: 8] = new_data[lane*8 +: 8];
    end
    return merged;
  endfunction

  // This master's own model of the memory.
  logic [31:0] model[logic [31:0]];

  int unsigned wait_mismatches;
  int unsigned data_mismatches;
  int unsigned error_mismatches;
  int unsigned completed;

  assign wait_mismatch_count  = wait_mismatches;
  assign data_mismatch_count  = data_mismatches;
  assign error_mismatch_count = error_mismatches;
  assign completed_transfers  = completed;

  // ---- the transfer primitives -----------------------------------------

  // One setup phase, then into the access phase.
  task automatic begin_transfer(logic [31:0] address,
                                logic        write,
                                logic [31:0] data,
                                logic [3:0]  strb);
    paddr   <= address[ADDR_BITS-1:0];
    pwrite  <= write;
    pwdata  <= data;
    pstrb   <= strb;
    pprot   <= 3'b000;
    psel    <= 1'b1;
    penable <= 1'b0;
    @(posedge pclk);
    penable <= 1'b1;
  endtask

  // Wait for pready, counting the access cycles that carried penable high with
  // pready low. Those are the wait states, and a count of zero means the slave
  // answered in the first access cycle.
  task automatic wait_for_ready(output int unsigned waits,
                                output logic        error);
    waits = 0;
    @(posedge pclk);
    while (pready !== 1'b1) begin
      waits = waits + 1;
      @(posedge pclk);
      if (presetn !== 1'b1) begin
        error = 1'b1;
        return;
      end
    end
    error = pslverr;
  endtask

  // After a transfer has been cut by reset, the bus is not driven again until
  // reset has been released and one cycle has passed. Without this the next
  // transfer would be offered while the bus is still in reset and would be cut
  // as well, turning one interrupted transfer into a run of them.
  task automatic wait_out_of_reset();
    while (presetn !== 1'b1) @(posedge pclk);
    @(posedge pclk);
  endtask

  task automatic end_transfer();
    psel    <= 1'b0;
    penable <= 1'b0;
    pstrb   <= 4'b0000;
    pwdata  <= '0;
  endtask

  // ---- the run ----------------------------------------------------------

  initial begin
    paddr   = '0;
    psel    = 1'b0;
    penable = 1'b0;
    pwrite  = 1'b0;
    pwdata  = '0;
    pstrb   = '0;
    pprot   = '0;
    done    = 1'b0;
    observed_wait_states = 0;
    wait_mismatches  = 0;
    data_mismatches  = 0;
    error_mismatches = 0;
    completed        = 0;

    forever begin
      // One run per start pulse. A run that reset interrupts is abandoned and
      // a fresh start is waited for, which is what makes the reset test able
      // to cut a transfer in half.
      @(posedge pclk);
      while (presetn !== 1'b1 || start !== 1'b1) @(posedge pclk);

      done = 1'b0;
      completed = 0;
      for (int unsigned index = 0; index < num_transfers; index++) begin
        logic [31:0] address;
        logic [31:0] data;
        logic [3:0]  strb;
        int unsigned waits;
        logic        error;
        bit          aborted;

        address = base_address + (index * 4);
        data    = write_data(index);
        strb    = write_strb(index);
        aborted = 1'b0;

        // ---- the write ----
        begin_transfer(address, 1'b1, data, strb);
        wait_for_ready(waits, error);
        if (presetn !== 1'b1) begin
          aborted = 1'b1;
        end else begin
          observed_wait_states = waits;
          if (waits != expected_wait_states) begin
            wait_mismatches = wait_mismatches + 1;
            $display("[MASTER_DUT] wait mismatch at 0x%08h: %0d cycles, expected %0d",
                     address, waits, expected_wait_states);
          end
          if (error !== expect_error) begin
            error_mismatches = error_mismatches + 1;
            $display("[MASTER_DUT] pslverr %0b at 0x%08h, expected %0b",
                     error, address, expect_error);
          end
          // A write the slave refused must not be stored.
          if (!error) begin
            if (!model.exists(address)) model[address] = '0;
            model[address] = merge(model[address], data, strb);
          end
          end_transfer();
          @(posedge pclk);
        end

        if (aborted) begin
          $display("[MASTER_DUT] transfer at 0x%08h was cut by reset and was abandoned", address);
          end_transfer();
          @(posedge pclk);
          wait_out_of_reset();
          continue;
        end

        // ---- the read back ----
        begin_transfer(address, 1'b0, '0, 4'b1111);
        wait_for_ready(waits, error);
        if (presetn !== 1'b1) begin
          $display("[MASTER_DUT] read back at 0x%08h was cut by reset and was abandoned", address);
          wait_out_of_reset();
        end else begin
          if (waits != expected_wait_states) begin
            wait_mismatches = wait_mismatches + 1;
            $display("[MASTER_DUT] wait mismatch on read at 0x%08h: %0d cycles, expected %0d",
                     address, waits, expected_wait_states);
          end
          if (error !== expect_error) begin
            error_mismatches = error_mismatches + 1;
            $display("[MASTER_DUT] pslverr %0b on read at 0x%08h, expected %0b",
                     error, address, expect_error);
          end
          // Only a successful read of a word this master has written carries
          // information about the data path.
          if (!error && model.exists(address)) begin
            if (prdata !== model[address]) begin
              data_mismatches = data_mismatches + 1;
              $display("[MASTER_DUT] data mismatch at 0x%08h: read 0x%08h, expected 0x%08h",
                       address, prdata, model[address]);
            end
          end
          completed = completed + 1;
        end
        end_transfer();
        @(posedge pclk);
      end
      done = 1'b1;
    end
  end

endmodule : valakhilya_apb_master_stimulus

`endif // VALAKHILYA_APB_MASTER_STIMULUS_GUARD
