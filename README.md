<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="serra_brand/logos/svg/serra-lockup-on-dark.svg">
    <img alt="Serra" src="serra_brand/logos/svg/serra-lockup-on-light.svg" height="96">
  </picture>
</p>

# Serra

**Off-grid search-and-rescue sensor network.** Battery-powered sensor nodes (**Serranodes**) listen for a distress whistle, a scream or a shouted "help", classify the sound on the device with a small int8 model, and flood an alert over a LoRa mesh (the **Serranet**) to a base station. The base station, a Raspberry Pi 5 with a LoRa HAT, decodes the alerts and hands them over one USB cable to a laptop, where the app shows rescuers which nodes heard the call and roughly where it came from.

Everything runs locally. Lost hikers are usually where there is no cell service, so Serra needs no internet, no phone network and no cloud.

> **Status: v0.5.3a, migration scaffold.** The node is moving to an STM32U575 with a PDM mic and a LoRa radio. **The node firmware doesn't build yet; porting is in progress.** The app and the base-station decoder run today against simulated nodes. See [Status](#status).

---

## Table of contents

1. [Status](#status)
2. [How it works](#how-it-works)
3. [Hardware](#hardware)
4. [Subsystems](#subsystems)
5. [Audio classifier pipeline](#audio-classifier-pipeline)
6. [Mesh protocol (Serranet)](#mesh-protocol-serranet)
7. [Key decisions](#key-decisions)
8. [Quick start](#quick-start)
9. [Repository layout](#repository-layout)
10. [Brand](#brand)
11. [License](#license)

---

## Status

**Decided**, each with an architecture decision record in [`docs/decisions/`](docs/decisions/README.md):

- **Node MCU:** STM32U575 (Arm Cortex-M33), brought up on a NUCLEO-U575ZI-Q.
- **Classifier:** an int8 DS-CNN trained by Serra (DS-CNN-32 first, then DS-CNN-48), on TensorFlow Lite Micro with CMSIS-NN. BC-ResNet-1 is a challenger only.
- **Radio:** LoRa, node to node and node to base station. BLE is removed entirely.
- **Firmware:** bare-metal superloop that sleeps in Stop 2, built with CMake + Ninja + `arm-none-eabi-gcc` 15.3 against a pinned STM32CubeU5 v1.9.0.
- **Base station:** stays a Raspberry Pi 5 (decoder only), now with an SPI LoRa HAT, linked to the laptop by USB Ethernet.
- **App:** Next.js + local Supabase on the laptop, unchanged.

**Open:**

- **LoRa module and region.** No chip, module, Pi HAT or driver is chosen (SX126x-class is the working assumption), and neither is the band (EU868 or US915). See [`docs/architecture/radio-lora.md`](docs/architecture/radio-lora.md#to-decide-and-to-verify).
- **Final mic.** The Infineon IM69D128S PDM mic is a candidate, not a choice.
- **Custom board.** The Serranode PCB and enclosure are not started.

**What runs today:**

| Part | State |
|---|---|
| [`app/`](app/README.md) | **Runs.** The dashboard runs on a mock feed in the browser; the venue demo (`/demo`) reads the decoder's live stream. The ingest that writes Supabase is planned |
| [`base-station/`](base-station/README.md) | **Runs with `--source sim`.** Decode, dedup, `/events` (SSE) and `/health` work and are tested. The LoRa source is planned |
| [`model/`](model/README.md) | **Runs on the PC.** Features, dataset build, training, int8 export and stream test work. It still builds the legacy v0.5 architecture; DS-CNN-32 is not trained |
| [`firmware/`](firmware/README.md) | **Doesn't build.** Portable code (`mesh/`, `classifier/`, `tools/`) is kept unchanged and marked "to port"; every other module is a README plan |
| [`hardware/`](hardware/README.md) | **Not started.** Folder structure, conventions and the release flow only |

The full table, part by part, is in [`docs/architecture/system-overview.md`](docs/architecture/system-overview.md#what-exists-and-what-is-planned).

Serra began as a Raspberry Pi Pico 2 W / BLE prototype (v0.5.x); its docs, test reports and references are frozen in [`docs/archive/pico-2w/`](docs/archive/pico-2w/README.md).

---

## How it works

```
  Field: battery-powered Serranodes        Base station                     Laptop (localhost, no internet)

  [node] ))) [node] ))) [node] ))) LoRa ))) [ Raspberry Pi 5           ]  USB-C   [ app/                     ]
    STM32U575 + PDM mic + LoRa module       [ + SPI LoRa HAT (TBD)     ] =======> [  ingest (planned)        ]
    classifies on the device,               [ serra-base:              ] Ethernet [   -> Supabase (local)    ]
    floods an 18-byte alert                 [  decode -> dedup         ]  gadget  [   -> map dashboard       ]
            ^                               [  GET /events, GET /health]          [                          ]
            |                                         10.12.194.1:8080
    whistle / scream / "help" heard here
```

1. **Listen.** The PDM mic feeds the MCU's ADF1, and LPDMA1 writes the samples into a ring in SRAM4, so capture keeps running while the core sleeps in Stop 2.
2. **Classify rarely.** A cheap loudness check gates the model. Only when the audio is loud enough does the int8 classifier look at the last second and decide: whistle, scream, "help", other speech or background.
3. **Alert.** A confident whistle, scream or "help" becomes one 18-byte Serranet packet: node ID, sequence number, class, confidence, calibrated loudness, node uptime and (for whistles) the blast count.
4. **Flood.** Every node that hears a new packet relays it once with the TTL decremented, so it spreads across the mesh until it reaches the base station.
5. **Decode.** The Pi receives the packet through its LoRa HAT, decodes it, drops the copies that arrived over several paths, and serves it as a Server-Sent Events stream.
6. **Locate.** The laptop pulls the stream, groups alerts from different nodes that arrive within about 2 s into one event, and highlights the nodes that heard it, weighted by loudness, on the map.

Steps 1 to 4 are the planned node design. Step 5 runs today, with `serra-base --source sim` standing in for the radio. Step 6 runs today in the app's mock feed and its venue demo (`/demo`, which reads the decoder's stream directly); the ingest that writes Supabase is planned. The Pi to laptop link is USB gadget mode: the laptop sees a USB Ethernet adapter, and the Pi is always `10.12.194.1`. The Supabase keys never leave the laptop. Details: [`docs/architecture/system-overview.md`](docs/architecture/system-overview.md).

---

## Hardware

| Part | Role | Status |
|---|---|---|
| **STM32U575** (Cortex-M33 with FPU and DSP, up to 160 MHz, 2 MB flash, 784 KB SRAM including the 16 KB SRAM4) | Node MCU | Chosen ([ADR 0001](docs/decisions/0001-mcu-stm32u575.md)) |
| **NUCLEO-U575ZI-Q** (MB1549, on-board ST-LINK V3) | Bring-up board | Chosen. Draft pin plan in [`firmware/board/nucleo_u575zi_q/`](firmware/board/nucleo_u575zi_q/README.md), wiring in [`docs/hardware/nucleo-u575zi-q-wiring.md`](docs/hardware/nucleo-u575zi-q-wiring.md). Nothing wired or tested yet |
| **Infineon IM69D128S** PDM MEMS mic | Node mic, on ADF1 + LPDMA1 into SRAM4 | Candidate ([`firmware/audio/`](firmware/audio/README.md)); datasheet in [`docs/refs/audio/`](docs/refs/audio/) |
| **LoRa module** (SX126x-class assumed) | Node radio, on SPI | **Not chosen** ([`firmware/radio/`](firmware/radio/README.md)) |
| **Raspberry Pi 5** | Base station: runs the decoder `serra-base`, USB gadget mode to the laptop | In use |
| **SPI LoRa HAT** | Base-station radio; must match the nodes' chip family and band | **Not chosen** ([HAT options](docs/architecture/radio-lora.md#base-station-hat-options)) |
| **Laptop** | Runs the app and Supabase (Docker); powers the Pi over USB-C, or through a powered hub | In use |
| **Serranode board and enclosure** | The custom node | Not started. Altium board projects in [`hardware/boards/`](hardware/boards/README.md), Fusion enclosure releases in [`hardware/enclosure/`](hardware/enclosure/README.md), both stored with Git LFS ([`hardware/README.md`](hardware/README.md)) |

Vendor documents (datasheets, reference manuals, app notes) are indexed in [`docs/refs/README.md`](docs/refs/README.md).

---

## Subsystems

| Folder | What it is | Start here |
|---|---|---|
| [`firmware/`](firmware/README.md) | STM32U575 node firmware in C (C++ for TFLM): `app/`, `runtime/`, `platform/`, `board/`, `audio/`, `classifier/`, `mesh/`, `radio/`, `tools/`, `tests/`. Scaffold: plans per module, portable code to port | [`firmware/README.md`](firmware/README.md), [porting table](firmware/README.md#porting-table), [`docs/architecture/firmware.md`](docs/architecture/firmware.md) |
| [`model/`](model/README.md) | Classifier training pipeline (Python, uv): features shared with the firmware, dataset build, training, int8 export, thresholds | [`model/README.md`](model/README.md), [`model/MODEL_CARD.md`](model/MODEL_CARD.md), [`docs/model/`](docs/model/training.md) |
| [`base-station/`](base-station/README.md) | `serra-base` (Python, uv, aiohttp) on the Pi 5: source → decode → dedup → `GET /events` (SSE) and `GET /health`. Its README is the contract the app codes against | [`base-station/README.md`](base-station/README.md), [`docs/receiving-packets-on-laptop.md`](docs/receiving-packets-on-laptop.md) |
| [`app/`](app/README.md) | Laptop app: Next.js dashboard (field map, rescuer view, venue demo) and a local Supabase schema | [`app/README.md`](app/README.md), [`app/supabase/README.md`](app/supabase/README.md) |
| [`hardware/`](hardware/README.md) | Board (Altium) and enclosure (Fusion) design sources, Git LFS, release flow | [`hardware/README.md`](hardware/README.md) |
| [`docs/`](docs/README.md) | Architecture, decision records, wiring, model docs, guides, legal, vendor references, test reports, the archive of the first prototype | [`docs/README.md`](docs/README.md) |

How to set up, where things go, code style and how changes get merged: [`CONTRIBUTING.md`](CONTRIBUTING.md).

---

## Audio classifier pipeline

One model, five output classes. Only the first three raise alerts.

| Class | Alerts? | `class_id` | Why |
|---|---|---|---|
| `whistle` | Yes | 1 | Hikers are taught to carry one; three blasts is a recognized distress signal. Tracked as a blast count |
| `scream` | Yes | 2 | An injured or lost person screams whether or not they carry a whistle |
| `help` | Yes | 3 | The word people actually shout. A single-keyword spotting problem, the shape TFLM's `micro_speech` example handles |
| `other_speech` | No | — | Keeps "help" honest: ordinary talking near a node must not raise an alert |
| `background` | No | — | Silence, wind, birds, footsteps, music, a noisy room |

- **Features:** 16 kHz mono, 1-second windows through TFLM's audio microfrontend (30 ms frames every 20 ms, 40 filterbank channels, 125 Hz to 7.5 kHz) into a `49 × 40` input. The same C file, [`firmware/classifier/features.c`](firmware/classifier/features.c), is compiled into the training pipeline, so training and device features match bit for bit.
- **Model:** a Serra-trained int8 DS-CNN (DS-CNN-32 first, DS-CNN-48 the wider variant), with a compact conventional CNN as the control and BC-ResNet-1 as a conditional challenger. Full-integer post-training quantization; only ops TFLM runs with CMSIS-NN kernels. No pretrained weights are used or shipped.
- **Today:** [`firmware/classifier/model_data.*`](firmware/classifier/model_data.h) holds the **legacy v0.5 model** (int8, 46,616 bytes), kept as a labelled baseline. It was trained on audio from a different mic chain, so its accuracy on the PDM mic is unknown until DS-CNN-32 is trained on audio from the new chain.
- **Decision rule:** an alert class must have the top score and clear its per-class threshold. Thresholds are picked on the dev set to keep false alerts at or under 0.5% of non-alert windows. Models are compared by per-class event recall at an agreed false-alert rate per node-hour, together with measured energy.

More: [`model/README.md`](model/README.md), [`docs/model/model-selection.md`](docs/model/model-selection.md), [`docs/model/training.md`](docs/model/training.md), [`docs/model/weights-and-sources.md`](docs/model/weights-and-sources.md), and the firmware handoff in [`docs/architecture/classifier-interface.md`](docs/architecture/classifier-interface.md).

---

## Mesh protocol (Serranet)

The exact bytes are a **contract** between the nodes, the base station and the app. The source of truth is [`firmware/mesh/packet.h`](firmware/mesh/packet.h), mirrored by [`base-station/src/serra_base/protocol.py`](base-station/src/serra_base/protocol.py) and checked against it by `base-station/tests/test_protocol.py`. Byte-by-byte layout, an annotated example and the contract tests: [`docs/architecture/packet-format.md`](docs/architecture/packet-format.md).

### Packet

An alert is **18 bytes**, little-endian, packed: a 9-byte header and a 9-byte payload.

| Part | Fields |
|---|---|
| Header `mesh_pkt_t` (9 B) | `magic` (`0x5E`), `src` (origin node ID), `dst` (`0xFFFF` = broadcast), `msg_id` (per-origin sequence number), `ttl` (hops remaining, starts at 4), `type` (1 = alert, 2 = heartbeat) |
| Alert `alert_payload_t` (9 B) | `class_id` (1 whistle, 2 scream, 3 help), `confidence` (0–255), `peak_level` (calibrated dB in tenths, 853 = 85.3 dB), `timestamp` (origin uptime in ms, not synced), `blast_count` (whistles only; 3 = distress pattern) |

The heartbeat payload is not defined yet.

### Flooding rules

A node that receives a packet:

1. Checks the `magic` byte and the length; anything else is not Serranet and is dropped.
2. Looks up `(src, msg_id)` in a recently-seen cache and drops it if seen.
3. Records it as seen and delivers it locally if relevant.
4. If `ttl > 0`, decrements `ttl`, waits a random jitter and relays it.

Relays never change `src` or `msg_id`, so every copy of an alert carries the same pair no matter which path it took. The base station uses the same pair to drop repeats and reports `hops = 4 − ttl`. On LoRa the jitter scales with airtime, and the mesh adds listen-before-talk, relay suppression and a duty-cycle budget ([`docs/architecture/radio-lora.md`](docs/architecture/radio-lora.md#what-changes-in-the-mesh)).

### Node IDs and sequence numbers

- **`src`** is a 16-bit node ID derived from the MCU's factory unique ID, so no board needs configuring. On the STM32U575 the plan is an XOR fold of the 96-bit UID, never `0xFFFF`.
- **`msg_id`** is seeded randomly at boot and incremented per packet, so a node that reboots doesn't reuse IDs its neighbors still have cached.
- **Cache expiry:** seen entries expire after 60 s, as a second guard against the same problem.

### LoRa framing and calibration

- **The LoRa payload is the raw Serranet packet**, starting at the magic byte, in explicit header mode with CRC on. The radio adds RSSI and SNR as metadata. Radio settings (band, SF, BW, CR, sync word) are not fixed until the module is chosen.
- **`peak_level`** is only comparable across nodes after each node's gain is calibrated once against a reference. The method is in [`firmware/audio/README.md`](firmware/audio/README.md#calibration-method-kept-from-listenc); the per-node table starts empty on the new boards.

Changing the format means changing `packet.h`, `protocol.py`, `vectors.json`, the app's packet view, the docs and (if stored fields change) the Supabase migration in one PR ([CONTRIBUTING](CONTRIBUTING.md#the-packet-format-is-a-contract)).

---

## Key decisions

| ADR | Decision |
|---|---|
| [0001](docs/decisions/0001-mcu-stm32u575.md) | Node MCU: STM32U575, bring-up on NUCLEO-U575ZI-Q, PDM mic on ADF1 + LPDMA1 into SRAM4 |
| [0002](docs/decisions/0002-model-ds-cnn.md) | Classifier: Serra-trained int8 DS-CNN; BC-ResNet-1 as challenger only |
| [0003](docs/decisions/0003-radio-lora.md) | Radio: LoRa between nodes and to the base station; BLE removed; module open |
| [0004](docs/decisions/0004-firmware-toolchain.md) | Firmware build: CMake + Ninja + `arm-none-eabi-gcc` 15.3 + pinned STM32CubeU5 v1.9.0 HAL/CMSIS |
| [0005](docs/decisions/0005-bare-metal.md) | Firmware runtime: bare-metal superloop, ISR event flags, Stop 2 |
| [0006](docs/decisions/0006-proprietary-license.md) | License: proprietary |

How and when to write a new one: [`docs/decisions/README.md`](docs/decisions/README.md). The research brief behind ADRs 0001 and 0002 is [`docs/research/serra-classifier-and-mcu-selection.pdf`](docs/research/serra-classifier-and-mcu-selection.pdf).

---

## Quick start

Everyone needs git, Git LFS and clang-format: run `scripts/install-dev-tooling.sh` (macOS, Linux) or `scripts\install-dev-tooling.ps1` (Windows). Each part also has its own toolchain; you only need the one you work on. Full steps are in each folder's README and in [`CONTRIBUTING.md`](CONTRIBUTING.md#getting-set-up).

### App (laptop)

Needs Node.js 26 (pinned in `app/.nvmrc`). `scripts/install-app-tooling.sh` installs Node, the npm packages, Playwright, gitleaks, Docker and the Supabase CLI on macOS and apt-based Linux.

```sh
cd app
npm install
npm run dev                  # http://localhost:3000, dashboard on its mock feed
npm run mock:decoder         # optional: a fake decoder on :8080 for the /demo page
```

### Base station (simulated nodes)

Needs Python and [uv](https://docs.astral.sh/uv/). No Pi or nodes needed.

```sh
cd base-station
uv sync
uv run serra-base --source sim           # fake mesh; serves :8080
curl http://localhost:8080/health        # in another terminal
curl -N http://localhost:8080/events     # live decoded packets
uv run pytest                            # tests
```

What the output means: [`docs/receiving-packets-on-laptop.md`](docs/receiving-packets-on-laptop.md).

### Model (training)

Needs Python, uv and a host C compiler (the pipeline compiles the firmware's feature code). The downloads are about 5 GB.

```sh
cd model
uv sync
uv run fetch_mswc.py         # "help" and other speech
uv run fetch_sounds.py       # screams and background
uv run dataset.py            # audio -> features
uv run train.py              # train, quantize, test, export
uv run stream_test.py        # simulated live stream
```

### Firmware

**Doesn't build yet.** The planned toolchain (Arm GNU Toolchain 15.3, CMake, Ninja, STM32CubeU5 v1.9.0, STM32CubeProgrammer, OpenOCD) and the planned presets are in [`firmware/README.md`](firmware/README.md#planned-toolchain-and-install).

---

## Repository layout

```
serra/
├── firmware/                  # STM32U575 node firmware (scaffold; doesn't build), see firmware/README.md
│   ├── app/                   # plan: superloop main.c, detection -> alert, console
│   ├── runtime/               # plan: ISR event flags, SPSC ring
│   ├── platform/              # plan: platform.h API
│   │   └── stm32u5/           # plan: startup, system, linker (+ .sram4), Stop 2
│   ├── board/
│   │   └── nucleo_u575zi_q/   # draft pin plan
│   │       └── cubemx/        # slot for a CubeMX .ioc
│   ├── audio/                 # plan: PDM mic on ADF1 + LPDMA1 -> SRAM4
│   ├── radio/                 # plan: LoRa radio.h; module TBD
│   ├── mesh/                  # to port: packet.h (wire contract), flooding, dedup, tx queue, console
│   ├── classifier/            # to port: C API, shared features.c, legacy model_data.*
│   │   └── third_party/       # vendored audio microfrontend + KISS FFT
│   ├── cmake/                 # plan: toolchain file, STM32CubeU5, TFLM, presets
│   ├── tests/                 # plan: host unit tests
│   └── tools/                 # to port: classifier_bench/, mic_capture/
├── model/                     # classifier training pipeline (Python, uv), MODEL_CARD.md
│   └── data/                  # dataset docs; recordings and downloads not committed
├── base-station/              # Pi 5 decoder serra-base (Python, uv)
│   ├── src/serra_base/        # protocol, dedup, events, server, recorder
│   │   └── sources/           # sim (works), replay (planned)
│   ├── tests/                 # pytest, golden packets in vectors.json
│   ├── captures/              # recorded sessions (not committed)
│   └── deploy/                # Pi setup script and systemd unit
├── app/                       # laptop: Next.js dashboard, see app/README.md
│   ├── src/                   # routes, components, lib
│   ├── supabase/              # schema migration and seed data
│   ├── tests/e2e/             # Playwright tests
│   └── scripts/               # git hook helpers, gitleaks wrapper, mock decoder
├── hardware/                  # design sources (Git LFS), see hardware/README.md
│   ├── boards/                # Altium: serranode/, shared libraries/
│   └── enclosure/             # Fusion milestone releases
├── docs/                      # see docs/README.md
│   ├── architecture/          # system overview, firmware, classifier interface, LoRa, packet format
│   ├── decisions/             # ADRs 0001-0006
│   ├── hardware/              # NUCLEO-U575ZI-Q wiring
│   ├── model/                 # model selection, training, weights and sources
│   ├── legal/                 # licensing guide, contributor agreement
│   ├── research/              # classifier and MCU research brief, team structure
│   ├── refs/                  # vendor documents index (audio, lora, nucleo-u575zi-q, stm32cube, stm32u575, toolchain)
│   ├── reports/               # dated test reports
│   ├── archive/pico-2w/       # frozen docs of the first prototype (v0.5.x)
│   └── receiving-packets-on-laptop.md
├── scripts/
│   ├── install-dev-tooling.sh # git, Git LFS, clang-format (everyone; .ps1 on Windows)
│   ├── install-dev-tooling.ps1
│   └── install-app-tooling.sh # Node, npm packages, Playwright, gitleaks, Docker, Supabase CLI
├── serra_brand/               # logos (SVG, PNG), brand kit PDF
├── .vscode/                   # recommended extensions, launch config
├── .clang-format
├── .clangd                    # clangd: STM32U575 flags, firmware/build/nucleo-debug/compile_commands.json
├── .editorconfig
├── .gitattributes             # Git LFS patterns
├── .gitignore
├── AUTHORS.md                 # The Serra Authors
├── CONTRIBUTING.md
├── LICENSE                    # Serra Proprietary Source License 1.0
├── README.md
└── THIRD_PARTY_NOTICES.md
```

---

## Brand

The brand kit is in [`serra_brand/`](serra_brand/): logos for Serra (the system), Serranet (the mesh) and Serranode (the device) as SVG for the app and web and as PNG otherwise, the brand kit PDF, and the rescue signal icon. Colors, type and file naming are in [`serra_brand/README.md`](serra_brand/README.md).

---

## License

**Proprietary. Copyright (c) 2026 The Serra Authors. All rights reserved.** Serra is under the **Serra Proprietary Source License, Version 1.0** ([`LICENSE`](LICENSE), `SPDX-License-Identifier: LicenseRef-Serra-Proprietary`): view only, for authorized persons. It covers the code, hardware designs, model weights, docs and brand. The licensor is The Serra Authors ([`AUTHORS.md`](AUTHORS.md)).

- **Earlier releases** were published under GPL-3.0 and keep those terms for anyone who has them.
- **Third-party components** keep their own licenses: [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md).
- **Plain-language guide**, file headers and the rules for adding third-party code, data or designs: [`docs/legal/LICENSING.md`](docs/legal/LICENSING.md). Contributors sign the [contributor agreement](docs/legal/CONTRIBUTOR-AGREEMENT.md).
