# Processor organization

```mermaid
flowchart LR
 PC[PC + instruction fetch] --> IFID[IF/ID]
 IFID --> ID[Decode + register read]
 ID --> IDEX[ID/EX]
 IDEX --> EX[ALU + branch]
 EX --> EXMEM[EX/MEM]
 EXMEM --> MEM[Data memory + load format]
 MEM --> MEMWB[MEM/WB]
 MEMWB --> WB[Writeback]
 WB --> ID
 EXMEM -. forwarding .-> EX
 MEMWB -. forwarding .-> EX
 EX -. redirect / flush .-> PC
```

## Interface
Instruction address is a byte address; instruction memory must return a 32-bit instruction combinationally. Data address is word aligned; writes are little-endian and byte-selected by dmem_wstrb. Read data is combinationally returned for the addressed word. No request/ready handshakes. rst_n is asynchronous active-low. trapped and trap_pc hold on unsupported or misaligned execution until reset.

## Hazard example

| Instruction | Required behavior |
|---|---|
| ADDI x1,x0,5 | Write 5 |
| ADDI x2,x1,7 | Forward immediately; write 12 |
| ADD x3,x2,x1 | Forward newest values; write 17 |
| SW x3,0(x0) | Forward store operand |
| LW x4,0(x0) | Load 17 |
| ADD x5,x4,x1 | One bubble, forward x4 from WB; write 22 |

## Verification
Directed test includes dependent ALU instructions, store/load, one load-use stall, branch and jump wrong-path suppression, byte writes, signed and unsigned byte reads, zero register and trap PC. It has not been executed locally. Suggested extensions: RV32I instruction matrix, randomized reference-ISS comparison, legal/illegal encoding checks, all signed/unsigned branches and shifts, and a real memory handshake.
