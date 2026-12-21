#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p results reports
yosys -p "
read_verilog src/*.v
hierarchy -check -top risc8_soc_top
proc; opt; fsm; opt; memory -nomap; opt
techmap; opt
abc -g AND
opt_clean -purge
stat
write_verilog -noattr results/risc8_soc_synth.v
" | tee reports/yosys_synth.log
echo "Synthesis completed -> results/risc8_soc_synth.v"
