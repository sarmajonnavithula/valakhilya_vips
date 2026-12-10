# Every signal in the hierarchy is logged, including arrays and the objects the
# VIP's transactions are built from, so that a failing transfer can be read in
# the waveform as well as in the log.
log_wave -recursive /*
run all
quit
