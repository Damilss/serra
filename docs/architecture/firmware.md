# Node firmware architecture

> **Planned design. The firmware is currently a scaffold.** Nothing on this page has been built or run on the STM32U575. The portable code from the Pico prototype (`mesh/`, `classifier/`, `tools/`) is kept unchanged and marked "to port"; every other module exists only as a README plan. Per-module plans and the porting table are in [`firmware/README.md`](../../firmware/README.md). This page is the overall design those plans fit into.

Decisions behind it: [ADR 0001](../decisions/0001-mcu-stm32u575.md) (MCU), [ADR 0004](../decisions/0004-firmware-toolchain.md) (toolchain), [ADR 0005](../decisions/0005-bare-metal.md) (bare-metal superloop).

---

## Contents

1. [Shape](#shape)
2. [Layers](#layers)
3. [Superloop and events](#superloop-and-events)
4. [Timebase](#timebase)
5. [Audio capture](#audio-capture)
6. [Power states](#power-states)
7. [Memory map and budget](#memory-map-and-budget)
8. [Open points](#open-points)

---

## Shape

- **One core, one loop.** The STM32U575 has a single Cortex-M33. The Pico prototype's split (core 1 for audio and the classifier, core 0 for radio and mesh, joined by a `queue_t`) goes away.
- **Interrupts only signal.** ISRs and DMA callbacks set a bit in an event mask or push into a single-producer, single-consumer ring. All real work happens in the superloop.
- **No RTOS, no runtime heap.** The only allocation is the classifier's feature tables, once, in `classifier_init()` at boot.
- **Sleep whenever idle.** With nothing pending, the loop enters Stop 2. The audio front end keeps capturing into SRAM4 while the core sleeps, and LPTIM1 on the 32.768 kHz LSE keeps time.
- **Portable code reaches the hardware only through `platform.h` and `board.h`**, so `mesh/`, `classifier/` and the tx queue can be unit-tested on the host against fakes.

---

## Layers

```
┌──────────────────────────────────────────────────────────────────────┐
│ app/        main.c (init order, superloop)  node.c (detection→alert)  │
│             console.c (serial test console)                          │
├──────────────────────────────────────────────────────────────────────┤
│ mesh/       packet.h (wire contract)  mesh.c (node ID, dedup, relay) │
│             tx_queue.c (LBT, duty budget, relay suppression)         │
│ classifier/ classifier.cc + features.c + model_data.cc (TFLM, int8)  │
│ audio/      audio_in.h (ADF1 + LPDMA1 → SRAM4 ring)                   │
│ radio/      radio.h (LoRa driver, module TBD)                        │
├──────────────────────────────────────────────────────────────────────┤
│ runtime/    events.h (ISR event bits)  spsc_ring.h                   │
├──────────────────────────────────────────────────────────────────────┤
│ platform/   platform.h: time, rand, UID, sleep, console              │
│   stm32u5/  startup, system, linker (+ .sram4), LPTIM1, RNG, Stop 2  │
│   host/     fakes for host tests                                     │
│ board/      board.h; nucleo_u575zi_q/ (pins, clocks, HAL config)     │
├──────────────────────────────────────────────────────────────────────┤
│ STM32CubeU5 v1.9.0: HAL + CMSIS (pinned, outside the repo)            │
│ TFLM + CMSIS-NN (interim: pico-tflmicro tree at dfea53b)              │
└──────────────────────────────────────────────────────────────────────┘
```

| Folder | Status | Plan |
|---|---|---|
| `app/` | not started | [`firmware/app/README.md`](../../firmware/app/README.md) |
| `runtime/` | not started | [`firmware/runtime/README.md`](../../firmware/runtime/README.md) |
| `platform/` | not started | [`firmware/platform/README.md`](../../firmware/platform/README.md), [`stm32u5/README.md`](../../firmware/platform/stm32u5/README.md) |
| `board/nucleo_u575zi_q/` | draft pin plan | [`README.md`](../../firmware/board/nucleo_u575zi_q/README.md); checked wiring: [`../hardware/nucleo-u575zi-q-wiring.md`](../hardware/nucleo-u575zi-q-wiring.md) |
| `audio/` | not started | [`firmware/audio/README.md`](../../firmware/audio/README.md) |
| `radio/` | not started, module TBD | [`firmware/radio/README.md`](../../firmware/radio/README.md), [`radio-lora.md`](radio-lora.md) |
| `mesh/` | to port | [porting table](../../firmware/README.md#porting-table) |
| `classifier/` | to port (timer call only) | [`classifier-interface.md`](classifier-interface.md) |
| `cmake/`, `tests/` | not started | [`firmware/cmake/README.md`](../../firmware/cmake/README.md), [`firmware/tests/README.md`](../../firmware/tests/README.md) |

---

## Superloop and events

```
init: platform → board → mesh → radio → classifier (relay-only if it fails) → audio → console

for (;;) {
    ev = events_take();                         // read and clear all bits at once
    if (ev & EV_RADIO)  radio_service();        // RX frames → mesh_on_rx(); TX / CAD done → tx queue
    txq_service(now_ms);                        // expiry, listen-before-talk, next due packet
    if (ev & EV_AUDIO)  audio_in_read() → classifier_push(); classifier_poll() → node_on_detection()
    if (ev & EV_UART)   console_service();
    if (ev & EV_BUTTON) ...;
    sleep_if_idle();                            // Stop 2 until the next deadline or interrupt
}
```

Pseudocode for the plan, not a file. The exact init order and loop are in [`firmware/app/README.md`](../../firmware/app/README.md).

| Event bit | Set by | Handled by |
|---|---|---|
| `EV_RADIO` | radio DIO1 on EXTI (RX done, TX done, CAD done) | `radio_service()` |
| `EV_AUDIO` | LPDMA1 half-transfer and transfer-complete | audio read, `classifier_push()`, `classifier_poll()` |
| `EV_UART` | USART1 RX (bytes go into an SPSC ring) | `console_service()` |
| `EV_TICK` | LPTIM1 compare (next deadline: tx queue, relay jitter, LED) | `txq_service()` and timers |
| `EV_BUTTON` | user button on EXTI | test actions |

**Primitives** (planned in [`firmware/runtime/README.md`](../../firmware/runtime/README.md)):

- `events_set(bits)` from any ISR, as an atomic OR (LDREX/STREX on the M33). `events_take()` in the loop only.
- `spsc_ring_t`: fixed-size, power-of-two, no allocation. The producer (an ISR) writes the element, issues a `__DMB()`, then publishes `head`; the consumer mirrors it. When full, push fails and counts a drop; it never blocks.

**Rules for the loop:**

- **Nothing blocks except inference.** One inference of the legacy model took 70.6 ms on the Pico 2 W. The design copes with that because a received frame waits in the radio's buffer until `radio_service()` reads it, and the audio ring holds 256 ms. The U575 figure for DS-CNN-32 has to be measured.
- **No missed wakeups.** The idle check and Stop 2 entry happen with interrupts masked (`disable irq → events_pending()? → WFI → enable irq`). An interrupt that fires in between still wakes the core because WFI wakes on a pending interrupt even when it is masked.
- **Detection to alert is a direct call.** `classifier_poll()` returning true leads straight to `node_on_detection()` and `mesh_send_alert()`. No queue is needed on one core.

---

## Timebase

| Clock | Source | Used for | Runs in Stop 2 |
|---|---|---|---|
| `platform_now_ms()` | **LPTIM1 on the LSE** (32.768 kHz crystal on the Nucleo) | Mesh timers, dedup expiry, tx queue deadlines, relay jitter, packet `timestamp` (uptime ms) | Yes |
| `platform_time_us()` | DWT `CYCCNT` | Measuring inference and feature time (`classifier_stats_t.last_infer_us`) | No (only meaningful while running) |
| SysTick | core | HAL tick, if kept there | No; stops in Stop 2. Whether the HAL tick moves to a timer is open |

LPTIM1 also provides the wake-up for the next deadline: the loop programs its compare register with the earliest pending deadline before going to sleep. LSE presence and start-up on the board are to be verified against UM2861.

---

## Audio capture

```
PDM mic ──CCK0 / SDI0──▶ ADF1 (CIC + decimation to 16 kHz) ──▶ LPDMA1 (circular) ──▶ ring in SRAM4 ──▶ audio_in_read()
```

- **SRAM4 is 16 KiB** (`0x28000000`, from the CMSIS device header in STM32CubeU5 v1.9.0; to confirm against DS13737 / RM0456). The linker script gets a `NOLOAD` `.sram4` section for the ring.
- **Depth:** 16 KiB of 32-bit samples is 4,096 samples, **256 ms** at 16 kHz, the same depth as the Pico's mic buffer. With 16-bit transfers it would be 512 ms. Which width the ADF output and the classifier's 24-bit input path need is open ([research brief](../research/serra-classifier-and-mcu-selection.pdf), §5).
- **Handoff:** LPDMA1 half- and full-transfer interrupts set `EV_AUDIO`; the loop copies the finished half out of SRAM4 into the classifier. At 256 ms depth that is a wake every 128 ms.
- **Why SRAM4:** ADF1, LPDMA1 and SRAM4 are in the U575's autonomous (SmartRun) domain, which is what lets capture continue in Stop 2.
- **Samples** are handed to `classifier_push()` as signed 24-bit in `int32_t`, the format it takes today. Scaling the ADF output to that range needs checking on the board.

Details and the open checks: [`firmware/audio/README.md`](../../firmware/audio/README.md).

---

## Power states

| State | When | Running | Wakes on |
|---|---|---|---|
| **Run** | Feature extraction, inference, mesh and radio servicing, console | Core at SYSCLK (up to 160 MHz; final clock set in the board config) | — |
| **Sleep** (WFI, clocks on) | Short waits where Stop 2 entry and exit would cost more than they save | Peripherals clocked | Any interrupt |
| **Stop 2** | **Default idle state** between events | ADF1 + LPDMA1 capture into SRAM4, LPTIM1 on LSE, EXTI. Core and most clocks stopped. SRAM retained | LPTIM1 deadline, LPDMA1 half / full transfer, radio DIO1 (EXTI), user button (EXTI), USART wake if enabled |
| Standby / Shutdown | **Not used** while listening | Most SRAM and the audio path are lost | — |

Reference figures from the research brief (datasheet headline conditions, not our measurements): Stop 2 at 4.0 µA with 16 KB SRAM retained and 8.95 µA with full SRAM; run mode 19.5 µA/MHz at 3.3 V. Real listening current includes the mic, the ADF, retained banks, the radio's receive schedule and the regulator, and is measured at the battery.

**Power budget rule.** The always-on path (mic, capture, feature extraction, radio receive) sets battery life. Any change to it states its expected cost in the PR (current, duty cycle, wakes per second, inference time). See [CONTRIBUTING](../../CONTRIBUTING.md#mind-the-power-budget).

---

## Memory map and budget

STM32U575ZI memory, from the CMSIS device header in STM32CubeU5 v1.9.0 (to confirm against DS13737 / RM0456):

| Region | Size | Address | Planned use |
|---|---|---|---|
| Flash | 2 MB | `0x08000000` | Vectors, code, TFLM, model weights, constant tables |
| SRAM1 | 192 KB | `0x20000000` | `.data`, `.bss`, stacks, heap (feature tables), TFLM arena |
| SRAM2 | 64 KB | after SRAM1 | Spare; candidate for retained state |
| SRAM3 | 512 KB | after SRAM2 | Spare; room for a larger model or arena |
| SRAM4 | 16 KB | `0x28000000` | **Audio ring only** (`.sram4`, `NOLOAD`) |

**Budget table, to fill on the bench.** The Pico column is the measured legacy build, for reference; it does not carry over.

| Item | Region | Pico 2 W (legacy, measured) | STM32U575 plan | STM32U575 measured |
|---|---|---|---|---|
| Model weights | flash | 46,616 B (legacy v0.5) | DS-CNN-32: 5,696 B of int8 kernel weights (analytic, excludes biases and metadata) | TBD |
| TFLM + CMSIS-NN + feature code (incl. model) | flash | ~215 KB | similar | TBD |
| Total image | flash | ~400 KB with BLE | TBD | TBD |
| TFLM tensor arena | SRAM1 | 48 KB reserved, 42.9 KB used | DS-CNN-32: largest single activation 16,000 B; arena TBD | TBD |
| Feature tables (heap, at init) | SRAM1 | ~11 KB | same code | TBD |
| Feature window (49 × 40 int8) | SRAM1 | 2 KB | same | TBD |
| Audio ring | SRAM4 | 16 KB (in main SRAM) | 16 KiB, all of SRAM4 | TBD |
| Mesh dedup cache (64 entries) and tx queue | SRAM1 | small | small | TBD |
| Radio RX / TX buffers | SRAM1 | — | ≤ 2 × max LoRa payload | TBD |
| Stacks (main + exceptions) | SRAM1 | — | TBD | TBD |
| CPU per inference | — | 70.6 ms at 150 MHz | TBD (DS-CNN-32: ~2.77 M MACs per window, analytic) | TBD |
| Feature code per 20 ms frame | — | 0.75 ms | TBD | TBD |

Once the [planned build](../../firmware/README.md#planned-toolchain-and-install) exists, the cross-build check reads these from the linker's memory-usage report and the map file, and also confirms the vectors at `0x08000000`, the ring in `.sram4` and no Pico symbols in the ELF.

---

## Open points

- Stop 2 entry and exit cost on the board, and whether the 128 ms audio wake leaves enough time asleep to matter.
- HAL tick source once SysTick stops in Stop 2.
- ADF transfer width (16- or 32-bit) and output scaling.
- LoRa module, and with it the radio's own sleep and receive modes ([`radio-lora.md`](radio-lora.md)).
- "Port opened" trigger for the serial tools over the ST-LINK VCP ([`firmware/README.md`](../../firmware/README.md#open-items)).
- Moving TFLM from the interim pico-tflmicro tree to a pinned upstream `tensorflow/tflite-micro` build.
