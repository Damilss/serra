# 0005. Firmware runtime: bare-metal superloop

- **Status:** Accepted
- **Date:** 2026-11-28

## Context

On the Pico 2 W, core 1 ran audio capture and the classifier, and core 0 ran the radio and mesh as `async_context` workers on the CYW43 context, joined by a `queue_t`. The STM32U575 has one core and no SDK scheduler.

The node's job is narrow: capture audio continuously, compute features, occasionally run one inference, flood a few packets, and sleep as much as possible. The lowest-power state that keeps audio capture running is Stop 2, so every design choice has to let the core get there quickly and wake on the right interrupts.

## Decision

- A **bare-metal superloop** on the single core. No RTOS.
- **ISRs and DMA callbacks only signal**: they set bits in an event mask (`events_set()`, atomic OR) or push into a **single-producer, single-consumer ring** (`spsc_ring_t`). All work happens in the loop.
- Event bits: `EV_RADIO` (radio DIO1), `EV_AUDIO` (LPDMA1 half / full transfer), `EV_UART`, `EV_TICK` (LPTIM1), `EV_BUTTON`.
- **Timebase:** LPTIM1 on the LSE for milliseconds (runs in Stop 2); DWT `CYCCNT` for microsecond measurements.
- **Idle = Stop 2**, entered with interrupts masked after checking for pending events, woken by LPTIM1, LPDMA1, or EXTI.
- **No heap after boot.** The only allocation is the classifier's feature tables in `classifier_init()`.

Design detail: [`docs/architecture/firmware.md`](../architecture/firmware.md); module plans in [`firmware/runtime/README.md`](../../firmware/runtime/README.md) and [`firmware/app/README.md`](../../firmware/app/README.md).

## Consequences

- The whole system fits in one readable loop, with no scheduler state to debug and no per-task stacks to size.
- Sleep decisions are in one place, which makes the Stop 2 power path easy to reason about and measure.
- Portable modules (`mesh/`, tx queue, `classifier/`) stay callable from host unit tests through `platform.h` fakes.
- **One inference blocks the loop** (70.6 ms for the legacy model on the Pico; the U575 figure is to be measured). This is acceptable only because received radio frames wait in the radio's buffer and the audio ring holds 256 ms. If a future model takes much longer, the design has to be revisited (split inference, or move to an RTOS).
- Everything time-based (tx queue, relay jitter, LED) is a deadline checked in the loop, not a callback.

## Alternatives considered

| Option | Why not (now) |
|---|---|
| FreeRTOS (STM32CubeU5 middleware) | Tasks and stacks for a workload that is essentially one pipeline; tickless idle and Stop 2 integration add complexity. Revisit if blocking inference becomes a problem |
| Zephyr | Large framework, its own build and drivers; the ADF and LPDMA autonomous-mode setup would still be custom |
| Keep a two-context split (main + one high-priority ISR doing features) | Moves real work into interrupt context, which makes the sleep race and timing harder to verify |
