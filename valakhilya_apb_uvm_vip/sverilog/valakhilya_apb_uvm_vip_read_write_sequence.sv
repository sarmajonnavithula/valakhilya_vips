// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_apb_uvm_vip_read_write_sequence.sv
// Purpose : a mixed sequence that reads back what it wrote.
// Version : 3.0.1
`ifndef VALAKHILYA_APB_UVM_VIP_READ_WRITE_SEQUENCE_GUARD
`define VALAKHILYA_APB_UVM_VIP_READ_WRITE_SEQUENCE_GUARD

class valakhilya_apb_uvm_vip_read_write_sequence
    extends valakhilya_apb_uvm_vip_base_sequence;

  `uvm_object_utils(valakhilya_apb_uvm_vip_read_write_sequence)

  rand int unsigned write_percentage;
  bit [31:0] shadow[bit [31:0]];
  rand bit check_written;

  constraint c_write_percentage { write_percentage inside {[0:100]}; }

  function new(string name = "read_write_sequence");
    super.new(name);
    write_percentage = 50;
    check_written    = 1'b1;
  endfunction : new

  virtual task body();
    repeat (num_transactions) begin
      bit [31:0] address;
      bit [31:0] data;
      bit        as_write;
      as_write = (($urandom_range(0, 99)) < write_percentage);
      address  = pick_addr();
      if (as_write) begin
        data = $urandom();
        do_write(address, data);
        update_shadow(address, data);
      end
      else begin
        do_read(address, data);
        if (check_written && shadow.exists(address) && data !== shadow[address]) begin
          `uvm_error("RW_SEQ",
                     $sformatf("read back 0x%08h from 0x%08h after writing 0x%08h",
                               data, address, shadow[address]))
        end
      end
    end
  endtask : body

  // A read prefers an address this sequence has already written, so that the
  // read has a prediction the sequence itself made rather than one borrowed
  // from the scoreboard.
  virtual function bit [31:0] pick_addr();
    bit [31:0] addresses[$];
    if (check_written && shadow.num() != 0) begin
      addresses = shadow.find() with (item >= addr_min && item <= addr_max);
      if (addresses.size() != 0) return addresses[$urandom_range(0, addresses.size()-1)];
    end
    return word_aligned($urandom_range(addr_min, addr_max));
  endfunction : pick_addr

  virtual function void update_shadow(bit [31:0] address, bit [31:0] data);
    shadow[address] = data;
  endfunction : update_shadow

endclass : valakhilya_apb_uvm_vip_read_write_sequence

`endif // VALAKHILYA_APB_UVM_VIP_READ_WRITE_SEQUENCE_GUARD
