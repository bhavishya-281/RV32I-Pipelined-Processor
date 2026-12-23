#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
command -v iverilog >/dev/null || { echo "Install Icarus Verilog first." >&2; exit 127; }
mkdir -p build
iverilog -g2012 -Wall -s tb_rv32i_core -o build/tb_rv32i_core.vvp rtl/rv32i_core.sv testbench/tb_rv32i_core.sv
(cd build && vvp tb_rv32i_core.vvp)
