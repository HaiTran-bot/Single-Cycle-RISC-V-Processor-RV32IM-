# Single-Cycle RISC-V Processor (RV32IM)


##  Overview

This project implements a **Single-Cycle 32-bit RISC-V Processor**. Unlike pipelined architectures, this design executes the entire instruction—from Fetch to Writeback—in a single clock cycle (CPI = 1).

The core supports the **RV32IM** Instruction Set Architecture, featuring a custom **Hierarchical Carry Lookahead Adder (CLA)** and a **32-stage Combinational Divider** for hardware arithmetic.

---

## Key Features

* **Single-Cycle Execution:** Every instruction completes in one clock cycle, making the control logic straightforward and easy to analyze.
* **ISA Support:** **RV32IM** (Integer + Multiplication & Division Extension).
* **Custom Arithmetic Units:**
    * **CLA Adder:** Replaces the standard ALU adder with a high-speed hierarchical Carry Lookahead Adder.
    * **Combinational Divider:** Performs 32-bit integer division and modulus operations purely in combinatorial logic within a single cycle.
* **Memory Interface:** Implements a Harvard-like interface (separate Instruction and Data paths) backed by a unified Single-Cycle Memory module.

---

##  Architecture Design

### 1. The Datapath
The processor executes instructions in one continuous flow:
1.  **Fetch:** `pc_to_imem` retrieves the instruction from memory.
2.  **Decode:** The instruction is split into fields (`rs1`, `rs2`, `rd`, `opcode`, etc.).
3.  **Execute:** The ALU (incorporating the CLA and Divider) calculates the result.
4.  **Memory:** Load/Store instructions access the Data Memory.
5.  **Writeback:** Results are written back to the Register File at the end of the cycle.

### 2. Hierarchical Carry Lookahead Adder (CLA)
The ALU uses a custom CLA module for addition, optimized for speed by reducing carry propagation delay.
* **Hierarchy:** `gp1` (1-bit) → `gp4` (4-bit) → `gp8` (8-bit) → `cla` (32-bit).
* **Function:** Computes Generate (`g`) and Propagate (`p`) signals in parallel.

### 3. Combinational Divider
Unlike sequential dividers that take multiple clock cycles, this design uses an **Array Divider**.
* **Structure:** It consists of 32 cascaded stages of `divu_1iter` blocks connected in a chain.
* **Operation:** The signals propagate through all 32 stages within a single clock period to produce `Quotient` and `Remainder` immediately.

---

##  Supported Instructions (RV32IM)

The processor supports a comprehensive subset of the RISC-V ISA:

### RV32I (Base Integer)
* **ALU:** `ADD`, `SUB`, `AND`, `OR`, `XOR`, `SLL`, `SRL`, `SRA`, `SLT`, `SLTU`
* **Immediates:** `ADDI`, `ANDI`, `ORI`, `XORI`, `SLLI`, `SRLI`, `SRAI`, `SLTI`, `SLTIU`
* **Memory:** `LW`, `SW`, `LB`, `SB`, `LH`, `SH`, `LBU`, `LHU`
* **Control Flow:** `BEQ`, `BNE`, `BLT`, `BGE`, `BLTU`, `BGEU`, `JAL`, `JALR`
* **System:** `LUI`, `AUIPC`, `ECALL`

### RV32M (Multiplication Extension)
* **Multiplication:** `MUL` (Low 32-bit), `MULH` (High 32-bit Signed), `MULHSU`, `MULHU`
* **Division:** `DIV`, `DIVU`, `REM`, `REMU`

---
