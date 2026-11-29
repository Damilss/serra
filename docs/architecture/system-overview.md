# System overview

Serra detects distress sounds (a whistle, a scream, a shouted "help") on battery-powered sensor nodes and gets an alert to a rescuer's screen without any internet or phone network. This page shows how the pieces connect and how far each one has got.

> **Status: scaffold.** The app and the base-station decoder run today against simulated nodes. The node firmware and both LoRa ends are planned and not written yet. See [What exists and what is planned](#what-exists-and-what-is-planned).

---

## The chain

```mermaid
flowchart LR
    subgraph field["Field"]
        N1["Sensor node<br/>STM32U575 + PDM mic<br/>+ LoRa module (TBD)"]
        N2["Sensor node"]
        N3["Sensor node"]
        N1 <-. "LoRa flood mesh" .-> N2
        N2 <-. "LoRa flood mesh" .-> N3
        N1 <-. "LoRa" .-> N3
    end

    subgraph base["Base station: Raspberry Pi 5"]
        HAT["SPI LoRa HAT<br/>(module TBD)"]
        DEC["serra-base<br/>decode → dedup<br/>GET /events (SSE), GET /health"]
        HAT -- "raw Serranet packet<br/>+ RSSI / SNR" --> DEC
    end

    subgraph laptop["Laptop"]
        ING["app/ ingest"]
        DB[("Supabase<br/>(local)")]
        UI["Dashboard<br/>(Next.js)"]
        ING --> DB --> UI
    end

    N2 -. "LoRa" .-> HAT
    N3 -. "LoRa" .-> HAT
    DEC == "USB-C: Ethernet gadget<br/>10.12.194.1:8080" ==> ING
```

Dotted lines are planned. Solid and double lines exist today: the decoder pipeline, the SSE stream and the app run end to end with `serra-base --source sim` standing in for the radio.

### 1. Sensor node

- **MCU:** STM32U575 (Arm Cortex-M33 with FPU, up to 160 MHz, 2 MB flash, 784 KB SRAM including the 16 KB SRAM4). Bring-up is on the NUCLEO-U575ZI-Q. See [ADR 0001](../decisions/0001-mcu-stm32u575.md).
- **Mic:** a digital PDM MEMS mic (Infineon IM69D128S is the candidate) on the U575's ADF1, with LPDMA1 writing samples into SRAM4 so capture keeps going while the core sleeps in Stop 2.
- **Classifier:** an int8 DS-CNN that Serra trains (DS-CNN-32 first, DS-CNN-48 as the wider variant, BC-ResNet-1 as a challenger), run with TensorFlow Lite Micro and CMSIS-NN. Until DS-CNN-32 is trained, the firmware tree carries the v0.5 model as a labelled legacy baseline. See [ADR 0002](../decisions/0002-model-ds-cnn.md) and [`classifier-interface.md`](classifier-interface.md).
- **Radio:** LoRa, through an external module on SPI. **The module and the region (EU868 or US915) are not chosen.** See [ADR 0003](../decisions/0003-radio-lora.md) and [`radio-lora.md`](radio-lora.md).
- **Runtime:** a bare-metal superloop on the single core. Interrupts and DMA set event flags; the loop does the work and sleeps in Stop 2 when there is none. See [ADR 0005](../decisions/0005-bare-metal.md) and [`firmware.md`](firmware.md).

A node turns one detected sound into one 18-byte alert packet: a 9-byte mesh header plus a 9-byte alert payload ([`packet-format.md`](packet-format.md)). It floods that packet over the mesh, and every node that hears it relays it once with the TTL decremented.

### 2. Base station

- **Hardware:** a Raspberry Pi 5 with an SPI LoRa HAT on its 40-pin header (module TBD; it must match the nodes' chip family and band).
- **Software:** `serra-base` (Python, in [`base-station/`](../../base-station/README.md)). A source hands over raw packets; `protocol.decode()` turns them into fields; dedup drops the copies that arrive over several paths; the events go out as Server-Sent Events on `GET /events`, with status on `GET /health`.
- **Sources:** `sim` exists and is tested. `lora` (a `Source` over a `LoRaDriver` protocol) and `replay` (from a recorded NDJSON capture) are planned; their shape is in [`base-station/README.md`](../../base-station/README.md#planned-lora-source).
- **Role:** decoder only. It has no database, no secrets and no internet. The Supabase keys stay on the laptop.

### 3. Link to the laptop

One USB-C cable from the laptop to the Pi's USB-C port. The Pi runs in USB gadget mode (`rpi-usb-gadget`), so the laptop sees a USB Ethernet adapter. The Pi is always `10.12.194.1`; the laptop gets an address in `10.12.194.0/28`. The laptop pulls `/events` from the Pi and resumes with `Last-Event-ID` after a cable blip. How to check the link: [`../receiving-packets-on-laptop.md`](../receiving-packets-on-laptop.md).

### 4. Laptop app

Next.js and a local Supabase, in [`app/`](../../app/README.md). It ingests the event stream, stores nodes and alerts, and shows them on the map dashboard. This stack does not change with the move to STM32 and LoRa.

---

## What exists and what is planned

| Part | State today | Next step |
|---|---|---|
| Wire format (`firmware/mesh/packet.h`, `base-station/src/serra_base/protocol.py`) | **Exists.** 18-byte alert, pinned by `base-station/tests/test_protocol.py` | Firmware-side `test_packet.c` against the shared `vectors.json` (planned) |
| Node firmware | **Scaffold.** Portable code kept and marked "to port" (`mesh/`, `classifier/`, `tools/`); every other module is a README plan. Doesn't build | CMake + STM32CubeU5 build ([ADR 0004](../decisions/0004-firmware-toolchain.md)), platform layer, superloop |
| Classifier model | **Legacy only.** v0.5 int8 model, trained on INMP441 audio from the Pico I2S chain | Train DS-CNN-32 on audio from the new PDM chain ([`../model/`](../model/model-selection.md)) |
| Mic capture (ADF1 + LPDMA1 → SRAM4) | **Planned** ([`firmware/audio/README.md`](../../firmware/audio/README.md)) | Bench on the Nucleo once the mic is chosen |
| Node LoRa radio | **Planned, module TBD** ([`firmware/radio/README.md`](../../firmware/radio/README.md)) | Choose module and region |
| Bring-up board pin plan | **Draft** ([`firmware/board/nucleo_u575zi_q/README.md`](../../firmware/board/nucleo_u575zi_q/README.md)); checked wiring in [`../hardware/nucleo-u575zi-q-wiring.md`](../hardware/nucleo-u575zi-q-wiring.md) | Verify on the board |
| Node PCB and enclosure | **Not started** ([`hardware/`](../../hardware/README.md)) | First board, `hardware/boards/serranode/` |
| Base-station decoder, dedup, SSE, `/health` | **Exists**, runs with `--source sim` | LoRa source |
| Base-station LoRa HAT source | **Planned, module TBD** | Same module family as the nodes |
| Base-station replay source | **Planned** | Implement from the recorder's NDJSON |
| Pi systemd unit | **Not deployable** until a radio source exists | |
| Laptop app (Next.js + Supabase) | **Exists**, unchanged by this migration | |

---

## Contracts between the parts

| Contract | Between | Where it is written |
|---|---|---|
| Serranet packet bytes | nodes ↔ base station ↔ app's packet view | [`packet-format.md`](packet-format.md), `firmware/mesh/packet.h` |
| LoRa radio parameters (band, SF, BW, CR, sync word, preamble) | nodes ↔ base-station HAT | Not fixed yet; planned `firmware/radio/lora_params.h` ([`radio-lora.md`](radio-lora.md)) |
| `/events` and `/health` JSON | base station ↔ app | [`base-station/README.md`](../../base-station/README.md#output-event-stream) |
| Classifier C API and model I/O | `model/` ↔ firmware | [`classifier-interface.md`](classifier-interface.md) |
| Tool serial protocols (`mic_capture`, `classifier_bench`) | firmware tools ↔ `model/` scripts | [`firmware/README.md`](../../firmware/README.md#tool-serial-protocols-keep-them) |
