#!/usr/bin/env bash
set -e
cd "$(dirname "$0")/.."
mkdir -p sim
iverilog -g2012 -o sim/soc_sim.vvp src/*.v tb/soc_tb.v
vvp sim/soc_sim.vvp | tee sim/rtl_sim.log
