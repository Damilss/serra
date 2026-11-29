# firmware/app

**Status: not started.** The node's entry point, a bare-metal superloop, goes here. The Pico `main.c` was removed in v0.5.3a. It ran every core 0 job as an `async_context` worker on the CYW43 context and launched the mic + classifier loop on core 1. The STM32U575 has one core, so that split goes away.

## Planned files

| File | Role |
|---|---|
| `main.c` | Init order, then the superloop |
| `node.c` / `node.h` | Detection → alert: turns a `classifier_result_t` into an `alert_payload_t` and calls `mesh_send_alert()`. Replaces `to_alert()` from the old `runtime/ipc.c` and `post_detection()` from `audio/listen.c` (see [`../audio/README.md`](../audio/README.md#detection-to-alert-to-hops-flow-kept-from-listenc--runtimeipcc)) |
| `console.c` / `console.h` | The serial test console. Ported from [`../mesh/console.c`](../mesh/console.c) (to port; still under `mesh/` for now) |

## Planned init order

1. `platform_init()`: clocks, LPTIM1 time base, DWT, RNG ([`../platform/README.md`](../platform/README.md))
2. `board_init()`: GPIO, LEDs, console on USART1 / ST-LINK VCP ([`../board/nucleo_u575zi_q/README.md`](../board/nucleo_u575zi_q/README.md))
3. `mesh_init()`: node ID from the UID, random `msg_id` seed, tx queue
4. `radio_init()` + `radio_rx_start()` ([`../radio/README.md`](../radio/README.md))
5. `classifier_init(calibration offset)`. **If it fails, log it and carry on as a relay only**, as the Pico node did
6. `audio_in_init()`, then discard the mic's startup samples ([`../audio/README.md`](../audio/README.md))
7. `console_init()`

## Planned superloop

```
for (;;) {
    events = events_take();                    // runtime/: bits set by ISRs (radio DIO1, LPDMA half/full, UART rx, LPTIM)
    if (events & EV_RADIO)  radio_service();   // rx frames -> mesh_on_rx(); tx/CAD done -> tx queue
    txq_service(now_ms);                       // expire, listen-before-talk, send the next due packet
    if (events & EV_AUDIO)  read audio -> classifier_push(); if classifier_poll() -> node_on_detection()
    if (events & EV_UART)   console_service();
    if (nothing pending)    platform_sleep_until(next deadline);   // Stop 2; LPTIM1 or any EXTI/DMA wakes it
}
```

This is pseudocode for the plan, not a file. Points to settle while porting:

- **Inference blocks the loop.** One inference took 70.6 ms on the Pico for the legacy model. Radio receive must not depend on the loop answering quickly: a frame stays in the radio's buffer until `radio_service()` reads it, and the audio ring holds 256 ms.
- **Sleep race.** Check event flags and enter Stop 2 with interrupts masked (the usual `disable irq → check → WFI → enable` pattern), so an ISR that fires in between can't be missed.
- **No heap at runtime, except the classifier's.** The microfrontend allocates its tables with `malloc` in `classifier_init()`, at boot only.
- The LED heartbeat that the deleted `blink_light/` did (toggle every 1000 ms) becomes a board LED toggle driven from the loop.
