# RV32I Five-Stage Pipelined Processor

32-bit educational RV32I integer datapath reconstructed from the CV specification with AI assistance in December 2026. This is a new reference implementation, not a recovered original project.

## Architecture
- IF → ID → EX → MEM → WB with distinct interstage valid bits and registers.
- EX/MEM and MEM/WB data forwarding; WB-to-ID bypass; x0 hardwired to zero.
- Load-use detection stalls PC and IF/ID for one cycle while inserting an EX bubble.
- Taken branches and jumps resolve in EX, flushing the two younger stages.
- Base integer arithmetic, logical, shifts, comparison, LUI/AUIPC, branches, JAL/JALR, byte/halfword/word loads and stores.
- Separate instruction and data memory interfaces with zero wait states; byte-lane write strobes and little-endian load extraction.
- FENCE is treated as a no-op for the ordered memory model. SYSTEM, unsupported encodings and misaligned accesses stop the core with a trap PC.

## Layout
- `rtl/rv32i_core.sv` – synthesizable processor datapath and hazard logic
- `testbench/tb_rv32i_core.sv` – directed machine-code program and checks
- `simulation/run.sh` – Icarus runner
- `docs/architecture.md` – stage/port descriptions and verification plan

Run the directed smoke test using Icarus Verilog:
```sh
bash simulation/run.sh
```
In ModelSim/Questa or Vivado, compile both SystemVerilog files and simulate top `tb_rv32i_core`.

**Verification status:** Source and directed testbench authored, but simulator and synthesis execution were unavailable locally. No RV32I architectural compliance, FPGA timing, throughput, or resource-utilization result is claimed. This is not a complete privileged RISC-V implementation; no CSR/interrupt machinery, bus wait states, exception handler, cache, or compressed instructions.
