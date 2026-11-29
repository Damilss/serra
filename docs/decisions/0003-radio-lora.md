# 0003. Radio: LoRa (module open)

- **Status:** Accepted. **The chip, module, Pi HAT, driver and region are still open.**
- **Date:** 2026-11-28

## Context

The prototype flooded alerts over BLE advertisements on the Pico 2 W's CYW43439. That gave a link budget of about 105 dB and tens of meters per hop, which is far too short for a search-and-rescue mesh spread over real terrain. The base station heard the mesh with the Pi 5's built-in Bluetooth.

The archived comparison ([`docs/archive/pico-2w/radio-range-options.md`](../archive/pico-2w/radio-range-options.md)) looked at BLE 1M, BLE Coded PHY, better placement, nRF24L01+ PA/LNA, sub-GHz FSK (RFM69) and LoRa (SX1262). The STM32U575 has no radio, so any choice is an external module.

## Decision

- Nodes talk to each other and to the base station over **LoRa**, through an external module on SPI.
- The base station keeps the **Raspberry Pi 5** and receives through an **SPI LoRa HAT**, behind the existing `Source` interface in `serra-base`.
- **BLE is removed entirely**, from the nodes, the base station (`bleak`, `--company-id`, `company_id` in `/health`) and the wire format (`MESH_COMPANY_ID`).
- **The LoRa payload is the raw Serranet packet** (explicit header, CRC on). The 18-byte alert layout doesn't change ([`docs/architecture/packet-format.md`](../architecture/packet-format.md)).
- The chip, module, HAT, driver, region and radio parameters are **decided later**, each with its own ADR. The pin plan assumes an SX126x-class chip.

## Consequences

- Range per hop goes from tens of meters to (in open terrain) kilometers, at the cost of airtime: an 18-byte alert is about 51 ms at SF7 and 1.3 s at SF12.
- The mesh needs LoRa-specific behavior: listen-before-talk with CAD, relay jitter scaled to airtime, relay suppression, and a duty-cycle or dwell budget ([`docs/architecture/radio-lora.md`](../architecture/radio-lora.md#what-changes-in-the-mesh)).
- `mesh_block` (ignore a neighbor by BLE address, used to force multi-hop on a desk) has no LoRa equivalent: a LoRa frame carries no last-hop address. Open decision.
- Until a module is chosen, the node radio and the base-station LoRa source are stubs, and the Pi's systemd unit isn't deployable. The app and decoder keep working with `--source sim`.
- A driver is a new dependency and needs a license check (Semtech's reference driver is BSD-3-Clause-Clear, with no patent grant; RadioLib is MIT).
- Each module is built for one band, so the region must be chosen before buying hardware.

## Alternatives considered

| Option | Why not |
|---|---|
| Keep BLE 1M | Tens of meters per hop |
| BLE Coded PHY | 2–4× BLE range at best, still 2.4 GHz; probably not supported by the prototype's radio chip |
| nRF24L01+ PA/LNA | 2.4 GHz again (worse through vegetation), ~45 mA receive |
| Sub-GHz FSK (RFM69 / CC1101) | Shorter range than LoRa, ~16 mA receive; less precedent for this kind of mesh |
| LoRa + BLE hybrid (BLE for nearby phones) | Two radios to power and maintain; can be revisited later |
| Wi-Fi | Same band and range problem as BLE, more power |
