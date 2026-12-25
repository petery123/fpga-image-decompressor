# FPGA Image Decompressor

SystemVerilog image decompression pipeline built on an **Intel Cyclone V FPGA** for **(Digital Systems Design)**.

It receives compressed `.mic20` image data over **UART**, performs lossless decoding, requantization, and fixed-point **2D IDCT**, and displays the output over **VGA**.

## Key Specs
- **Target:** Intel Cyclone V FPGA
- **Clock / Timing:** Closed static timing analysis at **50 MHz**
- **DSP Datapath:** Pipelined 2D IDCT using **2 time-shared multipliers** and dual-port BRAMs (**98.5% resource utilization**)
- **Verification:** ModelSim self-checking testbenches + a **Python reference model** to check intermediate IDCT block values during debug

## Repo Structure
- `rtl/` – SystemVerilog source files (`project` top-level, decoding, 2D IDCT, SRAM control, UART/VGA)
- `tb/` – ModelSim self-checking testbenches
- `sim/` – Simulation scripts (`compile.do`)
- `sw/` – Software model and Python intermediate reference model
- `doc/` – Project report and docs

## Note
Built on the COE3DQ5 course project baseline (top-level wrapper template and project spec). The pipeline, 2D IDCT datapath, verification updates, and Python reference model are my implementation.
