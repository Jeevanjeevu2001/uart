# UART IP Core — SystemVerilog

![Status](https://img.shields.io/badge/Tests-21%2F21%20Passed-brightgreen)
![Language](https://img.shields.io/badge/Language-SystemVerilog-blue)
![Simulator](https://img.shields.io/badge/Simulator-Riviera--PRO-orange)
![License](https://img.shields.io/badge/License-MIT-lightgrey)

A fully verified, memory-mapped UART IP core written in SystemVerilog. Designed for FPGA/SoC integration with an APB-lite bus interface, configurable baud rate, 16-entry TX/RX FIFOs, optional parity, and 16× oversampling on the receiver.

---

## Waveform

![Simulation Waveform](waveform.png)

*EPWave capture — Riviera-PRO 2025.04, 100 MHz clock, BAUD_DIV=16*

---

## Features

- Full-duplex UART — simultaneous TX and RX
- Runtime-configurable baud rate via register write
- Optional even parity generation and checking
- 16-entry deep TX and RX FIFOs
- 16× oversampling on RX for noise-immune bit detection
- False start bit rejection
- 2-stage metastability synchroniser on RX input
- Memory-mapped APB-lite register interface (5 registers)
- Full error reporting — framing error, parity error, RX overrun
- **21/21 simulation tests passing**

---

## Architecture

```
CPU Bus (APB-lite)
       │
  uart_reg_block     ← memory-mapped registers (0x00–0x10)
       │
  ┌────┴──────────────────┐
  │     baud_rate_gen     │  ← TX (1×) and RX (16×) clock enables
  └────┬──────────────────┘
       │
  ┌────▼────┐     ┌──────────┐
  │ fifo_tx │────▶│ uart_tx  │────▶ TX pin
  └─────────┘     └──────────┘
  ┌─────────┐     ┌──────────┐
  │ fifo_rx │◀────│ uart_rx  │◀──── RX pin
  └─────────┘     └──────────┘
```

---

## Register Map

| Offset | Name     | Access | Reset  | Description                                      |
|--------|----------|--------|--------|--------------------------------------------------|
| 0x00   | BAUD_DIV | R/W    | 0x0010 | Clock divisor. `BAUD_DIV = CLK_FREQ / BAUD_RATE` |
| 0x04   | CONTROL  | R/W    | 0x0003 | `[0]` tx_en  `[1]` rx_en  `[2]` parity_en       |
| 0x08   | STATUS   | R      | 0x0008 | See status bits table below                      |
| 0x0C   | TX_DATA  | W      | —      | Write byte to TX FIFO                            |
| 0x10   | RX_DATA  | R      | —      | Read byte from RX FIFO (clears rx_valid)         |

### STATUS Register Bits

| Bit | Name          | Description                                        |
|-----|---------------|----------------------------------------------------|
| [0] | tx_busy       | Transmitter mid-frame                              |
| [1] | rx_valid      | Byte ready in RX FIFO — poll before reading RX_DATA|
| [2] | fifo_tx_full  | TX FIFO full — writes dropped until clear          |
| [3] | fifo_rx_empty | RX FIFO empty                                      |
| [4] | parity_err    | Parity mismatch on last received frame             |
| [5] | framing_err   | Stop bit was LOW on last received frame            |
| [6] | overrun_err   | RX FIFO was full — incoming byte dropped           |
| [7] | fifo_rx_full  | RX FIFO full                                       |

---

## UART Frame Format

**With parity (PARITY_EN = 1) — 11 bit periods:**
```
Idle  START  D0  D1  D2  D3  D4  D5  D6  D7  PARITY  STOP  Idle
 H      L    b0  b1  b2  b3  b4  b5  b6  b7    P       H
```

**Without parity (PARITY_EN = 0) — 10 bit periods:**
```
Idle  START  D0  D1  D2  D3  D4  D5  D6  D7  STOP  Idle
 H      L    b0  b1  b2  b3  b4  b5  b6  b7    H
```

---

## Baud Rate Configuration

```
BAUD_DIV = CLK_FREQ / BAUD_RATE
```

| Clock   | Baud Rate | BAUD_DIV |
|---------|-----------|----------|
| 100 MHz | 9600      | 10416    |
| 100 MHz | 115200    | 868      |
| 50 MHz  | 9600      | 5208     |
| 50 MHz  | 115200    | 434      |
| 100 MHz | —         | 16       | ← fast simulation only |

> The RX oversampling divisor is derived automatically: `rx_div = BAUD_DIV >> 4`

---

## Software Usage

### Initialise
```c
write(BAUD_DIV, 10416);   // 9600 baud at 100 MHz
write(CONTROL,  0x7);     // enable TX + RX + parity
```

### Transmit
```c
while (read(STATUS) & 0x4);   // wait until TX FIFO not full
write(TX_DATA, 0xAB);
```

### Receive
```c
while (!(read(STATUS) & 0x2)); // wait until rx_valid set
uint8_t byte = read(RX_DATA) & 0xFF;
```

### Error Handling
```c
uint32_t s = read(STATUS);
if (s & 0x10) handle_parity_error();
if (s & 0x20) handle_framing_error();
if (s & 0x40) handle_overrun();
```

---

## File Structure

```
uart-ip-core/
├── rtl/
│   ├── baud_rate_gen.sv    Configurable baud rate generator
│   ├── uart_tx.sv          Transmitter FSM (IDLE→START→DATA→PARITY→STOP)
│   ├── uart_rx.sv          Receiver FSM with 16× oversampling
│   ├── fifo_tx.sv          TX FIFO — 16 deep, async read
│   ├── fifo_rx.sv          RX FIFO — 16 deep, async read, overrun detect
│   ├── uart_reg_block.sv   APB-lite register map
│   └── uart_top.sv         Top-level integration
├── tb/
│   └── uart_tb.sv          Self-checking SystemVerilog testbench
├── docs/
│   └── uart_documentation.docx   Full technical reference
├── waveform.png            EPWave simulation capture
└── README.md
```

---

## Simulation

### Run on EDA Playground

1. Go to [edaplayground.com](https://edaplayground.com)
2. Simulator: **Riviera-PRO** | UVM: **None**
3. Paste RTL files into `design.sv` in this order:
   ```
   baud_rate_gen → uart_tx → uart_rx → fifo_tx → fifo_rx → uart_reg_block → uart_top
   ```
4. Paste `uart_tb.sv` into `testbench.sv`
5. Click **Run**

### Expected Output
```
[TB] ---- Sequential Test ----
[PASS] RX = 0x11  Expected = 0x11
[PASS] RX = 0x22  Expected = 0x22
...
[TB] ---- Burst Test ----
[PASS] RX = 0x11  Expected = 0x11
...
[TB] ---- Overrun Test ----
[PASS] TX FIFO full detected (STATUS[2]=1)

==============================
       UART TEST REPORT
==============================
  PASS = 21
  FAIL = 0
  ALL TESTS PASSED
==============================
```

---

## Test Coverage

| Test              | Description                                    | Result     |
|-------------------|------------------------------------------------|------------|
| Sequential (×10)  | Send and verify one byte at a time             | ✅ 10/10   |
| Burst (×10)       | Fill TX FIFO then drain RX FIFO                | ✅ 10/10   |
| Overrun           | 17 writes to depth-16 FIFO — verify full flag  | ✅ 1/1     |
| **Total**         |                                                | **21/21**  |

Simulation time: **40.5 µs** at 100 MHz / BAUD_DIV=16

---

## Key Design Decisions

**Async FIFO Read Output**
Both FIFOs use combinational (asynchronous) read — `rd_data` is valid the same cycle `rd_en` is asserted. The read pointer advances on the clock edge. This is required by the APB-lite read protocol where the CPU samples data before the clock.

**tx_start is Combinational**
`tx_start` is a combinational signal (`assign tx_start = tx_fifo_rd_en`). Because the TX FIFO has async read, data is valid the same cycle as `rd_en`. A registered delay would cause `uart_tx` to latch the wrong byte after the pointer has already advanced.

**IDLE Runs Every Clock**
`uart_tx` IDLE state is not gated by the baud enable. This ensures a one-cycle `tx_start` pulse is always caught regardless of baud tick timing.

**rx_valid_latch**
The raw `rx_valid` pulse from `uart_rx` is only one baud period wide. `uart_reg_block` latches it and holds `STATUS[1]` HIGH until the CPU reads `RX_DATA`, making it reliable for software polling.

---

## Bugs Fixed

15 bugs were identified and resolved during development:

| # | Module           | Severity | Summary                                               |
|---|------------------|----------|-------------------------------------------------------|
| 1 | uart_top         | High     | `baud_div` never wired into `baud_rate_gen`           |
| 2 | fifo_tx/rx       | High     | Simultaneous R/W corrupted `count` (last-write-wins)  |
| 3 | fifo_tx/rx       | Low      | `rd_data` uninitialized at reset (X state)            |
| 4 | uart_tx          | Low      | `shift_reg` misleading name — renamed to `data_reg`   |
| 5 | uart_rx          | Critical | No `RX_PARITY` state — parity bit consumed as stop bit|
| 6 | uart_rx          | Critical | `rx_valid` too short to poll (one rx_en tick ~10 ns)  |
| 7 | uart_rx          | High     | `rx_valid` asserted even on framing/parity errors     |
| 8 | uart_rx          | High     | No metastability synchroniser on async RX pin         |
| 9 | uart_reg_block   | Medium   | `overrun_err` and `fifo_rx_full` missing from STATUS  |
|10 | uart_reg_block   | Low      | No write mask on CONTROL register                     |
|11 | uart_top         | Critical | `fifo_rx.rd_data` left unconnected                    |
|12 | uart_top         | Critical | `uart_tx` port names wrong (`.enb`/`.data_in`)        |
|13 | uart_tb          | Critical | Undeclared variables in `apply_reset()`               |
|14 | uart_tb          | Medium   | No timeout watchdog — simulation could hang           |
|15 | uart_top         | Critical | `tx_start` registered with async FIFO — wrong byte sent|

---

## License

MIT License — free to use, modify, and distribute.
