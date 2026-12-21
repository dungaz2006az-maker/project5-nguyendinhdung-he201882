#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
yosys -p "
read_verilog src/*.v
prep -flatten -top risc8_soc_top
memory; opt; async2sync
design -stash gold

read_verilog results/risc8_soc_synth.v
prep -flatten -top risc8_soc_top
memory; opt; async2sync
design -stash gate

design -copy-from gold -as gold risc8_soc_top
design -copy-from gate -as gate risc8_soc_top
miter -equiv -flatten -ignore_gold_x -make_outcmp gold gate miter
prep -top miter
sat -verify -set-init-zero -prove trigger 0 -seq 4 miter
" | tee reports/lec_verify.log
echo "LEC Formal Equivalence PASSED!"
