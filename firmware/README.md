# firmware

Firmware for the Serra sensor nodes. A node listens for a whistle, a scream or the word "help", runs a small int8 classifier on the device, and floods an alert over a LoRa mesh to the base station.

> **Status: scaffold. This doesn't build yet; the Pico SDK build was removed.**
> v0.5.3a removed the Raspberry Pi Pico 2 W / BLE code and its build (Pico SDK CMake, BTstack, CYW43, PIO mic driver, two-core runtime). The portable code is still here, **unchanged and marked "to port"**. The new modules exist as README plans only. Nothing below has been built or run on the STM32U575 yet.

---

## Table of contents

1. [Target hardware](#target-hardware)
2. [Layout](#layout)
3. [Porting table](#porting-table)
4. [Planned toolchain and install](#planned-toolchain-and-install)
5. [Classifier: legacy model](#classifier-legacy-model)
6. [Tool serial protocols (keep them)](#tool-serial-protocols-keep-them)
7. [Open items](#open-items)
8. [History](#history)

---

## Target hardware

| Part | Choice | Status |
|---|---|---|
| MCU | **STM32U575** (Arm Cortex-M33 with FPU, 2 MB flash, 784 KB SRAM including the 16 KB SRAM4) | Chosen |
| Bring-up board | **NUCLEO-U575ZI-Q** (MB1549, on-board ST-LINK V3, VCP on USART1) | Chosen. Pin plan is a draft: [`board/nucleo_u575zi_q/`](board/nucleo_u575zi_q/README.md) |
| Mic | Digital PDM MEMS, **Infineon IM69D128S** candidate, on **ADF1 + LPDMA1** into a ring in **SRAM4** | Candidate: [`audio/`](audio/README.md) |
| Classifier | int8 **DS-CNN** trained by Serra (DS-CNN-32 / DS-CNN-48 lead; BC-ResNet-1 as challenger only), on **TFLM + CMSIS-NN** | DS-CNN not trained yet; legacy model in place ([below](#classifier-legacy-model)) |
| Radio | **LoRa**, node ↔ node and node → base station. SX126x-class likely | **Module TBD**: [`radio/`](radio/README.md) |
| Runtime | Bare-metal **superloop** with ISR/DMA event flags, sleeping in **Stop 2** | Planned: [`app/`](app/README.md), [`runtime/`](runtime/README.md) |
| Base station | Raspberry Pi 5 with an SPI LoRa HAT (module TBD), decoding packets for the laptop app | See `base-station/` |

The wire format, [`mesh/packet.h`](mesh/packet.h) (18 bytes for an alert), doesn't change. It's a contract with `base-station/` and `app/`.

---

## Layout

Actual tree as of v0.5.3a. "to port" means the code is kept unchanged and still uses Pico SDK / BLE calls; "plan" means a README only.

```
firmware/
├── README.md                 # this file
├── app/README.md             # plan: superloop main.c, node.c (detection → alert), console
├── runtime/README.md         # plan: ISR event flags + SPSC ring (replaces the Pico two-core ipc)
├── platform/
│   ├── README.md             # plan: platform.h API (time, rand, UID → node ID, sleep, console)
│   └── stm32u5/README.md     # plan: startup/system/linker from STM32CubeU5 (+ .sram4), LPTIM1, RNG, Stop 2, TFLM port
├── board/
│   └── nucleo_u575zi_q/
│       ├── README.md         # plan: DRAFT pin table (PDM on ADF1, LoRa on SPI1, VCP, LEDs, button)
│       └── cubemx/README.md  # slot for a CubeMX .ioc (toolchain = CMake)
├── radio/README.md           # plan: radio.h API, airtime, LoRa changes to the mesh; module TBD
├── audio/README.md           # plan: ADF1 + LPDMA1 → SRAM4; calibration method and detection flow kept from listen.c
├── mesh/                     # to port
│   ├── packet.h              # wire format (contract; layout unchanged)
│   ├── mesh.c / mesh.h       # node ID, msg_id, dedup, flooding relay
│   ├── tx_queue.c / .h       # outgoing queue (still BLE advertising-slot rotation)
│   └── console.c / .h        # serial test console (a / b / u / s / h)
├── classifier/               # to port; LAYOUT MUST STAY AS IS (model/ depends on these paths)
│   ├── classifier.h / .cc    # C API over features + TFLM + event logic
│   ├── features.c / .h       # microfrontend features; also compiled on the PC by model/features.py
│   ├── model_data.h / .cc    # LEGACY v0.5 int8 model (46,616 B), written by model/train.py
│   └── third_party/          # vendored microfrontend (Apache-2.0) + KISS FFT (BSD-3)
├── cmake/README.md           # plan: toolchain file, stm32cubeu5.cmake, tflm.cmake, image.cmake, presets
├── tests/README.md           # plan: host unit tests (packet vs vectors.json, mesh, tx_queue, airtime, features)
└── tools/                    # to port; serial protocols must stay the same
    ├── classifier_bench/main.c   # classifier on the board: arena, timing, test scores, live mic
    └── mic_capture/main.c        # streams the mic over serial for model/record.py
```

`firmware/build/<preset>/` is where builds will go (git-ignored).

---

## Porting table

Every kept source file, and exactly which Pico SDK, BLE or old-mic APIs it still uses. Line numbers are as of v0.5.3a, after the SPDX header pass (re-checked 2026-11-28). Headers marked **(deleted)** were removed with the Pico code, so these files can't compile until ported.

### `mesh/mesh.c`

| Line | Uses | Replace with |
|---|---|---|
| 18 | `#include "ble.h"` **(deleted)** | `radio/radio.h` |
| 19–21 | `#include "pico/rand.h"`, `"pico/time.h"`, `"pico/unique_id.h"` | `platform.h` |
| 121 | `to_ms_since_boot(get_absolute_time())` | `platform_now_ms()` |
| 163–168 | `pico_unique_board_id_t`, `pico_get_unique_board_id()`, `PICO_UNIQUE_BOARD_ID_SIZE_BYTES` (`node_id_from_board()`) | `platform_uid()` → `mesh_node_id_from_uid()`: XOR fold of 96 bits, never `0xFFFF` |
| 199 | `uint8_t buf[MESH_ADV_BUDGET]` | LoRa packet limit (`MESH_MAX_PACKET`) |
| 201, 270 | `get_rand_32()` (relay jitter, `msg_id` seed) | `platform_rand32()`; jitter scaled to airtime |
| 217–229 | `on_ble_rx(pkt, len, rssi, from)`, where `from` is a `BLE_TAG()` | `mesh_on_rx(pkt, len, rssi, snr)`, which also does the magic and length check that `ble.c` used to do |
| 273 | `ble_init(on_ble_rx)` | `radio_init()` / `radio_rx_start()` |
| 51–53, 91–92, 176–187, 232, 314–343 | `mesh_block()` / `is_blocked()` / block list on BLE transmitter tags | **Open decision**: no LoRa last-hop address ([`radio/`](radio/README.md)) |
| — | (new) relay suppression; cancel a pending relay when another copy is heard | [`radio/`](radio/README.md) |

### `mesh/mesh.h`

| Line | Uses | Replace with |
|---|---|---|
| 23–27 | Doc: "then start BLE", "call after `cyw43_arch_init()`" | Comment update when ported |
| 51–60 | `mesh_block(uint16_t tag)` documented as a `BLE_TAG()` | Open decision (see above) |

### `mesh/tx_queue.c` / `mesh/tx_queue.h`

| Line | Uses | Replace with |
|---|---|---|
| .c 14 | `#include "ble.h"` **(deleted)** | `radio/radio.h` |
| .c 16–18 | `#include "pico/async_context.h"`, `"pico/cyw43_arch.h"`, `"pico/time.h"` | `platform.h`; superloop calls `txq_service()` |
| .c 58, 230 | `MESH_ADV_BUDGET` | LoRa packet limit |
| .c 140, 233 | `to_ms_since_boot(get_absolute_time())` | `platform_now_ms()` |
| .c 150–160 | `ble_advertising()`, `ble_advertise_stop()`, `ble_advertise()`: one advertising slot, rotated every `TXQ_ROTATE_MS` | `radio_cad()` + `radio_send()`: listen before talk, duty-cycle budget |
| .c 170–191 | `async_context_add_at_time_worker_in_ms()`, `cyw43_arch_async_context()`, `async_at_time_worker_t` | Called from the superloop; no worker |
| .h 8–10, 17–22, 27 | Docs for the BLE advertising slot / async_context | Comment update when ported |

### `mesh/console.c` / `mesh/console.h` (moves to `app/` when ported)

| Line | Uses | Replace with |
|---|---|---|
| .c 14–16 | `#include "pico/async_context.h"`, `"pico/cyw43_arch.h"`, `"pico/stdlib.h"` | `platform.h` |
| .c 42 | `to_ms_since_boot(get_absolute_time())` | `platform_now_ms()` |
| .c 75–81 | `b <tag>` usage text refers to the BLE tag | Follows the `mesh_block` decision |
| .c 107 | `getchar_timeout_us(0)`, `PICO_ERROR_TIMEOUT` | `platform_console_getc()` (−1 when empty) |
| .c 127–150 | `async_context_add_at_time_worker_in_ms()`, `cyw43_arch_async_context()` | `console_service()` from the superloop on `EV_UART` |
| .h 8–10, 28 | Docs: core 0 / core 1, async_context | Comment update when ported |

### `classifier/classifier.cc` (only the timer changes)

| Line | Uses | Replace with |
|---|---|---|
| 17 | `#include "pico/time.h"` | `platform.h` |
| 273, 277 | `time_us_32()` (sets `stats.last_infer_us`) | `platform_time_us()` |

`classifier.h`, `features.c`, `features.h`, `model_data.*` and `third_party/` use no Pico API. `classifier.h` mentions `mic_read()` in comments only (lines 19 and 67), and its line 12 points at `docs/classifier-interface.md`, now [`docs/architecture/classifier-interface.md`](../docs/architecture/classifier-interface.md). `features.h` line 12 says "compiled for the Pico" in a comment.

### `tools/classifier_bench/main.c`

| Line | Uses | Replace with |
|---|---|---|
| 30–31 | `#include "pico/stdio_usb.h"`, `"pico/stdlib.h"` | `platform.h` + newlib `printf` over `_write` → VCP |
| 34 | `#include "mic.h"` **(deleted)** | `audio/audio_in.h` |
| 36–44 | `PIN_SD` / `PIN_SCK` (INMP441 on GP2 / GP3; the comment cites the old `docs/classifier-interface.md` path) | Board pin plan (ADF1 on PE9 / PE10) |
| 152, 159 | `time_us_32()` | `platform_time_us()` |
| 161 | `mic_is_bitstream()` for the `mic_bitstream` line | No bitstream fallback on the ADF: always print `mic_bitstream 0`, so `model/board_test.py` keeps parsing |
| 181 | `stdio_init_all()` | `platform_init()` + console init |
| 183–185 | `mallinfo()` (heap the feature tables took) | newlib `mallinfo()`; check it works with the chosen `--specs` |
| 186, 197, 205 | `mic_init()`, `mic_read()` | `audio_in_init()`, `audio_in_read()` |
| 189 | `stdio_usb_connected()` sends the report when the PC opens the port | **Open:** the ST-LINK VCP gives the target no "port opened" signal ([open items](#open-items)) |
| 192, 207 | `sleep_ms()`, `sleep_us()` | Event wait / `platform_sleep_until()` |

### `tools/mic_capture/main.c`

| Line | Uses | Replace with |
|---|---|---|
| 22–23 | `#include "pico/stdio_usb.h"`, `"pico/stdlib.h"` | `platform.h` |
| 25 | `#include "mic.h"` **(deleted)** | `audio/audio_in.h` |
| 27–35 | `PIN_SD` / `PIN_SCK` (the comment cites the old `docs/classifier-interface.md` path) | Board pin plan |
| 56–57 | `stdio_init_all()`, `mic_init()` | `platform_init()`, `audio_in_init()` |
| 61 | `mic_read()` | `audio_in_read()` |
| 63 | `sleep_us(500)` | Event wait |
| 69 | `stdio_usb_connected()` | **Open** (same VCP issue) |
| 76–82 | `stdio_put_string()`, `stdio_flush()`, and the `PICO_STDIO_USB_STDOUT_TIMEOUT_US` = 50 ms write timeout from the deleted CMakeLists | Raw writes to the VCP UART (DMA). Keep "a stalled host loses whole packets, never splices audio" |

---

## Planned toolchain and install

**Planned, not scripted yet.** `scripts/install-firmware-tooling.sh` (Pico SDK, picotool, pico-tflmicro) was removed. A new tooling script for the steps below is a follow-up.

| Tool | Version | Notes |
|---|---|---|
| Arm GNU Toolchain, `arm-none-eabi-gcc` | **15.3** | Install from developer.arm.com. The macOS installer puts it at `/Applications/ArmGNUToolchain/15.3.rel2/arm-none-eabi/bin`; add that to `PATH`. `arm-none-eabi-gcc --version` prints `15.3.1` |
| CMake | ≥ 3.25 (for presets) | `brew install cmake` or apt |
| Ninja | any recent | `brew install ninja` or apt |
| STM32CubeU5 | **v1.9.0**, pinned | Sparse clone, below |
| STM32CubeProgrammer (`STM32_Programmer_CLI`) | current | **Manual install** from st.com (needs an st.com account; it can't be scripted). Flashes over the ST-LINK |
| OpenOCD | with STM32U5 support | `brew install openocd` or apt; for debugging (Cortex-Debug) and as a second flasher |
| `pico-tflmicro` at `dfea53b` | interim | The existing `~/pico/pico-tflmicro` checkout, used as the TFLM source tree ([`cmake/README.md`](cmake/README.md)) |

STM32CubeU5 v1.9.0: only the HAL and CMSIS are needed, so skip `Projects/`, `Middlewares/`, the BSPs and the CMSIS DSP/NN/RTOS trees, and init only two submodules:

```sh
git clone --filter=blob:none --no-checkout --branch v1.9.0 \
    https://github.com/STMicroelectronics/STM32CubeU5.git ~/stm32/STM32CubeU5
cd ~/stm32/STM32CubeU5
git sparse-checkout set --no-cone '/*' '!/Projects/' '!/Middlewares/' '!/Utilities/' '!/Drivers/BSP/' \
    '!/Drivers/CMSIS/DSP/' '!/Drivers/CMSIS/NN/' '!/Drivers/CMSIS/Documentation/' \
    '!/Drivers/CMSIS/RTOS/' '!/Drivers/CMSIS/RTOS2/'
git checkout v1.9.0
git submodule update --init --depth 1 Drivers/STM32U5xx_HAL_Driver Drivers/CMSIS/Device/ST/STM32U5xx
git describe --tags    # → v1.9.0
```

CMSIS Core (`Drivers/CMSIS/Core/Include`) is in the main repository. The device templates (startup, `system_stm32u5xx.c`, `STM32U575xx_FLASH.ld`) are in the `cmsis_device_u5` submodule.

Planned build, once [`cmake/`](cmake/README.md) exists:

```sh
cmake --preset nucleo-debug   && cmake --build --preset nucleo-debug     # firmware/build/nucleo-debug
cmake --preset host-tests     && cmake --build --preset host-tests && ctest --preset host-tests
```

`.clangd` at the repo root already uses the STM32U575 flags and reads `firmware/build/nucleo-debug/compile_commands.json`.

---

## Classifier: legacy model

- `classifier/model_data.h` / `.cc` hold the **legacy v0.5 model**: int8, 46,616 bytes, 5 outputs (whistle, scream, help, other speech, background). It was trained on audio recorded through the **INMP441 on the Pico I2S chain**. On the Pico 2 W it took 70.6 ms per inference and 42.9 KB of a 48 KB arena.
- It stays only as an **interim baseline**: to bring up TFLM on the M33 and to check scores bit for bit against the Pico (`model/board_test.py` patterns). Its accuracy on the new PDM mic chain is unknown ([`audio/README.md`](audio/README.md#the-feature-chain-has-to-be-checked-again)).
- It is replaced when **DS-CNN-32** is trained on audio from the new chain. `model/train.py` writes `model_data.*` and `model/features.py` compiles `features.c` + `third_party/` by path, so **the `classifier/` layout must not change**.
- The calibration offset is still passed to `classifier_init()`. The per-node table starts empty on the new boards.

---

## Tool serial protocols (keep them)

`model/record.py`, `model/board_test.py` and `model/dev_ui.py` parse what the two tools send. The formats stay byte for byte the same across the port. Only the transport changes, from Pico USB CDC to the ST-LINK VCP (planned **921600 baud**).

**`mic_capture`**: binary, repeated while a host is reading:

| Bytes | Field |
|---|---|
| 4 | `"SRA1"` |
| 4 | index of the packet's first sample since boot (uint32, little-endian); gaps mean lost audio |
| 768 | 256 samples, signed 24-bit little-endian |

That is about 48.5 KB/s, which needs ≥ ~485 kbaud at 8N1. 921600 baud fits; 115200 doesn't.

**`classifier_bench`**: text, one `key value...` line each, sent when the PC opens the port:

```
init ok|failed
arena <bytes used> <bytes reserved>
heap <bytes the feature tables took>
pattern <n> <5 scores, 0-255>        # n = 0..3, fixed LCG inputs; board_test.py builds the same ones
infer_us <min> <mean> <max>          # over 20 runs
features_us <per 20 ms frame>
mic_bitstream 0|1
live
```

After `live`, one line per 240 ms window and one per detection:

```
w <level, tenths of dB> <ran model 0|1> <infer us> <5 scores>
alert <class_id> <confidence> <peak_level> <blast_count>
```

---

## Open items

1. **LoRa module and region** (US915 vs EU868) aren't chosen; SF/BW/CR, sync word and power are TBD. Radio code stays a stub until then.
2. **`mesh_block` / desk multi-hop testing:** LoRa has no last-hop address. Needs a decision ([`radio/`](radio/README.md)).
3. **"Port opened" trigger for the tools:** `stdio_usb_connected()` has no equivalent on a UART behind the ST-LINK VCP. Options: start on any byte from the PC (needs a one-line change in the `model/` tools), on the user button, or repeat the report. This affects the "protocols unchanged" goal.
4. **Mic:** IM69D128S is a candidate only. Clock, decimation, startup time and 24-bit scaling are to be measured. The feature chain must be re-checked against the INMP441-trained model.
5. **Pin plan** is a draft: check every pin against DS13737 / UM2861 (draft table in [`board/nucleo_u575zi_q/README.md`](board/nucleo_u575zi_q/README.md); connector pins, sources and the rows still UNVERIFIED in [`docs/hardware/nucleo-u575zi-q-wiring.md`](../docs/hardware/nucleo-u575zi-q-wiring.md)). The ST PDFs still have to be downloaded by hand ([`docs/refs/README.md`](../docs/refs/README.md#manual-download-needed)).
6. **`MESH_ADV_BUDGET`** (24, the legacy BLE limit) is still the name in `packet.h`, `mesh.c` and `tx_queue.c`. It is to become a LoRa limit (`MESH_MAX_PACKET`, planned 32) when the mesh is ported.
7. **TFLM:** move from the interim pico-tflmicro tree to a pinned upstream `tensorflow/tflite-micro` `cortex_m_generic` build.
8. **Heartbeat payload** (`MESH_TYPE_HEARTBEAT`) is still undefined; agree it with the base station and app.
9. **Tooling script** for the install steps above.
10. Kept source files carry the `LicenseRef-Serra-Proprietary` SPDX header. Some comments in them still describe the Pico (core 0 / core 1, BLE, `docs/classifier-interface.md`); they are updated as each file is ported.

---

## History

The Pico 2 W prototype (RP2350 + CYW43439, BLE advertising mesh, INMP441 over PIO) was last fully described in this README at v0.5.2 and lives in git history. The Pico flashing guide moved to [`docs/archive/pico-2w/flashing_pico.md`](../docs/archive/pico-2w/flashing_pico.md). Hardware reports from that prototype are in [`docs/archive/pico-2w/reports/`](../docs/archive/pico-2w/README.md).
