# firmware/runtime

**Status: not started.** This is the glue between interrupts and the superloop. It replaces the Pico's two-core `ipc.c` / `ipc.h`, which used a `queue_t` from core 1 to core 0 plus an `async_context` when-pending worker on the CYW43 context. Those files, and the empty `node_state.c` / `node_state.h` placeholders, were removed in v0.5.3a.

On the STM32U575 there is one core and no SDK scheduler. ISRs and DMA callbacks only set flags or push into a ring. All real work happens in the superloop ([`../app/README.md`](../app/README.md)).

## Planned: `events.h` (ISR event flags)

| Item | Meaning |
|---|---|
| `EV_RADIO`, `EV_AUDIO`, `EV_UART`, `EV_TICK`, `EV_BUTTON` | One bit each in a 32-bit mask |
| `void events_set(uint32_t bits)` | Safe from any ISR. An atomic OR (`__atomic_fetch_or`, which compiles to LDREX/STREX on the M33) |
| `uint32_t events_take(void)` | Main loop only: read and clear every bit at once |
| `bool events_pending(void)` | For the sleep check, called with interrupts masked |

## Planned: `spsc_ring.h` (single-producer, single-consumer ring)

| Item | Meaning |
|---|---|
| `spsc_ring_t` | Fixed-size element storage, power-of-two count, `head` written only by the producer, `tail` only by the consumer |
| `void spsc_init(spsc_ring_t *r, void *storage, size_t elem_size, size_t count)` | No allocation |
| `bool spsc_push(spsc_ring_t *r, const void *elem)` | Producer side (an ISR). Never blocks; returns false and counts a drop when full |
| `bool spsc_pop(spsc_ring_t *r, void *elem)` | Consumer side (the main loop) |
| `size_t spsc_count(const spsc_ring_t *r)` | Rough fill level, for stats |

Memory ordering: write the element, then a `__DMB()`, then publish `head`. The consumer does the mirror steps. Uses: UART receive bytes for the console, and received radio frames (with RSSI/SNR) if `radio_service()` doesn't read them straight from the radio.

## What the old `ipc` did, and where it goes

| Old (Pico, two cores) | New (U575, one core) |
|---|---|
| core 1 `ipc_post(det)` → `queue_t` (8 entries) → `async_context_set_work_pending()` | The superloop calls `node_on_detection()` straight after `classifier_poll()` returns true. No queue is needed |
| core 0 `drain()` worker: `to_alert()` + `mesh_send_alert()` | `app/node.c` |
| "queue full, detection dropped" log | Not needed; drops are counted in the rings instead |

Host unit test planned: `test_spsc_ring.c` ([`../tests/README.md`](../tests/README.md)).
