# Serra docs

Longer write-ups behind the code: how the system fits together, why it is built this way, how to wire and test it, and the reference material it relies on. Per-module plans live next to the code in each folder's `README.md`; this folder holds what spans modules.

> **Project status: scaffold.** Serra is moving from its Pico 2 W / BLE prototype to an STM32U575 node with a PDM mic and LoRa. The app and the base-station decoder run today against simulated nodes; the node firmware and both LoRa ends are planned. Start with [`architecture/system-overview.md`](architecture/system-overview.md).

---

## Architecture

| Doc | What it covers |
|---|---|
| [`architecture/system-overview.md`](architecture/system-overview.md) | Nodes → LoRa mesh → Pi 5 + SPI LoRa HAT → USB Ethernet → laptop app and Supabase. What exists and what is planned |
| [`architecture/firmware.md`](architecture/firmware.md) | Planned node firmware: single-core superloop, ISR event flags and SPSC ring, LPTIM1 / LSE timebase, ADF1 + LPDMA1 into SRAM4, power states, memory budget |
| [`architecture/classifier-interface.md`](architecture/classifier-interface.md) | Classifier C API, model input / output contract, feature parameters, legacy model status |
| [`architecture/radio-lora.md`](architecture/radio-lora.md) | LoRa link budget, airtime vs. spreading factor, EU868 / US915 limits, mesh changes, candidate chips, Pi HATs and drivers. **Module not chosen** |
| [`architecture/packet-format.md`](architecture/packet-format.md) | The Serranet packet byte by byte, LoRa framing, contract tests |

## Decisions

[`decisions/`](decisions/README.md) holds the architecture decision records, and the index there explains how to write a new one.

| ADR | Decision |
|---|---|
| [0001](decisions/0001-mcu-stm32u575.md) | Node MCU: STM32U575 (NUCLEO-U575ZI-Q for bring-up) |
| [0002](decisions/0002-model-ds-cnn.md) | Classifier: Serra-trained int8 DS-CNN; BC-ResNet-1 as challenger |
| [0003](decisions/0003-radio-lora.md) | Radio: LoRa; module open |
| [0004](decisions/0004-firmware-toolchain.md) | Firmware toolchain: CMake + Ninja + arm-none-eabi-gcc 15.3 + pinned STM32CubeU5 |
| [0005](decisions/0005-bare-metal.md) | Firmware runtime: bare-metal superloop with Stop 2 |
| [0006](decisions/0006-proprietary-license.md) | License: proprietary |

## Hardware

| Doc | What it covers |
|---|---|
| [`hardware/nucleo-u575zi-q-wiring.md`](hardware/nucleo-u575zi-q-wiring.md) | Bring-up wiring on the NUCLEO-U575ZI-Q: PDM mic on ADF1, LoRa on SPI1, VCP console, LEDs, button |

Board and enclosure design sources are in [`../hardware/`](../hardware/README.md).

## Model

| Doc | What it covers |
|---|---|
| [`model/model-selection.md`](model/model-selection.md) | Why DS-CNN, the widths, the control and the challengers |
| [`model/weights-and-sources.md`](model/weights-and-sources.md) | Where weights come from, reference implementations, datasets and their licenses |
| [`model/training.md`](model/training.md) | How the model is trained and exported to the firmware |

The training code is in [`../model/`](../model/README.md).

## Guides

| Doc | What it covers |
|---|---|
| [`receiving-packets-on-laptop.md`](receiving-packets-on-laptop.md) | Seeing decoded packets on the laptop: `/health`, `/events`, the simulator, the planned Pi link |

## Legal

| Doc | What it covers |
|---|---|
| [`legal/LICENSING.md`](legal/LICENSING.md) | What the license covers, SPDX headers, adding third-party material, datasets |
| [`legal/CONTRIBUTOR-AGREEMENT.md`](legal/CONTRIBUTOR-AGREEMENT.md) | The agreement every contributor signs |

The license itself is [`../LICENSE`](../LICENSE); third-party components are listed in [`../THIRD_PARTY_NOTICES.md`](../THIRD_PARTY_NOTICES.md).

## Research and references

| Path | What it is |
|---|---|
| [`research/serra-classifier-and-mcu-selection.pdf`](research/serra-classifier-and-mcu-selection.pdf) | Research brief (2026-11-28): classifier and low-power MCU selection. Source for ADRs 0001 and 0002 |
| [`research/team-structure.png`](research/team-structure.png) | Team structure: leadership, engineering lead, systems & verification, and the five subsystem teams (Power & Boards, Firmware & Mesh, Audio & ML, Base Station & App, Electronics Packaging & Casing) |
| [`refs/README.md`](refs/README.md) | Index of vendor documents (datasheets, reference manuals, app notes) with ID, revision, URL, SHA-256 and terms |
| [`refs/toolchain/ld_manual.md`](refs/toolchain/ld_manual.md) | GNU `ld` manual (linker scripts) |

## Reports

[`reports/`](reports/README.md): dated hardware and end-to-end test reports, `reports/<area>/YYYY-MM-DD-<topic>.md`. The README there has the conventions and a template.

## Archive

[`archive/pico-2w/`](archive/pico-2w/README.md): frozen docs, test reports and vendor references from the Pico 2 W / BLE prototype (v0.5.x). Not maintained; kept for the measurements and the reasoning.
