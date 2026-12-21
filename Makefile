.PHONY: sim synth lec flow clean

sim:
	bash scripts/run_sim.sh

synth:
	bash scripts/run_synth.sh

lec:
	bash scripts/run_lec.sh

flow:
	~/ll-venv/bin/librelane --dockerized config.json

clean:
	rm -rf runs/* results/* reports/* sim/*.vvp sim/*.vcd
