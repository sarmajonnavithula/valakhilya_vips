# Message identifiers

Message identifiers of the valakhilya_apb_uvm_vip verification IP.

Every message the VIP can emit carries a fixed identifier, so a log line can be looked up here, and a test can be written against an identifier rather than against wording that may be reworded later.

**52 messages in 12 categories.**

Identifier form: `VALAKHILYA_APB_UVM_VIP_MESSAGE_<CATEGORY>_<NUMBER>`, where the number is four digits and is never reused. An identifier that is retired is left as a gap, never reassigned, so an old log always resolves.

## Contents

- **Configuration** — 7 messages
- **Interface** — 2 messages
- **Master driver** — 6 messages
- **Slave driver** — 4 messages
- **Master monitor** — 6 messages
- **Slave monitor** — 4 messages
- **Sequence** — 3 messages
- **Scoreboard** — 8 messages
- **Coverage** — 3 messages
- **Register layer** — 3 messages
- **Environment** — 3 messages
- **Assertion** — 3 messages

## Severity

| Severity | Meaning in this VIP |
|---|---|
| `UVM_FATAL` | The VIP cannot continue correctly. Raised before the first clock edge where possible, so the run stops with a clear cause instead of failing later. |
| `UVM_ERROR` | A check failed, or the bus broke a rule. The test fails. |
| `UVM_WARNING` | Something the test should know about, which may still be correct. A reset in mid-transfer is the usual example. |
| `UVM_INFO` | A record of what the VIP chose to do, printed once. |


## Configuration

Raised while the environment and the agents are built and checked. Each of these means the VIP was set up in a way that cannot work, so most are fatal before the first clock edge. The pready timeout is checked here as well: every transfer carries its own in pready_timeout_cycles, 0 switches the check off for that transfer and 0 is the default, and VALAKHILYA_APB_UVM_VIP_PREADY_TIMEOUT_CYCLES_MAX is the ceiling a randomized transfer may ask for. A compiled ceiling of 0 is refused, because then no transfer could be guarded at all (CONFIGURATION_0003).

### VALAKHILYA_APB_UVM_VIP_MESSAGE_CONFIGURATION_0001

- **Severity** — `UVM_FATAL`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_CONFIGURATION_0001] neither master_configuration nor slave_configuration is set for %m`
- **Indicates** — An agent was built without a configuration object, so it cannot know whether it drives the bus, answers on it or only observes it.
- **Emitted from** — build_phase of the agent
- **Recommended action** — Set the configuration with uvm_config_db before the environment is built. The agent cannot guess its role.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_CONFIGURATION_0002

- **Severity** — `UVM_ERROR`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_CONFIGURATION_0002] both master_configuration and slave_configuration are set for %m`
- **Indicates** — One agent was given both roles at once. The two drivers would contend for the same pins in the same cycle.
- **Emitted from** — build_phase of the agent
- **Recommended action** — Set exactly one configuration per agent instance. A bus port has one master role and one slave role, never both.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_CONFIGURATION_0003

- **Severity** — `UVM_WARNING`
- **Format** — `[ID] VALAKHILYA_APB_UVM_VIP_PREADY_TIMEOUT_CYCLES_MAX is 0 for %m: no transaction can ask for hang detection`
- **Indicates** — The compiled ceiling on pready_timeout_cycles is 0, so every transaction, randomized or set by hand, is forced to 0 and the master monitor can never declare a transfer hung. A bus that stops moving is then reported only by the simulator's own time limit, with no address and no direction.
- **Emitted from** — check_config() of the master monitor, called from the build phase of the agent
- **Recommended action** — Leave it alone if the test deliberately runs with hang detection out of reach. Otherwise raise VALAKHILYA_APB_UVM_VIP_PREADY_TIMEOUT_CYCLES_MAX above 0 and set pready_timeout_cycles on the transactions that want the check. The define is a ceiling, not the timeout itself: the timeout a transfer uses is its own pready_timeout_cycles field, and 0 there means no check.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_CONFIGURATION_0004

- **Severity** — `UVM_ERROR`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_CONFIGURATION_0004] min_idle_cycles %0d is greater than max_idle_cycles %0d for %m`
- **Indicates** — The idle-gap range is inverted, so no gap can be drawn from it.
- **Emitted from** — check_configuration in the master driver
- **Recommended action** — Set min_idle_cycles below or equal to max_idle_cycles.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_CONFIGURATION_0005

- **Severity** — `UVM_FATAL`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_CONFIGURATION_0005] data_width %0d is not supported; this VIP implements a 32-bit APB data bus`
- **Indicates** — A data width other than the one this phase of the VIP implements was requested.
- **Emitted from** — build_phase of the environment
- **Recommended action** — Use the 32-bit configuration, or extend the VIP. The width is a protocol constant, not a run-time choice.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_CONFIGURATION_0006

- **Severity** — `UVM_FATAL`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_CONFIGURATION_0006] %0d master agents configured but VALAKHILYA_APB_UVM_VIP_MAX_MASTERS is %0d`
- **Indicates** — More agents were configured than the compiled maximum allows.
- **Emitted from** — end_of_elaboration_phase of the environment
- **Recommended action** — Raise VALAKHILYA_APB_UVM_VIP_MAX_MASTERS with a plusarg, or in a user unit compiled before the package.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_CONFIGURATION_0007

- **Severity** — `UVM_WARNING`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_CONFIGURATION_0007] coverage_enable is 0 for %m: no functional coverage will be collected`
- **Indicates** — Coverage was disabled, so the run proves nothing about which protocol cases were exercised.
- **Emitted from** — build_phase of the coverage subscriber
- **Recommended action** — Expected in a fast regression. Confirm it was intended before signing off a coverage run.


## Interface

Raised about the virtual interface handle itself, before any transfer happens.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_INTERFACE_0001

- **Severity** — `UVM_FATAL`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_INTERFACE_0001] virtual interface handle is null in %m; the interface was not set with uvm_config_db`
- **Indicates** — The agent holds no handle to the interface, so it can neither drive nor sample a pin.
- **Emitted from** — build_phase of any agent, driver or monitor
- **Recommended action** — Set the interface in the test with uvm_config_db#(virtual valakhilya_apb_uvm_vip_interface)::set before the environment is built.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_INTERFACE_0002

- **Severity** — `UVM_ERROR`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_INTERFACE_0002] APB4 signal driven while protocol_version is APB3: %s`
- **Indicates** — The configuration says APB3, where pstrb and pprot do not exist, but the VIP drove them. Any check against those signals would report faults on a bus that is behaving correctly for APB3.
- **Emitted from** — run_phase of the master driver
- **Recommended action** — Select APB4 when the design drives pstrb or pprot, or restrict the checks with the protocol_version of the configuration.


## Master driver

The master driver reports the states a sequence item can end in. Two of them change what the rest of the test should expect — a reset in mid-transfer, and a protocol violation by the slave — so neither is silent.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_MASTER_DRIVER_0001

- **Severity** — `UVM_INFO`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_MASTER_DRIVER_0001] master driver for %m released from reset; waiting for items`
- **Indicates** — The driver reached its run loop and is about to start taking items. The first line to look for when confirming an agent was built and the reset released.
- **Emitted from** — run_phase of the master driver
- **Recommended action** — None. Informational.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_MASTER_DRIVER_0002

- **Severity** — `UVM_WARNING`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_MASTER_DRIVER_0002] transfer abandoned because presetn fell in its access phase: address 0x%08h direction %s data 0x%08h`
- **Indicates** — Reset arrived while a transfer was in progress. The pins have been returned to their reset values and the item is completed with APB_OKAY so the sequence does not hang; the transfer never reached the slave and must not be counted by the scoreboard.
- **Emitted from** — drive_access in the master driver
- **Recommended action** — None, if the test resets the bus between sequences. In a reset test this is the expected message; anywhere else it means the reset came too early.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_MASTER_DRIVER_0003

- **Severity** — `UVM_ERROR`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_MASTER_DRIVER_0003] pready sampled high during the setup phase: the slave accepted a transfer it was never offered`
- **Indicates** — pready is only meaningful in the access phase. A high level in setup means either the design holds pready high permanently or the sampling edge is wrong.
- **Emitted from** — drive_setup in the master driver
- **Recommended action** — Check the slave: pready must be low while penable is low. If pready is tied high the design cannot delay a transfer, and the wait-state behaviour is untested.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_MASTER_DRIVER_0004

- **Severity** — `UVM_WARNING`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_MASTER_DRIVER_0004] pslverr returned with response APB_OKAY: address 0x%08h`
- **Indicates** — The slave flagged an error on a transfer the driver recorded as successful, so the two views of the same transfer disagree.
- **Emitted from** — sample_response in the master driver
- **Recommended action** — Inspect the slave driver: it must set the response of the item as well as the pslverr pin.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_MASTER_DRIVER_0005

- **Severity** — `UVM_ERROR`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_MASTER_DRIVER_0005] item received while presetn is low; transfer deferred until reset is released`
- **Indicates** — A sequence issued a transfer during reset. It was held rather than driven, so the sequence still completes, but the timing the test assumed has moved.
- **Emitted from** — run_phase of the master driver
- **Recommended action** — Gate the sequence on reset, or accept the delay. Repeating this in a loop means the test is fighting the reset.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_MASTER_DRIVER_0006

- **Severity** — `UVM_INFO`, verbosity `UVM_NONE` (printed at every verbosity setting)
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_MASTER_DRIVER_0006] substitute_read_data callback replaced the captured value: address 0x%08h captured 0x%08h replaced 0x%08h`
- **Indicates** — A substitute_read_data callback rewrote the data the design returned, before the transaction was published to the analysis port. The value the test and the scoreboard compare is the replacement, not the captured value. Reported at UVM_NONE so it appears in every log at every verbosity setting, because its whole purpose is to make an otherwise invisible substitution visible.
- **Emitted from** — drive_access in the master driver, once per read whose value a callback changed
- **Recommended action** — None expected. This hook exists for a model that returns a value the design does not, such as a device with a scrambled read path a test wants to undo. Anything else is discouraged: the substitution hides what the design actually did, and a design defect this hook hides is a defect the test will never report. If this appears in a log where no callback was intended, find the registration and remove it. A permanent one means the scoreboard compares against something the design never produced.


## Slave driver

The slave driver answers transfers and decides the response and the wait states. These messages describe the choices it makes on the user's behalf.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_SLAVE_DRIVER_0001

- **Severity** — `UVM_INFO`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_SLAVE_DRIVER_0001] slave %m started in %s mode`
- **Indicates** — Which answering path this slave is on: autonomous, where it maintains its own memory, or reactive, where a response sequence supplies every answer.
- **Emitted from** — run_phase of the slave driver
- **Recommended action** — None. Informational, and the quickest confirmation that the mode reached the agent.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_SLAVE_DRIVER_0002

- **Severity** — `UVM_WARNING`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_SLAVE_DRIVER_0002] %s to address 0x%08h lies outside the memory map and was not stored`
- **Indicates** — A write fell outside the memory map, so the slave answered in the configured way — zeros or SLVERR — and kept nothing.
- **Emitted from** — serve_transfer in the slave driver
- **Recommended action** — Expected in an out-of-range test. In a normal run it means the sequence addresses the wrong space.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_SLAVE_DRIVER_0003

- **Severity** — `UVM_ERROR`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_SLAVE_DRIVER_0003] penable asserted without psel; the slave answered nothing`
- **Indicates** — An access phase arrived with no select. This is the one ordering rule APB never allows, and the slave cannot answer a transfer that was never started.
- **Emitted from** — run_phase of the slave driver
- **Recommended action** — Look at the master driver and the interface connection. A penable without psel is a wiring or sampling fault, not a design fault.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_SLAVE_DRIVER_0004

- **Severity** — `UVM_INFO`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_SLAVE_DRIVER_0004] reactive mode: response sequence supplied %0d answers, %0d were defaulted`
- **Indicates** — Summary of the reactive path at the end of the run: how many answers came from the sequence and how many fell back to the default response.
- **Emitted from** — report_phase of the slave driver
- **Recommended action** — A non-zero defaulted count means the response sequence ran dry. Check the length of the response queue against the number of transfers.


## Master monitor

The master monitor reports what it saw on the pins, including the two ways a transfer can end without being published.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_MASTER_MONITOR_0001

- **Severity** — `UVM_FATAL`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_MASTER_MONITOR_0001] pready did not rise within %0d access-phase cycles: address 0x%08h direction %s data 0x%08h; the transfer is hung and the run ends here`
- **Indicates** — The bus hung. psel and penable stayed high while pready stayed low past the threshold the transfer itself asked for in pready_timeout_cycles, so the transfer never completed. A timeout is not in the APB specification: a legal transfer always ends, so nothing in this VIP can continue past the point where the bus stops moving. The report is fatal for that reason, and it names the address, the direction, the data and the cycles waited, which is the whole diagnosis a hang needs.
- **Emitted from** — collect_transfer in the master monitor, once, when a transfer with pready_timeout_cycles above 0 exceeds that many access-phase cycles
- **Recommended action** — Check that the slave agent is enabled and connected, that the responder is not waiting for a stimulus it never received, and that pclk is still toggling. Raise pready_timeout_cycles on the transaction, up to VALAKHILYA_APB_UVM_VIP_PREADY_TIMEOUT_CYCLES_MAX, for a design that legitimately needs a very long answer. A value of 0 keeps the check off entirely, which is the default and the right setting only for a test whose subject is a long or unbounded wait.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_MASTER_MONITOR_0002

- **Severity** — `UVM_WARNING`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_MASTER_MONITOR_0002] transfer terminated by reset and dropped: address 0x%08h direction %s at time %0t`
- **Indicates** — Reset ended a transfer before pready was sampled. Nothing is published, so the scoreboard never expects data for it.
- **Emitted from** — collect_transfer in the master monitor
- **Recommended action** — Expected in a reset test. Elsewhere it means the reset arrived with a transfer still outstanding.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_MASTER_MONITOR_0003

- **Severity** — `UVM_WARNING`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_MASTER_MONITOR_0003] unknown value on control pin %s while psel was high at time %0t`
- **Indicates** — A control pin carried X or Z during a selected transfer. The transfer is still published with the known fields, but the values are unreliable.
- **Emitted from** — sample_access_phase in the master monitor
- **Recommended action** — Find the undriven or multiply driven pin. A common cause is two agents on one interface with neither configured as passive.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_MASTER_MONITOR_0004

- **Severity** — `UVM_ERROR`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_MASTER_MONITOR_0004] pslverr asserted with pready low at address 0x%08h`
- **Indicates** — The error flag was raised on a cycle where the transfer had not completed, so the error belongs to no transfer.
- **Emitted from** — sample_access_phase in the master monitor
- **Recommended action** — Check the slave: pslverr is valid only in the cycle where pready and penable are both high.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_MASTER_MONITOR_0005

- **Severity** — `UVM_INFO`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_MASTER_MONITOR_0005] %m published %0d transfers, dropped %0d on reset`
- **Indicates** — The end-of-run count for this monitor, which is the figure a coverage or scoreboard discrepancy is reconciled against. There is no timeout figure here: a timeout is fatal, so a run that reached report_phase never had one.
- **Emitted from** — report_phase of the master monitor
- **Recommended action** — Compare with the sequence count and with the number of coverage samples. Three equal numbers mean nothing was lost.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_MASTER_MONITOR_0006

- **Severity** — `UVM_INFO`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_MASTER_MONITOR_0006] master statistics for %m: %0d transactions, %0d successful, %0d with error response, %0d busy cycles, average %0.2f busy cycles per completed transaction`
- **Indicates** — The end-of-run summary printed by the report phase. It is emitted unconditionally, including for a run in which every transaction failed, because a zero is a result and an absent line is not.
- **Emitted from** — report_phase of the master monitor
- **Recommended action** — Read it against the run: attempted should equal the sequence count, successful plus error response should equal attempted when nothing was dropped, and a high average points at a slave that inserts too many wait states. Any dropped counts are reported separately.


## Slave monitor

The slave monitor samples the same pins from the answering side, so it catches faults the master side cannot see.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_SLAVE_MONITOR_0001

- **Severity** — `UVM_WARNING`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_SLAVE_MONITOR_0001] prdata carried unknown bits while pready was high: address 0x%08h mask 0x%08h`
- **Indicates** — Read data was not fully driven in the cycle the transfer completed. The known bits are published, the unknown ones zeroed.
- **Emitted from** — collect_transfer in the slave monitor
- **Recommended action** — Check the read path of the design. Partially driven prdata usually means an incomplete case statement in the register decode.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_SLAVE_MONITOR_0002

- **Severity** — `UVM_WARNING`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_SLAVE_MONITOR_0002] reset during the access phase of a %s to address 0x%08h; transfer dropped`
- **Indicates** — The slave side saw the transfer end without completing, which matches what the master side saw. Both monitors dropping the same transfer is what keeps the scoreboard consistent.
- **Emitted from** — collect_transfer in the slave monitor
- **Recommended action** — Expected during reset tests. Compare the count with the master monitor's dropped count.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_SLAVE_MONITOR_0003

- **Severity** — `UVM_ERROR`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_SLAVE_MONITOR_0003] penable high with psel low at time %0t; no transfer sampled`
- **Indicates** — An access phase appeared without a setup phase. Nothing is published, because there is no address and no direction to attach to it.
- **Emitted from** — collect_transfer in the slave monitor
- **Recommended action** — Investigate the master and the interface wiring. This cannot arise from a correct APB master.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_SLAVE_MONITOR_0004

- **Severity** — `UVM_INFO`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_SLAVE_MONITOR_0004] slave statistics for %m: %0d transactions, %0d successful, %0d with error response, %0d busy cycles, average %0.2f busy cycles per completed transaction`
- **Indicates** — The end-of-run summary printed by the answering side. It is the figure the master monitor's summary is reconciled against, and the two must agree for the same interface.
- **Emitted from** — report_phase of the slave monitor
- **Recommended action** — Compare with the master monitor summary for the same interface instance. A disagreement means one side never saw a transfer the other did, which is a wiring or interface-instance fault rather than a protocol fault.


## Sequence

Library sequences report the conditions under which they will not do what was asked.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_SEQUENCE_0001

- **Severity** — `UVM_WARNING`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_SEQUENCE_0001] transfer to address 0x%08h deferred: reset is asserted`
- **Indicates** — A library sequence was about to start a transfer while reset was low. It waited rather than driving pins.
- **Emitted from** — body of a library sequence
- **Recommended action** — Gate the virtual sequence on reset. A deferred transfer moves the cycle at which the test's expectations apply.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_SEQUENCE_0002

- **Severity** — `UVM_ERROR`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_SEQUENCE_0002] expected a response but the response queue was empty; the transfer completed with APB_OKAY`
- **Indicates** — A reactive slave sequence asked for an answer that was never queued, so the driver used the default.
- **Emitted from** — get_response in a slave sequence
- **Recommended action** — Queue one response per transfer, or set the default response deliberately in the configuration.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_SEQUENCE_0003

- **Severity** — `UVM_INFO`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_SEQUENCE_0003] %s: %0d transfers, idle gap %0d to %0d cycles, error injection %s`
- **Indicates** — The knobs a library sequence actually ran with, printed once at the start. This is what makes a log self-describing.
- **Emitted from** — pre_body of a library sequence
- **Recommended action** — None. Informational.


## Scoreboard

The scoreboard owns the expected memory and the register mirror. These are the messages that decide whether the test passed.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_SCOREBOARD_0001

- **Severity** — `UVM_ERROR`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_SCOREBOARD_0001] read data mismatch at address 0x%08h: expected 0x%08h from %s, observed 0x%08h`
- **Indicates** — A read did not return the value the scoreboard held. The third field names the source of the expectation, so the write that was lost can be found by searching the log for that address.
- **Emitted from** — compare_read in the scoreboard
- **Recommended action** — Search the log for the address. A mismatch present from the first read points at the slave memory; one that starts later points at an overwritten or out-of-range write.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_SCOREBOARD_0002

- **Severity** — `UVM_ERROR`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_SCOREBOARD_0002] register mirror mismatch at 0x%08h: mirror 0x%08h, expected memory 0x%08h, bus 0x%08h`
- **Indicates** — The three views of one address disagree: the mirror of the register model, the expected memory of the scoreboard and what the bus returned. Naming all three separates a model fault from a design fault.
- **Emitted from** — compare_read in the scoreboard, when a register model is attached
- **Recommended action** — If the bus agrees with the expected memory, the mirror was updated by a path that bypassed the bus. If the mirror agrees with the bus, the expectation was wrong.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_SCOREBOARD_0003

- **Severity** — `UVM_ERROR`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_SCOREBOARD_0003] unexpected SLVERR at address 0x%08h on a %s`
- **Indicates** — The slave returned an error on a transfer the test did not intend to fail.
- **Emitted from** — compare_response in the scoreboard
- **Recommended action** — Check the address against the memory map, and whether the slave is configured to reject it. In an error-injection test the expectation must be set before the transfer.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_SCOREBOARD_0004

- **Severity** — `UVM_ERROR`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_SCOREBOARD_0004] expected SLVERR but the transfer succeeded at address 0x%08h`
- **Indicates** — Error injection was armed and the transfer completed normally, so the error path the test claims to cover was not exercised.
- **Emitted from** — compare_response in the scoreboard
- **Recommended action** — Check that the response sequence supplied the error and that the slave driver applied it before pready rose.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_SCOREBOARD_0005

- **Severity** — `UVM_WARNING`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_SCOREBOARD_0005] %0d transfers had no counterpart at the end of the run: %s`
- **Indicates** — A write or read was published and never matched. The run may have ended between a request and its response, or a monitor dropped one side.
- **Emitted from** — check_phase of the scoreboard
- **Recommended action** — Look at the dropped counts of both monitors. A transfer dropped on one side only explains this message.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_SCOREBOARD_0006

- **Severity** — `UVM_ERROR`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_SCOREBOARD_0006] the two monitors disagree about direction at 0x%08h: master side says %s, slave side says %s`
- **Indicates** — The master monitor and the slave monitor watch the same pins in the same cycles, so the transfer they pair must agree on its direction. A disagreement is a fault in one of the two observers, not in the design: one of them is sampling the bus a cycle away from the other.
- **Emitted from** — write_slave in the scoreboard, when a slave transfer is paired with the master transfer it belongs to
- **Recommended action** — Check the clocking block skews of both monitors. An input skew of a fixed time unit samples after the edge, in the same step a driver's new value lands, so which value is seen depends on the scheduler. input #1step samples the cycle that has already settled.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_SCOREBOARD_0007

- **Severity** — `UVM_ERROR`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_SCOREBOARD_0007] the two monitors disagree about address: master side says 0x%08h, slave side says 0x%08h`
- **Indicates** — The two observers paired two different transfers, or one of them latched the address in a different cycle. Either way the pairing that the scoreboard relies on to retire a transfer is wrong.
- **Emitted from** — write_slave in the scoreboard, on the same pairing as the direction check
- **Recommended action** — Look at the pin trace of the first differing cycle and compare paddr against what each monitor published. A transfer counted twice, or a setup phase missed, produces this message.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_SCOREBOARD_0008

- **Severity** — `UVM_ERROR`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_SCOREBOARD_0008] the two monitors saw different traffic: master %0d writes %0d reads, slave %0d writes %0d reads. One of the two observers is not sampling this bus correctly, so no result from this run can be trusted`
- **Indicates** — The two monitors are not seeing the same bus over the whole run. This is reported at check_phase so that a run in which the master monitor published no reads while the slave monitor saw them cannot pass quietly as a run with no read failures.
- **Emitted from** — check_phase of the scoreboard
- **Recommended action** — Do not read any other figure from this run. Fix the observation first, then rerun: a pass and a fail are equally meaningless while the two views of the bus differ.


## Coverage

Coverage messages describe what was measured, not whether the design works.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_COVERAGE_0001

- **Severity** — `UVM_INFO`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_COVERAGE_0001] %m: %0d samples, %0d covergroups, %0d bins hit of %0d`
- **Indicates** — The coverage summary for one subscriber at the end of the run.
- **Emitted from** — report_phase of a coverage subscriber
- **Recommended action** — Use it to see which covergroup is behind, then read the per-bin table that follows it in the log.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_COVERAGE_0002

- **Severity** — `UVM_WARNING`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_COVERAGE_0002] %m reached %0.1f%% coverage, below the %0.1f%% target`
- **Indicates** — The run finished under the target set in the configuration. The bins named after this message are the ones never hit.
- **Emitted from** — report_phase of a coverage subscriber
- **Recommended action** — Either the stimulus does not reach those cases or the test ended early. The unhit bin names say which.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_COVERAGE_0003

- **Severity** — `UVM_INFO`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_COVERAGE_0003] coverage disabled for %m; every sample returns immediately`
- **Indicates** — Coverage collection was compiled in but switched off for this agent.
- **Emitted from** — build_phase of a coverage subscriber
- **Recommended action** — Expected in a fast regression.


## Register layer

The register layer adapts bus transfers to register operations. It reports the failures that make a register test unreadable.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_REGISTER_0001

- **Severity** — `UVM_FATAL`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_REGISTER_0001] register model is null in %m; the adapter has nothing to convert`
- **Indicates** — The register adapter was used with no register model attached, so no register operation can be built.
- **Emitted from** — build_phase of the register adapter
- **Recommended action** — Attach the model to the adapter before the test starts, and pass the model into the environment configuration.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_REGISTER_0002

- **Severity** — `UVM_ERROR`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_REGISTER_0002] adapter cannot convert %s: %s`
- **Indicates** — A register operation reached the adapter in a shape it cannot express as an APB transfer — an unsupported operation, or a width that is not a whole number of bus words.
- **Emitted from** — reg2bus in the register adapter
- **Recommended action** — Check the operation and the width. Wide registers are converted word by word and must have a data width that divides evenly.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_REGISTER_0003

- **Severity** — `UVM_ERROR`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_REGISTER_0003] mirror update failed at 0x%08h: predicted 0x%08h, read 0x%08h`
- **Indicates** — The comparison inside the register model failed, independently of the scoreboard. Reporting it here means the fault is visible to anyone reading the register layer alone.
- **Emitted from** — read path of the register adapter
- **Recommended action** — Treat it as a design fault at that address. If the scoreboard agrees, both views are consistent and the fault is real.


## Environment

Raised once, while the environment is assembled and connected.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_ENVIRONMENT_0001

- **Severity** — `UVM_INFO`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_ENVIRONMENT_0001] environment built with %0d master agents and %0d slave agents; %s coverage`
- **Indicates** — The shape of the environment that was built, printed once. The first thing to check when a log looks like the wrong test was run.
- **Emitted from** — end_of_elaboration_phase of the environment
- **Recommended action** — None. Informational.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_ENVIRONMENT_0002

- **Severity** — `UVM_FATAL`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_ENVIRONMENT_0002] no slave agent is active; every master transfer will end in the pready timeout`
- **Indicates** — The environment was built with only passive slaves, so nothing answers on the bus.
- **Emitted from** — end_of_elaboration_phase of the environment
- **Recommended action** — Make at least one slave active, or attach the design under test as the slave. A passive-only environment is for monitoring a real bus, not for driving one.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_ENVIRONMENT_0003

- **Severity** — `UVM_ERROR`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_ENVIRONMENT_0003] analysis port of %m is not connected`
- **Indicates** — An agent was built but its analysis port reaches nothing, so its transfers never reach the scoreboard or coverage.
- **Emitted from** — connect_phase of the environment
- **Recommended action** — Connect the port. A passive agent whose port is unconnected produces a run with no checks and no visible fault.


## Assertion

Raised by the concurrent assertions in the interface. These are the only messages in the VIP that watch the pins rather than the transactions, so they catch a fault even in a passive agent and with coverage switched off. The label of the assertion that fired is part of the message, which is how one message identifier covers fourteen properties without hiding which one broke.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_ASSERTION_0001

- **Severity** — `UVM_ERROR`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_ASSERTION_0001] interface assertion failed: %s at time %0t: %s`
- **Indicates** — A protocol rule was broken on the pins. The label names the rule; the last field states what was seen. The assertion is written against the pins, so this fires whether the offending agent is the VIP or the design under test.
- **Emitted from** — the interface assertions
- **Recommended action** — Read the label against the assertion table of the interface. An assertion that fires from the first transfer points at the design or at the wiring; one that fires later usually points at an agent that was configured wrongly.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_ASSERTION_0002

- **Severity** — `UVM_WARNING`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_ASSERTION_0002] advisory interface check: %s at time %0t: %s`
- **Indicates** — A rule that is worth knowing about but which does not break the protocol was violated — a non-zero byte strobe on a read is the example. The transfer still completed and was still published.
- **Emitted from** — the advisory interface assertions
- **Recommended action** — Decide whether the design should do this. In a design that drives pstrb on reads the warning is expected and the attribute is set to suppress it.

### VALAKHILYA_APB_UVM_VIP_MESSAGE_ASSERTION_0003

- **Severity** — `UVM_ERROR`
- **Format** — `[VALAKHILYA_APB_UVM_VIP_MESSAGE_ASSERTION_0003] unknown value on %s while selected at time %0t`
- **Indicates** — A pin carried X or Z during a selected transfer. An unknown value on a control pin means the transfer cannot be interpreted at all, so the assertion fires before the monitor rejects the sample.
- **Emitted from** — the interface assertions
- **Recommended action** — Find the undriven or multiply driven pin. Two active agents on one interface with neither passive is the usual cause.
