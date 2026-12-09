# Four-Port Network-on-Chip (NoC) Router

**Project 04 of the Advanced VLSI Engineering Portfolio 2027**

Synthesizable 4-port (**North, East, South, West**) Network-on-Chip router (`noc_router_4port.v`) with **2 Virtual Channels**, per-VC input FIFOs, **deadlock-free XY dimension-order routing**, round-robin arbitration, and ready/valid backpressure.

## Routing & Deadlock Assumptions
- Uses deterministic XY dimension-order routing (`X` first, then `Y`), which is deadlock-free on 2D mesh topologies when combined with non-blocking egress sinks.

## Running Simulation & Lint

```bash
verilator --lint-only -Wall rtl/noc_router_4port.v
iverilog -g2012 -Wall -o sim_noc.vvp rtl/noc_router_4port.v tb/noc_router_tb.sv && vvp sim_noc.vvp
```

## License
MIT — see [LICENSE](LICENSE).
