# Four-Port Network-on-Chip (NoC) Router

## 1. Project Overview
A synthesizable 4-port (**North, East, South, West**) Network-on-Chip router (`noc_router_4port.v`) featuring **2 Virtual Channels (VCs)** per port, per-VC input FIFOs, **deadlock-free XY dimension-order routing**, round-robin arbitration, and ready/valid backpressure.

## 2. Problem Statement
On-chip interconnects must route packets from multiple concurrent sources without head-of-line blocking, starvation, buffer overflow, or routing deadlocks.

## 3. Architecture
- **Input Buffers:** 4 ports × 2 VCs × `FIFO_DEPTH` (4 flits) with `in_valid`/`in_ready` flow control.
- **Routing (`route_xy`):** Compares `dest_x` vs `X_COORD` first (East/West), then `dest_y` vs `Y_COORD` (North/South).
- **Arbiter:** Combinational round-robin arbiter per output port (`grant_valid`, `grant_port`, `grant_vc`), registered on `posedge clk`.

## 4. Block Diagram

```mermaid
flowchart LR
    IN["4 Input Ports (N/E/S/W)"] --> BUF["Per-Port 2-VC Input FIFOs"]
    BUF --> ROUTE["XY Dimension-Order Router"]
    ROUTE --> ARB["Round-Robin Arbiters (Per Egress)"]
    ARB --> OUT["4 Output Ports (N/E/S/W)"]
```

## 5. RTL Module Descriptions
- `rtl/noc_router_4port.v` — Parameterized 4-port 2-VC router (`DATA_WIDTH=32`, `FIFO_DEPTH=4`, `X_COORD=2'd1`, `Y_COORD=2'd1`).

## 6. Design Methodology
- Clean separation of combinational arbitration (`always @(*)`) and sequential FIFO/egress registers (`always @(posedge clk)`), Verilator `-Wall` clean.

## 7. Verification Methodology
- Multi-source packet generator (`tb/noc_router_tb.sv`) driving all 4 input ports concurrently across VC0/VC1 with a packet-ID scoreboard, periodic `out_ready` backpressure, and output-port coverage tracking.

## 8. Test Scenarios
- 120 multi-source randomized packets targeting all 4 egress directions (`N`, `E`, `S`, `W`) across both virtual channels under 25% egress backpressure stalls.

## 9. Simulation Instructions

```bash
verilator --lint-only -Wall rtl/noc_router_4port.v
iverilog -g2012 -Wall -o sim_noc.vvp rtl/noc_router_4port.v tb/noc_router_tb.sv && vvp sim_noc.vvp
```

## 10. Actual Results
- **Verilator Lint:** 0 warnings/errors.
- **Simulation:** `ALL NOC ROUTER TESTS PASSED (120/120 pkts in 67 cycles, N=30 E=30 S=30 W=30)`.

## Simulation Waveforms

![4-Port NoC Router Packet Injection and Arbitration Waveform](docs/waveforms/noc_router_arbitration.png)

*Captured from genuine Icarus Verilog simulation (`noc_router_tb.vcd`, `20.0–200.0 ns` window):*
- **Packet Injection:** After `rst_n` release (`30 ns`), alternating input ports (`in_valid = 0xA` / `0x5`) inject 32-bit flits on `in_data[127:0]` with `in_ready = 0xF`.
- **XY Routing & Output Arbitration:** Packets route through the VC0/VC1 input FIFOs and round-robin arbiter to `out_valid[3:0]` / `out_data[127:0]`, while `out_ready` backpressure (`0x5` at `110–120`, `140–150`, `160–170 ns`) holds stalled output ports without packet loss.

## 11. Known Limitations
- Assumes deterministic XY routing on a 2D mesh with non-blocking egress sinks; single-flit packet format (`DATA_WIDTH=32`) without multi-flit wormhole tail tracking.

## 12. Future Improvements
- Add multi-flit wormhole head/body/tail framing and credit-based link flow control.

## 13. Tools and Versions
- **Verilator:** `5.032`
- **Icarus Verilog:** `-g2012 -Wall` (Ubuntu CI)

## 14. License
MIT — see [LICENSE](LICENSE).
