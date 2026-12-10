# A failing scenario, opened for a human to read. Every signal in the hierarchy
# is logged, including arrays and the objects the VIP's transactions are built
# from. The simulation runs to the end and the viewer is left open; it does not
# quit, so the waveform can be inspected.
log_wave -recursive /*
run all
