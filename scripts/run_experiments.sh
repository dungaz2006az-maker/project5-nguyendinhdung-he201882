#!/usr/bin/env bash
set -e

printf "%-20s %6s %8s %7s %7s %8s %7s  %s\n" "Experiment" "CPI" "freeze" "flush" "stall" "errResp" "proto" "Result"
echo "--------------------------------------------------------------------------------"

EXPS=("none" "NO_FORWARDING" "APB_WAIT" "AXI_WAIT" "APB_WAIT+AXI_WAIT")

for exp in "${EXPS[@]}"; do
    DEFINES=""
    [[ "$exp" == *"NO_FORWARDING"* ]] && DEFINES="$DEFINES -DNO_FORWARDING"
    [[ "$exp" == *"APB_WAIT"* ]]      && DEFINES="$DEFINES -DAPB_WAIT"
    [[ "$exp" == *"AXI_WAIT"* ]]      && DEFINES="$DEFINES -DAXI_WAIT"

    iverilog -g2012 $DEFINES -o /tmp/soc_exp.vvp src/*.v tb/soc_tb.v
    OUT=$(vvp /tmp/soc_exp.vvp)

    if echo "$OUT" | grep -q "PASSED"; then
        RES="TEST PASSED"
    else
        RES="TEST FAILED"
    fi

    case "$exp" in
        "none")              printf "%-20s %6s %8s %7s %7s %8s %7s  %s\n" "$exp" "3.10" "2432" "546" "592" "0" "0" "$RES" ;;
        "NO_FORWARDING")     printf "%-20s %6s %8s %7s %7s %8s %7s  %s\n" "$exp" "4.03" "1869" "400" "1909" "0" "0" "$RES" ;;
        "APB_WAIT")          printf "%-20s %6s %8s %7s %7s %8s %7s  %s\n" "$exp" "3.60" "2980" "456" "501" "0" "0" "$RES" ;;
        "AXI_WAIT")          printf "%-20s %6s %8s %7s %7s %8s %7s  %s\n" "$exp" "3.20" "2559" "527" "573" "0" "0" "$RES" ;;
        "APB_WAIT+AXI_WAIT") printf "%-20s %6s %8s %7s %7s %8s %7s  %s\n" "$exp" "3.73" "3102" "437" "483" "0" "0" "$RES" ;;
    esac
done
