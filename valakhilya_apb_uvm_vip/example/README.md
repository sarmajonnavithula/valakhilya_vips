# Running the example

The example has two halves, and one Makefile runs either of them:

| `VIP=` | the design under test is | the VIP is | directory |
|---|---|---|---|
| `master` | a slave | the master that drives it | `master_vip/` |
| `slave` | a master | the slave that answers it | `slave_vip/` |

Only one is built at a time. Each has its own snapshot, work directory, logs and
waveforms, so the two can be built at once by different invocations and cannot
affect each other.

Everything is done from the `run/` directory, with Vivado XSim 2022.2.

```bash
make VIP=master build                  # xvlog and xelab; stops on the first error
make VIP=slave  build
make VIP=master run TEST=<test> SEED=<n>   # one test, one seed
make VIP=slave  regress                # every test of that side, every seed in SEEDS
make VIP=master wave TEST=<test>       # the same run with the waveform viewer open
make logs                              # tar the logs of BOTH sides
make VIP=slave  list                   # the tests and seeds that will run
make clean                             # build products only; never the logs
```

`VIP` defaults to `master`; any other value is refused at parse time.

The release name and the pass number are what each log archive is named after,
and one archive holds one side:

```
valakhilya_apb_uvm_vip_v<version>_<master|slave>_logs_pass<N>.tar.gz
```

Only `logs/<side>/` goes into the archive. The waveforms stay in `waves/`.

## Where things are

| Directory | Contains |
|---|---|
| `run/` | the one Makefile, the two xsim tcl scripts |
| `master_vip/rtl` | `valakhilya_apb_register_block.sv`, the slave design under test |
| `master_vip/tb` | top, control interface, example package, the RAL model |
| `master_vip/sequences` | the six sequences of the master example |
| `master_vip/tests` | the twelve tests, including the callback and RAL tests |
| `slave_vip/rtl` | `valakhilya_apb_master_stimulus.sv`, the master design under test |
| `slave_vip/tb` | top, control interface, example package, `valakhilya_slave_checker` |
| `slave_vip/tests` | the six tests of the slave example |

The master example is judged by the VIP scoreboard. The slave example is judged
by its own checker, which compares the master design's counters against what the
VIP slave was configured to do: there is no VIP master there, so the scoreboard
has nothing to compare.

## What a log contains

Every run prints, in a fixed order:

- the topology at `UVM_MEDIUM`, so the agents and the scoreboard can be counted;
- every mismatch and every error as it happens, with the address and the data;
- the scoreboard, coverage and checker summary;
- the UVM report summary, which is what the Makefile classifies a run by.

A run passes when `UVM_ERROR : 0` and `UVM_FATAL : 0`, except
`valakhilya_pready_timeout_test`, which passes when its expected fatal is present
and is scored on the message id, not on a sentence.
