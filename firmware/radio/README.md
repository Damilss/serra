# firmware/radio

**Status: not started. The LoRa module is not chosen (TBD).** An SX126x-class transceiver (Semtech SX1262 or a module built on one) is the likely choice: the board pin plan (BUSY, DIO1, NSS, RESET on SPI1) assumes one. The region and band plan (US915 or EU868) is open too.

This folder replaces the BLE link of the Pico prototype (`mesh/ble.c`: non-connectable advertising plus passive scan through BTstack on the CYW43439), removed in v0.5.3a.

## Over the air

- **The LoRa payload is the raw Serranet packet**: the 9-byte header plus payload from [`../mesh/packet.h`](../mesh/packet.h), 18 bytes for an alert. It has no wrapper, unlike the BLE manufacturer-data field. So the base station's `protocol.decode()` works on it unchanged.
- **Explicit header, CRC on.** The radio checks length and CRC; `mesh_on_rx()` still checks `MESH_MAGIC` and the length.
- Spreading factor, bandwidth, coding rate, sync word, preamble and TX power are TBD. They go in a planned `lora_params.h` shared by node and base-station HAT.
- `MESH_ADV_BUDGET` (24, the legacy BLE limit) is to become a LoRa limit (`MESH_MAX_PACKET`, planned 32) during the port.

## Planned API: `radio.h` (Markdown only; no code yet)

| Item | Meaning |
|---|---|
| `radio_caps_t` | What the driver can do: `max_payload`, `has_cad`, and `uint32_t (*airtime_us)(uint8_t len)` for the current settings |
| `int radio_init(const radio_caps_t **caps)` | Reset, configure, report caps |
| `int radio_send(const uint8_t *buf, uint8_t len)` | Start one transmission; returns at once. TX done is an event (DIO1 → `EV_RADIO`) |
| `int radio_cad(void)` | Start channel activity detection; the result (busy / free) arrives as an event |
| `int radio_rx_start(void)` | Continuous receive; frames come out of `radio_service()` with RSSI and SNR |
| `void radio_sleep(void)` | Lowest-power radio state, for Stop 2 |
| `void radio_service(void)` | Called from the superloop when `EV_RADIO` is set: reads the IRQ status, hands RX frames to `mesh_on_rx(pkt, len, rssi, snr)`, and reports TX/CAD done to the tx queue |
| `radio_stub.c` (planned) | Does nothing but loop sent frames back, so the app runs before the module arrives |
| `fake_radio.c` (planned, tests) | Host fake for the mesh and tx queue tests |

### Airtime

Semtech's time-on-air formula (SX1261/2 datasheet, LoRa modem section; to verify there):
`T_sym = 2^SF / BW`, `T_preamble = (N_preamble + 4.25) · T_sym`,
`N_payload = 8 + max(ceil((8·PL − 4·SF + 28 + 16·CRC − 20·IH) / (4·(SF − 2·DE))) · (CR + 4), 0)`.
Worked examples for an 18-byte alert with an 8-symbol preamble, explicit header, CRC on and CR 4/5: about **51 ms at SF7 / 125 kHz**, and about **1.32 s at SF12 / 125 kHz** (with low-data-rate optimization). The real numbers depend on the settings chosen. A planned `lora_airtime.c` computes this and gets a host test.

## Changes the mesh needs for LoRa (in `mesh/`, to port)

| Today (BLE) | LoRa plan |
|---|---|
| `tx_queue.c` rotates up to 8 packets through **one advertising slot**, 300 ms each, every 25 ms tick | One transmission at a time. **Listen before talk** with CAD: if busy, back off a random time and retry. Each queued packet is sent a set number of times, not advertised continuously |
| No duty-cycle limit | **Duty-cycle / airtime budget** per node (for example EU868's 1 % sub-band limit, or US915 dwell-time rules; confirm the region first). The queue refuses or delays packets that would exceed it |
| Relay jitter 10 to 50 ms (`MESH_RELAY_JITTER_*`) | **Jitter scaled to airtime**: a random slot count times the airtime of one packet, so neighbors that heard the same packet don't collide |
| Every node relays every new packet once | **Relay suppression**: if another node's relay of the same `(src, msg_id)` is heard while ours is still waiting, cancel ours |
| Alert / relay lifetimes 5 s | Retune against airtime and the duty budget |
| `mesh_block(tag)` / `BLE_TAG()`: ignore a neighbor by its **BLE address**, to force multi-hop on a desk | **No LoRa equivalent.** A LoRa frame carries no last-hop address, and adding one would change the 18-byte contract. **Open decision:** an RSSI floor for desk tests, attenuators or separate rooms, or a contract change agreed with the base station and app |

The hardware report from 2026-11-14 (BLE, 3 Pico 2 W nodes) showed one-hop relaying working with dedup. None of the LoRa behavior above has been tested.
