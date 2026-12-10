# ---------------------------------------------------------------------------
#  A Valakhilya Consulting Production - www.valakhilya.in
#  valakhilya_apb_uvm_vip : UVM verification IP for AMBA APB3 and APB4
# ---------------------------------------------------------------------------
#
# File    : Makefile
# Purpose : one Makefile for both examples of the VIP.

# Version : 3.0.1
#
# TWO EXAMPLES, ONE MAKEFILE
# =========================================================================
#
# The VIP has two sides, so the example has two halves, and this one Makefile
# runs either of them:
#
#   VIP=master   the design under test is a slave; the VIP is the master that
#                drives it. This is the example that proves the master side.
#
#   VIP=slave    the design under test is a master; the VIP is the slave that
#                answers it. This is the example that proves the slave side.
#
# Only one is compiled and run at a time. The two are separate compilations
# with separate snapshots, separate logs and separate waveforms, so neither can
# affect the other and both may be built at once by different invocations.
#
# TARGETS
#   make VIP=master build          compile and elaborate that example
#   make VIP=master run TEST=<n>   run one test, keeping its log and waveform
#   make VIP=master regress        every test of that example, every seed
#   make VIP=master wave TEST=<n>  run one test with the waveform viewer open
#   make VIP=master logs           tar that example's logs
#   make logs                      tar the logs of BOTH examples
#   make VIP=master list           the tests and seeds of that example
#   make clean                     remove build products; never the logs
#   make help                      this list, with the variables that change it
#
# Every run writes a waveform and a log. The waveform is for a human; the log
# is what a machine reads, so the log carries the transactions as well as the
# pins.

# A recipe that pipes a tool's output through tee must fail when the tool fails,
# not when tee does. pipefail gives the pipeline the status of the first failing
# command, which is the tool.
SHELL := /bin/bash
.SHELLFLAGS := -o pipefail -c

.DEFAULT_GOAL := help

XILINX_VIVADO ?= /tools/Xilinx/Vivado/2022.2
XVLOG  := $(XILINX_VIVADO)/bin/xvlog
XELAB  := $(XILINX_VIVADO)/bin/xelab
XSIM   := $(XILINX_VIVADO)/bin/xsim

RELEASE ?= valakhilya_apb_uvm_vip_v3.0.1
PASS    ?= pass1

# ---- which example --------------------------------------------------------

VALID_VIPS := master slave
VIP ?= master
ifeq ($(filter $(VIP),$(VALID_VIPS)),)
  $(error VIP must be one of: $(VALID_VIPS) (got '$(VIP)'))
endif

EXAMPLE := $(CURDIR)/../$(VIP)_vip

# Tests, and the one test whose expected result is a UVM_FATAL. Only the master
# example has a test that is scored on a fatal; the slave example's tests are
# all scored on UVM_ERROR being zero.
ifeq ($(VIP),master)
  TESTS := \
    valakhilya_single_transfer_test \
    valakhilya_ral_test \
    valakhilya_back_to_back_test \
    valakhilya_strobe_test \
    valakhilya_wait_state_test \
    valakhilya_error_response_test \
    valakhilya_reset_during_transfer_test \
    valakhilya_pready_timeout_test \
    valakhilya_apb3_test \
    valakhilya_apb4_test \
    valakhilya_random_regression_test \
    valakhilya_callback_test
  EXPECT_FATAL := valakhilya_pready_timeout_test
  DEFAULT_TEST := valakhilya_single_transfer_test
else
  TESTS := \
    valakhilya_slave_single_transfer_test \
    valakhilya_slave_wait_state_test \
    valakhilya_slave_error_response_test \
    valakhilya_slave_strobe_test \
    valakhilya_slave_apb3_test \
    valakhilya_slave_reset_during_transfer_test
  EXPECT_FATAL :=
  DEFAULT_TEST := valakhilya_slave_single_transfer_test
endif

TEST  ?= $(DEFAULT_TEST)
SEED  ?= 1
SEEDS ?= 1 2 3 4 5

# ---- the sources of the chosen example ------------------------------------

# Assertions are ON for every target, as agreed: they cost nothing at run time
# and catch what a class cannot. The define may also be put in tb_defines.sv.
DEFINES  := -d VALAKHILYA_APB_UVM_VIP_INTERFACE_ASSERTIONS_ENABLE
DEFINES  += -d VALAKHILYA_APB_UVM_VIP_CALLBACKS_ENABLE
DEFINES  += -d UVM_NO_DPI

COMMON_DIR := $(CURDIR)/../../sverilog

# Order matters: the interface first, then the package, then the module that
# imports it. The control bundle is compiled after the package because it names
# nothing from it, and before the top so that the top may instantiate it.
COMMON_SOURCES := \
  $(COMMON_DIR)/valakhilya_apb_uvm_vip_interface.sv \
  $(COMMON_DIR)/valakhilya_apb_uvm_vip_package.sv

TB_CONTROL_IF := $(wildcard $(EXAMPLE)/tb/*control_if.sv)
TB_PACKAGE    := $(wildcard $(EXAMPLE)/tb/*tb_package.sv)
TB_TOP        := $(EXAMPLE)/tb/tb_top.sv
DUT_SOURCES   := $(wildcard $(EXAMPLE)/rtl/*.sv)

SOURCES := $(COMMON_SOURCES) $(TB_CONTROL_IF) $(TB_PACKAGE) $(TB_TOP) $(DUT_SOURCES)

INCDIRS := -i $(COMMON_DIR) -i $(EXAMPLE)/tb -i $(EXAMPLE)/sequences -i $(EXAMPLE)/tests

SNAPSHOT := tb_$(VIP)
WORK_DIR := $(CURDIR)/work/$(VIP)
LOG_DIR  := $(CURDIR)/logs/$(VIP)
WAVE_DIR := $(CURDIR)/waves/$(VIP)

.PHONY: help build run regress wave logs logs-master logs-slave list clean \
        check-xvlog check-xsim check-vip

check-vip:
	@test -d $(EXAMPLE) || { \
	  echo "ERROR: no example directory $(EXAMPLE) for VIP=$(VIP)."; exit 2; }

# The simulator is not on every machine. Say so once, plainly, instead of
# letting every target fail with a shell error that reads like a test failure.
check-xvlog:
	@test -x $(XVLOG) || { \
	  echo "ERROR: no simulator at $(XILINX_VIVADO)."; \
	  echo "       Set XILINX_VIVADO to the Vivado installation, or run this"; \
	  echo "       Makefile on a machine where the tool is installed."; \
	  exit 2; }

check-xsim:
	@test -x $(XSIM) || { \
	  echo "ERROR: no simulator at $(XILINX_VIVADO)."; \
	  echo "       Set XILINX_VIVADO to the Vivado installation, or run this"; \
	  echo "       Makefile on a machine where the tool is installed."; \
	  exit 2; }

build: check-vip check-xvlog
	@mkdir -p $(WORK_DIR) $(LOG_DIR) $(WAVE_DIR)
	cd $(WORK_DIR) && $(XVLOG) -sv -L uvm $(DEFINES) $(INCDIRS) $(SOURCES) 2>&1 | tee $(LOG_DIR)/build_xvlog.log
	cd $(WORK_DIR) && $(XELAB) -L uvm -relax -debug typical \
	  --timescale 1ns/1ps tb_top -s $(SNAPSHOT) 2>&1 | tee $(LOG_DIR)/build_xelab.log

run: check-vip check-xsim
	@mkdir -p $(WORK_DIR) $(LOG_DIR) $(WAVE_DIR)
	cd $(WORK_DIR) && $(XSIM) $(SNAPSHOT) -testplusarg UVM_TESTNAME=$(TEST) -sv_seed $(SEED) \
	  -wdb $(WAVE_DIR)/$(TEST)_seed$(SEED).wdb \
	  -tclbatch $(CURDIR)/xsim_run.tcl \
	  -log $(LOG_DIR)/$(TEST)__seed$(SEED).log

wave: check-vip check-xsim
	@mkdir -p $(WORK_DIR) $(LOG_DIR) $(WAVE_DIR)
	cd $(WORK_DIR) && $(XSIM) $(SNAPSHOT) -testplusarg UVM_TESTNAME=$(TEST) -sv_seed $(SEED) \
	  -wdb $(WAVE_DIR)/$(TEST)_seed$(SEED).wdb \
	  -gui -tclbatch $(CURDIR)/xsim_wave.tcl

regress: check-vip check-xsim
	@test -d $(WORK_DIR)/xsim.dir/$(SNAPSHOT) || { \
	  echo "ERROR: no elaborated snapshot '$(SNAPSHOT)' for VIP=$(VIP). Run 'make VIP=$(VIP) build' first."; \
	  exit 2; }
	@mkdir -p $(LOG_DIR) $(WAVE_DIR)
	@passed=0; failed=0; \
	for test in $(TESTS); do \
	  for seed in $(SEEDS); do \
	    log=$(LOG_DIR)/$${test}__seed$${seed}.log; \
	    ( cd $(WORK_DIR) && $(XSIM) $(SNAPSHOT) \
	      -testplusarg UVM_TESTNAME=$$test -sv_seed $$seed \
	      -wdb $(WAVE_DIR)/$$test_seed$$seed.wdb \
	      -tclbatch $(CURDIR)/xsim_run.tcl -log $$log ) > /dev/null 2>&1 || true; \
	    if [ -n "$(EXPECT_FATAL)" ] && [ "$$test" = "$(EXPECT_FATAL)" ]; then \
	      if grep -q "MESSAGE_MASTER_DRIVER_0010" $$log; then \
	        echo "PASS (expected fatal) $$test seed $$seed"; passed=$$((passed+1)); \
	      else \
	        echo "FAIL (fatal missing) $$test seed $$seed"; failed=$$((failed+1)); \
	      fi \
	    else \
	      if grep -qE "UVM_ERROR : +0" $$log && grep -qE "UVM_FATAL : +0" $$log \
	         && ! grep -q "TEST_TIMEOUT" $$log; then \
	        echo "PASS $$test seed $$seed"; passed=$$((passed+1)); \
	      else \
	        echo "FAIL $$test seed $$seed"; failed=$$((failed+1)); \
	      fi \
	    fi; \
	  done; \
	done; \
	echo "----------------------------------------"; \
	echo "$(VIP) regression: $$passed passed, $$failed failed"; \
	test $$failed -eq 0

# ---- logs -----------------------------------------------------------------

# Both examples, always: an iteration that compares the two sides needs both
# logs, and a log that was forgotten is an iteration spent asking for it again.
# Each tarball holds one example's logs and is named for that example.
logs: logs-master logs-slave

logs-master:
	@$(MAKE) --no-print-directory one-logs VIP=master

logs-slave:
	@$(MAKE) --no-print-directory one-logs VIP=slave

one-logs:
	@mkdir -p $(LOG_DIR)
	@ls $(LOG_DIR)/*.log >/dev/null 2>&1 || { \
	  echo "ERROR: no logs in $(LOG_DIR). Run 'make VIP=$(VIP) build' and 'make VIP=$(VIP) regress' first."; \
	  exit 2; }
	@rm -f $(RELEASE)_$(VIP)_logs_$(PASS).tar.gz
	tar czf $(RELEASE)_$(VIP)_logs_$(PASS).tar.gz -C $(LOG_DIR) .
	@echo "wrote $(RELEASE)_$(VIP)_logs_$(PASS).tar.gz"
	@echo "  $$(tar tzf $(RELEASE)_$(VIP)_logs_$(PASS).tar.gz | grep -c '\.log$$') logs, $$(stat -c %s $(RELEASE)_$(VIP)_logs_$(PASS).tar.gz) bytes"

.PHONY: one-logs

help:
	@echo "valakhilya_apb_uvm_vip example - $(RELEASE)"
	@echo ""
	@echo "  VIP=$(VIP)   (master = VIP is master, design is slave)"
	@echo "               (slave  = VIP is slave,  design is master)"
	@echo ""
	@echo "  build              compile and elaborate into $(SNAPSHOT)"
	@echo "  run                run one test: TEST=<name> SEED=<n>"
	@echo "  regress            every test of this example, every seed in SEEDS"
	@echo "  wave               run one test with the waveform viewer open"
	@echo "  logs               tar the logs of BOTH examples"
	@echo "  list               the tests and the seeds of this example"
	@echo "  clean              remove build products; never the logs"
	@echo ""
	@echo "Variables, with their defaults:"
	@echo "  VIP=$(VIP)  (one of: $(VALID_VIPS))"
	@echo "  XILINX_VIVADO=$(XILINX_VIVADO)"
	@echo "  RELEASE=$(RELEASE)   PASS=$(PASS)"
	@echo "  TEST=$(TEST)   SEED=$(SEED)"
	@echo "  SEEDS=$(SEEDS)"
	@echo ""
	@echo "A test that ends in an expected UVM_FATAL is classified separately; only"
	@echo "its marker counts as a pass. The master example has one such test."

list:
	@echo "VIP: $(VIP)"
	@echo "tests:"; for t in $(TESTS); do echo "  $$t"; done
	@echo "seeds: $(SEEDS)"

clean:
	rm -rf $(CURDIR)/work xsim.dir .Xil *.log *.wdb *.jou *.pb
