// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_callback_test.sv
// Purpose : a user callback on the master driver, counting and inspecting requests.
// Version : 3.0.1

// A USER CALLBACK
// =========================================================================
//
// The callback below is what a user writes: it extends the VIP's callback
// class, overrides one hook, and is attached with the standard UVM call. It
// counts every request the driver prepares and checks that the address is
// inside the window the test drives.
//
// The VIP is unchanged by this test. That is the point of the hook: a test
// adds behaviour at the driver without editing the driver.
//
// =========================================================================

`ifndef VALAKHILYA_CALLBACK_TEST_GUARD
`define VALAKHILYA_CALLBACK_TEST_GUARD

class valakhilya_counting_callback extends valakhilya_apb_uvm_vip_master_driver_callback;

  `uvm_object_utils(valakhilya_counting_callback)

  int unsigned requests_seen;
  int unsigned out_of_window;
  bit [31:0]   addr_high;

  function new(string name = "valakhilya_counting_callback");
    super.new(name);
    requests_seen = 0;
    out_of_window = 0;
    addr_high     = 32'h0000_07FF;
  endfunction : new

  virtual function void prepare_request(valakhilya_apb_uvm_vip_master_transaction req);
    requests_seen++;
    if (req.address > addr_high) begin
      out_of_window++;
      `uvm_error("CALLBACK",
                 $sformatf("request %0d is outside the window: 0x%08h above 0x%08h",
                           requests_seen, req.address, addr_high))
    end
    if (requests_seen <= 3) begin
      `uvm_info("CALLBACK",
                $sformatf("prepare_request %0d: %s", requests_seen, req.convert2string()),
                UVM_HIGH)
    end
  endfunction : prepare_request

endclass : valakhilya_counting_callback

class valakhilya_callback_test extends valakhilya_base_test;

  `uvm_component_utils(valakhilya_callback_test)

  valakhilya_counting_callback callback;

  function new(string name = "valakhilya_callback_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction : new

  virtual function void end_of_elaboration_phase(uvm_phase phase);
    super.end_of_elaboration_phase(phase);
    callback = valakhilya_counting_callback::type_id::create("callback");
    if (env.master_agt[0].driver == null) begin
      `uvm_fatal("TEST", "the master agent has no driver; a callback needs an active agent")
    end
    uvm_callbacks #(valakhilya_apb_uvm_vip_master_driver,
                    valakhilya_apb_uvm_vip_master_driver_callback)::add(
        env.master_agt[0].driver, callback);
  endfunction : end_of_elaboration_phase

  virtual task run_test_body();
    valakhilya_back_to_back_sequence seq;
    seq = valakhilya_back_to_back_sequence::type_id::create("seq");
    if (!seq.randomize() with { base_address == 32'h0000_0100; num_words == 8; }) begin
      `uvm_fatal("TEST", "the sequence could not be randomized")
    end
    seq.start(env.master_agt[0].sequencer);

    if (callback.requests_seen == 0) begin
      `uvm_error("TEST", "the callback saw no requests; it was not called")
    end
    `uvm_info("TEST", $sformatf("the callback saw %0d requests, %0d outside the window",
                                callback.requests_seen, callback.out_of_window), UVM_MEDIUM)
  endtask : run_test_body

endclass : valakhilya_callback_test

`endif // VALAKHILYA_CALLBACK_TEST_GUARD
