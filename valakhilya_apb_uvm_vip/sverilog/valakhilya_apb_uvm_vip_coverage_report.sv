// ---------------------------------------------------------------------------
//  A Valakhilya Consulting Production - www.valakhilya.in
//  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
// ---------------------------------------------------------------------------

// File    : valakhilya_apb_uvm_vip_coverage_report.sv
// Purpose : one table of both subscribers, and the joint transfer counts.
// Version : 3.0.1
`ifndef VALAKHILYA_APB_UVM_VIP_COVERAGE_REPORT_GUARD
`define VALAKHILYA_APB_UVM_VIP_COVERAGE_REPORT_GUARD

class valakhilya_apb_uvm_vip_coverage_report extends uvm_component;

  `uvm_component_utils(valakhilya_apb_uvm_vip_coverage_report)

  // The document calls these two members exports. They are analysis
  // implementations: the monitors write into them, and each is forwarded to
  // the subscriber it belongs to, so that one connection per monitor reaches
  // both the scoreboard and the coverage subscriber.
  // uvm_analysis_imp_master and uvm_analysis_imp_slave, not the plain
  // uvm_analysis_imp: the plain type forwards to a method called write(), and
  // this class implements write_master() and write_slave(). They are declared
  // once in the package, where the scoreboard uses them too.
  uvm_analysis_imp_master #(valakhilya_apb_uvm_vip_master_transaction,
                            valakhilya_apb_uvm_vip_coverage_report) master_export;
  uvm_analysis_imp_slave  #(valakhilya_apb_uvm_vip_slave_transaction,
                            valakhilya_apb_uvm_vip_coverage_report) slave_export;

  valakhilya_apb_uvm_vip_master_coverage master_coverage[$];
  valakhilya_apb_uvm_vip_slave_coverage  slave_coverage[$];

  int unsigned coverage_goal_percentage;
  int unsigned num_master_transfers;
  int unsigned num_slave_transfers;
  int unsigned num_master_errors;
  int unsigned num_slave_errors;
  real master_coverage_percentage;
  real slave_coverage_percentage;

  function new(string name, uvm_component parent);
    super.new(name, parent);
    master_export              = null;
    slave_export               = null;
    coverage_goal_percentage   = 0;
    num_master_transfers       = 0;
    num_slave_transfers        = 0;
    num_master_errors          = 0;
    num_slave_errors           = 0;
    master_coverage_percentage = 0.0;
    slave_coverage_percentage  = 0.0;
  endfunction : new

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    master_export = new("master_export", this);
    slave_export  = new("slave_export", this);
    if (!uvm_config_db #(int unsigned)::get(this, "", "coverage_goal_percentage",
                                            coverage_goal_percentage)) begin
      coverage_goal_percentage = 0;
    end
  endfunction : build_phase

  virtual function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    // The subscribers are found by hierarchy rather than passed in, so a test
    // that adds an agent of its own is covered without changing the report.
    begin
      uvm_component comps[$];
      uvm_root::get().find_all("*master_coverage*", comps);
      foreach (comps[i]) begin
        valakhilya_apb_uvm_vip_master_coverage found;
        if ($cast(found, comps[i])) master_coverage.push_back(found);
      end
      comps.delete();
      uvm_root::get().find_all("*slave_coverage*", comps);
      foreach (comps[i]) begin
        valakhilya_apb_uvm_vip_slave_coverage found;
        if ($cast(found, comps[i])) slave_coverage.push_back(found);
      end
    end
  endfunction : connect_phase

  virtual function void write_master(valakhilya_apb_uvm_vip_master_transaction transaction);
    if (transaction == null) return;
    num_master_transfers++;
    if (transaction.resp == APB_SLVERR) num_master_errors++;
    foreach (master_coverage[i]) master_coverage[i].write(transaction);
  endfunction : write_master

  virtual function void write_slave(valakhilya_apb_uvm_vip_slave_transaction transaction);
    if (transaction == null) return;
    num_slave_transfers++;
    if (transaction.resp == APB_SLVERR) num_slave_errors++;
    foreach (slave_coverage[i]) slave_coverage[i].write(transaction);
  endfunction : write_slave

  // A difference means one monitor lost a transfer, which is a VIP fault: the
  // two sides look at the same pins and see one transfer each.
  virtual function void check_phase(uvm_phase phase);
    super.check_phase(phase);
    if (num_master_transfers != num_slave_transfers) begin
      `uvm_error("COV_REPORT",
                 $sformatf("the master monitor published %0d transfers and the slave monitor %0d",
                           num_master_transfers, num_slave_transfers))
    end
    if (num_master_errors != num_slave_errors) begin
      `uvm_error("COV_REPORT",
                 $sformatf("the master monitor saw %0d error responses and the slave monitor %0d",
                           num_master_errors, num_slave_errors))
    end
  endfunction : check_phase

  virtual function void report_phase(uvm_phase phase);
    real total;
    super.report_phase(phase);
    master_coverage_percentage = 0.0;
    slave_coverage_percentage  = 0.0;
    foreach (master_coverage[i]) master_coverage_percentage += master_coverage[i].get_coverage();
    foreach (slave_coverage[i])  slave_coverage_percentage  += slave_coverage[i].get_coverage();
    if (master_coverage.size() != 0) master_coverage_percentage /= master_coverage.size();
    if (slave_coverage.size() != 0)  slave_coverage_percentage  /= slave_coverage.size();
    `uvm_info("COV_REPORT",
              $sformatf("%s master transfers %0d, slave transfers %0d, master errors %0d, slave errors %0d, master coverage %0.2f%%, slave coverage %0.2f%%",
                        get_full_name(), num_master_transfers, num_slave_transfers,
                        num_master_errors, num_slave_errors,
                        master_coverage_percentage, slave_coverage_percentage),
              UVM_LOW)
    if (coverage_goal_percentage > 0) begin
      if (master_coverage_percentage < coverage_goal_percentage ||
          slave_coverage_percentage < coverage_goal_percentage) begin
        `uvm_error("COV_REPORT",
                   $sformatf("coverage is below the goal of %0d%%: master %0.2f%%, slave %0.2f%%",
                             coverage_goal_percentage, master_coverage_percentage,
                             slave_coverage_percentage))
      end
    end
  endfunction : report_phase

endclass : valakhilya_apb_uvm_vip_coverage_report

`endif // VALAKHILYA_APB_UVM_VIP_COVERAGE_REPORT_GUARD
