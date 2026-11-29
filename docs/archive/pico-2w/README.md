# Archive: Pico 2 W / BLE prototype

**Frozen. Not maintained.** This folder holds the docs, test reports and vendor references of Serra's first prototype from the v0.5.x releases. That prototype used a Raspberry Pi Pico 2 W (RP2350 + CYW43439), a BLE advertising flood mesh, an INMP441 I2S mic and the Pico SDK 2.3.1.

Serra no longer targets that hardware. The node is now an STM32U575 with a PDM mic and a LoRa radio (see [`../../decisions/`](../../decisions/)), and the current docs are indexed in [`../../README.md`](../../README.md). Nothing here describes the current design. It is kept for the measurements, the reasoning and the history.

- **Last Pico-era commit:** `72233f4` (the archive was made on branch `v0.5.3a`). To see the prototype's code and docs as they were, run `git show 72233f4:<path>` or browse the tree at that commit.
- **Links inside these files** point to where things were at the time. Many point to files that have since moved or been deleted, and links to the root README use `72233f4` permalinks. Fix nothing here. Corrections go into the current docs.
- **Measurements** (classifier timing, arena use, calibration offsets, BLE relay tests) were made on Pico 2 W boards with the INMP441. None of them carries over to the STM32U575 node.

## Contents

### Design notes

| File | What it covers |
|---|---|
| [`classifier-interface.md`](classifier-interface.md) | Handoff from the model to the Pico firmware: INMP441 wiring and clocking, the PIO I2S plan, the classifier C API, and the measured RP2350 flash, SRAM and CPU budget. The current version is [`docs/architecture/classifier-interface.md`](../../architecture/classifier-interface.md) |
| [`cpu-architecture.md`](cpu-architecture.md) | Arm (Cortex-M33) vs. RISC-V (Hazard3) on the RP2350, and why the prototype built for Arm only |
| [`rp2350-memory-map.md`](rp2350-memory-map.md) | RP2350 address map and peripheral base addresses |
| [`radio-range-options.md`](radio-range-options.md) | BLE vs. other radios for node-to-node range. Its LoRa material is carried forward in [`docs/architecture/radio-lora.md`](../../architecture/radio-lora.md) |
| [`flashing_pico.md`](flashing_pico.md) | Flashing a Pico 2 W with `picotool` or BOOTSEL |

### Test reports ([`reports/`](reports/))

| File | What it covers |
|---|---|
| [`reports/firmware/2026-11-14-mic-classifier-nodes.md`](reports/firmware/2026-11-14-mic-classifier-nodes.md) | First full detection path: INMP441 → classifier on core 1 → BLE alert, on three nodes |
| [`reports/firmware/2026-11-14-calibration.md`](reports/firmware/2026-11-14-calibration.md) | Reference-tone peak-level calibration of the three demo nodes |
| [`reports/firmware/2026-11-14-combined-build.md`](reports/firmware/2026-11-14-combined-build.md) | Combined build (mic + classifier + mesh) on three nodes |
| [`reports/firmware/2026-11-14-mesh-dedup-relay.md`](reports/firmware/2026-11-14-mesh-dedup-relay.md) | Mesh dedup, tx queue and relaying on two and three boards, including a forced two-hop path |
| [`reports/firmware/2026-11-15-lawn-test-peak-levels.md`](reports/firmware/2026-11-15-lawn-test-peak-levels.md) | Outdoor lawn test of peak levels after the 56 dB sound-level-meter recalibration |
| [`reports/base-station/2026-11-14-bare-bones-decoder.md`](reports/base-station/2026-11-14-bare-bones-decoder.md) | Bare-bones base-station decoder, unit tests and simulator run |
| [`reports/base-station/2026-11-14-sse-server.md`](reports/base-station/2026-11-14-sse-server.md) | Base-station SSE server, `/health`, pinned constants and app alignment |

### Vendor references ([`refs/`](refs/))

| File | What it is |
|---|---|
| `refs/RP-008257-DS-3-connecting-to-the-internet-with-pico-w.pdf` | Raspberry Pi, *Connecting to the internet with Pico W* |
| `refs/RP-008276-DS-4-getting-started-with-pico.pdf` | Raspberry Pi, *Getting started with Pico* |
| `refs/RP-008302-DS-2-pico-2-product-brief.pdf` | Raspberry Pi, Pico 2 product brief |
| `refs/RP-008304-DS-3-pico-2-w-datasheet.pdf` | Raspberry Pi, Pico 2 W datasheet |
| `refs/RP-008305-DS-1-pico-2-w-pinout.pdf` | Raspberry Pi, Pico 2 W pinout |
| `refs/RP-008306-DS-1-pico-2-w-schematic.pdf` | Raspberry Pi, Pico 2 W schematic |
| `refs/RP-008373-DS-3-rp2350-datasheet.pdf` | Raspberry Pi, RP2350 datasheet |
| [`refs/led-light-blink.md`](refs/led-light-blink.md) | Link to Raspberry Pi's LED blink tutorial for the Pico |
| [`refs/pico-sdk-async-context/`](refs/pico-sdk-async-context/) | Reference copy of the Pico SDK's `async_context` headers and poll implementation, with its `LICENSE.TXT` (BSD-3-Clause, Raspberry Pi (Trading) Ltd). Keep the license file with the copies |

The Raspberry Pi documents keep their publisher's terms; see [`THIRD_PARTY_NOTICES.md`](../../../THIRD_PARTY_NOTICES.md). The GNU `ld` manual that used to sit next to them is still current and moved to [`docs/refs/toolchain/ld_manual.md`](../../refs/toolchain/ld_manual.md).
