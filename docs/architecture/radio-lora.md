# LoRa radio

How Serra's nodes and base station will talk over LoRa, and what that changes in the mesh. This page carries forward the LoRa material from the archived [`radio-range-options.md`](../archive/pico-2w/radio-range-options.md) (which compared BLE, LE Coded, nRF24, FSK and LoRa for the Pico prototype) and adds what the move to the STM32U575 settles.

> **DECISION OPEN: the LoRa chip, module, Pi HAT, driver and region are not chosen.** LoRa itself is decided ([ADR 0003](../decisions/0003-radio-lora.md)). Everything below that names a part is a candidate to evaluate. No LoRa code exists yet: the node side is planned in [`firmware/radio/README.md`](../../firmware/radio/README.md), the base-station side in [`base-station/README.md`](../../base-station/README.md#planned-lora-source).

**About the numbers.** Figures marked *computed* are our own arithmetic from the inputs given. Figures marked *estimate* are not from a datasheet. Datasheet and regulatory figures were gathered for the archived doc and are not re-checked here; confirm them against the primary source before relying on them. Nothing on this page has been measured.

---

## Contents

1. [Why LoRa](#why-lora)
2. [Link budget](#link-budget)
3. [Airtime vs. spreading factor](#airtime-vs-spreading-factor)
4. [Regulatory limits](#regulatory-limits)
5. [What changes in the mesh](#what-changes-in-the-mesh)
6. [Candidate chips and modules](#candidate-chips-and-modules)
7. [Base-station HAT options](#base-station-hat-options)
8. [Driver options](#driver-options)
9. [Pins on the bring-up board](#pins-on-the-bring-up-board)
10. [To decide and to verify](#to-decide-and-to-verify)
11. [Sources](#sources)

---

## Why LoRa

The prototype's BLE link (CYW43439 on the Pico 2 W) reached tens of meters per hop with a link budget of about 105 dB. A wilderness search-and-rescue mesh needs kilometers. LoRa gets there with sub-GHz propagation and chirp spread spectrum, which trades data rate for receiver sensitivity. Meshtastic runs a hop-limited flooding mesh much like ours on it [^meshtastic]. The cost is airtime: packets are slow, and regional rules cap how much a node may transmit.

## Link budget

Link budget = transmit power + receiver sensitivity: the total path loss a link can tolerate. In free space, every 6 dB more doubles the range [^fspl].

| | Value | Source |
|---|---|---|
| SX1262 max TX power | +22 dBm | [^sx1262] |
| SX1262 sensitivity, SF12 / 125 kHz | about −133 to −137 dBm | [^sx1262-sens] |
| SX1262 sensitivity, SF7 / 125 kHz | roughly 12 dB worse than SF12 | *estimate* [^sx1262-sens] |
| SX1262 RX current | 4.2–4.6 mA (the product page gives both) | [^sx1262] |
| SX1262 TX current at +22 dBm | 118 mA | research brief, §8 |
| Link budget at 14 dBm (EU limit) | **about 135–150 dB** | *computed* [^sx1262-sens] |
| For comparison: prototype BLE | about 105 dB | archived doc |
| Free-space gain of 868 MHz over 2.44 GHz | about 9 dB | *computed* [^fspl] |

**Placement matters as much as the radio.** A link needs its first Fresnel zone at least 60% clear. For a 1 km hop at 868 MHz the zone is about 9 m in radius at the midpoint (*computed* [^fresnel]), so a node lying on the ground loses much of its range to the earth. Mount nodes 1.5–2 m up and measure range before quoting a number.

## Airtime vs. spreading factor

Semtech's time-on-air formula [^toa]:

```
T_sym       = 2^SF / BW
T_preamble  = (N_preamble + 4.25) · T_sym
N_payload   = 8 + max(ceil((8·PL − 4·SF + 28 + 16·CRC − 20·IH) / (4·(SF − 2·DE))) · (CR + 4), 0)
T_packet    = T_preamble + N_payload · T_sym
```

*Computed* for BW = 125 kHz, CR 4/5, 8-symbol preamble, explicit header (IH = 0), CRC on, low-data-rate optimization (DE = 1) at SF11 and SF12. PL = 18 is a Serranet alert ([`packet-format.md`](packet-format.md)); 32 is the planned `MESH_MAX_PACKET`.

| SF | 18-byte alert | 32-byte max packet | 18-byte alerts per node-hour at 1% duty |
|---|---|---|---|
| 7 | 51.5 ms | 71.9 ms | 699 |
| 8 | 92.7 ms | 133.6 ms | 388 |
| 9 | 185.3 ms | 246.8 ms | 194 |
| 10 | 329.7 ms | 452.6 ms | 109 |
| 11 | 659.5 ms | 987.1 ms | 54 |
| 12 | 1,318.9 ms | 1,810.4 ms | 27 |

**Flooding multiplies it.** Every node relays every new packet once. With *n* nodes in range of each other, one alert costs about *n* × airtime of channel time: 10 nodes at SF12 is about 13 s for a single alert. The per-node budget column counts every transmission, so relays and heartbeats come out of the same allowance as a node's own alerts.

The planned `firmware/radio/lora_airtime.c` computes this for the chosen settings, with a host test against these hand-computed values ([`firmware/tests/README.md`](../../firmware/tests/README.md)).

## Regulatory limits

The region is not chosen. Both candidates constrain the design differently. **Check the current rules for the deployment country before choosing settings; these are summaries, not legal advice.**

| Region | Rule | What it means for Serra |
|---|---|---|
| **EU868** | 868.0–868.6 MHz: 25 mW e.r.p., ≤ 1% duty cycle (or LBT + AFA). 869.4–869.65 MHz: 500 mW e.r.p., ≤ 10% duty cycle [^erc] | 1% is 36 s of transmitting per node per hour: the right-hand column above. The node needs a **duty-cycle budget** in the tx queue that refuses or delays packets past it. The 869.4–869.65 MHz sub-band gives 10× the budget and more power, on a single narrow channel |
| **US915** | 902–928 MHz. Frequency-hopping systems with a 20 dB bandwidth under 250 kHz: at least 50 channels, at most **0.4 s dwell** per channel in any 20 s [^fcc] | At 125 kHz an 18-byte alert fits the 0.4 s dwell up to SF10 (330 ms). SF11 and SF12 don't fit on one channel. Hopping over ≥ 50 channels means the nodes and the base station must share a hop sequence, or the design must use another rule (for example a wider-bandwidth digital-modulation mode); to be worked out with the region |

## What changes in the mesh

The flooding logic carries over from the Pico prototype. Its parameters and the transmit path around it change. Planned in [`firmware/radio/README.md`](../../firmware/radio/README.md#changes-the-mesh-needs-for-lora-in-mesh-to-port).

| Topic | Pico / BLE | LoRa plan |
|---|---|---|
| **Framing** | Serranet packet inside a BLE manufacturer-data field | **The LoRa payload is the raw Serranet packet**, explicit header, CRC on. No wrapper ([`packet-format.md`](packet-format.md#lora-framing)) |
| **Transmit** | One advertising slot, up to 8 queued packets rotated through it, 300 ms each | One transmission at a time. **Listen before talk** with CAD: if the channel is busy, back off a random time and retry. Each packet is sent a set number of times |
| **Relay jitter** | 10–50 ms random delay (a BLE advert is under 0.4 ms on air) | **Jitter on the order of one packet's airtime**: a random number of slots, each one airtime long (about 50 ms at SF7, over 1 s at SF12), so neighbors that heard the same packet don't collide |
| **Relay suppression** | Every node relays every new packet once | While a relay is waiting, if another node's relay of the same `(src, msg_id)` is heard, **cancel ours**. Meshtastic does the same [^meshtastic]. Saves airtime in dense areas |
| **TTL vs. airtime** | TTL 4, no airtime limit | TTL, heartbeat interval and spreading factor are chosen together so a flood stays inside the duty-cycle or dwell limits. A higher SF reaches further per hop, so fewer hops may be needed |
| **Lifetimes** | Alert and relay packets queued for 5 s | Retuned against airtime and the duty budget |
| **Packet limit** | `MESH_ADV_BUDGET` = 24 (legacy advertisement limit) | `MESH_MAX_PACKET`, planned 32. LoRa allows up to 255, but every byte costs airtime |
| **Desk multi-hop tests** | `mesh_block(tag)` ignored a neighbor by its BLE address | **No equivalent**: a LoRa frame has no last-hop address. Open decision: an RSSI floor for desk tests, attenuators or separate rooms, or a contract change agreed with the base station and app |
| **Radio metadata** | RSSI | RSSI and SNR per frame |

## Candidate chips and modules

**Not chosen. Examples to evaluate, not recommendations.** The bring-up pin plan assumes an SX126x-class chip (BUSY + DIO1 + NSS + RESET on SPI).

| Chip | Notes |
|---|---|
| Semtech **SX1262** | Most likely choice. Up to +22 dBm, 4.2–4.6 mA RX, 170 dB max link budget per Semtech [^sx1262]. Widest module and driver support |
| Semtech SX1261 | Same family, lower max TX power (about +15 dBm). Enough where regulations cap power at 14 dBm anyway; check its PA efficiency against the SX1262 at the same output |
| Semtech LLCC68 | Lower-cost SX126x variant with a reduced spreading-factor range at 125 kHz; check that the SF we need is supported |
| Semtech SX1276 / SX1278 | Older generation, higher RX current; still common on modules and Pi boards |
| ST **STM32WL** | MCU + sub-GHz radio in one chip. Would replace the external module *and* the STM32U575, which [ADR 0001](../decisions/0001-mcu-stm32u575.md) chose for its audio path; listed for completeness |

Module selection criteria: band variant for the region (modules are built for one band [^waveshare]); TCXO vs. crystal (frequency stability at SF11–12 and over temperature); RF switch control (DIO2 or a separate pin); antenna connector (u.FL / SMA) so the enclosure can use a proper antenna; supply and peak TX current against the node's regulator; certification for the region; availability and lead time.

## Base-station HAT options

The Pi 5 receives through an **SPI** LoRa HAT on its 40-pin header, driven from Python (`spidev` for SPI, `gpiod` for reset and the IRQ line) behind the existing `Source` interface. It must use the same chip family, band and radio settings as the nodes.

| Option | Notes |
|---|---|
| SX1262 HAT with the radio's SPI pins on the header | The kind of board the archived doc cites: its user guide lists CS, CLK, MOSI, MISO, BUSY, DIO1, DIO4, RST [^waveshare]. Matches the planned design directly |
| SX1276-based Pi bonnets (SPI) | Older chip family; only if the nodes also use SX127x |
| "LoRa HAT"s built on a UART module with its own firmware | **Does not fit the plan.** Several popular Pi LoRa HATs put a vendor module with its own UART protocol between the Pi and the radio. They don't expose the radio on SPI and may not send raw payloads. Check the interface before buying |
| Multi-channel gateway concentrators (SX1302 / SX1303 class) | Receive several channels and spreading factors at once. Overkill for one-channel flooding, but relevant if the US915 plan ends up hopping. Higher cost and power |
| A spare node as a USB-serial gateway | The archived doc's alternative: a node running our firmware forwards packets to the Pi over USB serial. Reuses the node radio code; not the current plan |

## Driver options

Either option is a new dependency and needs a decision record before it goes in. License rules: [`docs/legal/LICENSING.md`](../legal/LICENSING.md#adding-third-party-code-data-or-designs).

| Driver | Language | License | Notes |
|---|---|---|---|
| Semtech [`Lora-net/sx126x_driver`](https://github.com/Lora-net/sx126x_driver) [^sx-driver] | C | **BSD-3-Clause-Clear** (no patent grant: "ask first" under our licensing rules) | Semtech's reference driver. Small, plain C; we write the HAL (SPI, BUSY wait, reset, DIO1) on top of the STM32 HAL |
| [RadioLib](https://github.com/jgromes/RadioLib) [^radiolib] | C++ | **MIT** | Supports many chip families (SX126x, SX127x, LLCC68, STM32WL), so the module choice stays more open. Needs a small hardware-abstraction port (SPI, GPIO, timing) for a bare-metal STM32 build |
| Our own minimal driver | C | ours | Only the commands we use (set packet params, TX, RX, CAD, sleep). Most control, most work, most risk |

On the Pi, the driver is Python behind the planned `LoRaDriver` protocol (one implementation per chip family). Whether it is written from the datasheet or wraps an existing library is open; the same license rules apply.

## Pins on the bring-up board

Draft plan on the NUCLEO-U575ZI-Q (from [`firmware/board/nucleo_u575zi_q/README.md`](../../firmware/board/nucleo_u575zi_q/README.md); checked wiring in [`../hardware/nucleo-u575zi-q-wiring.md`](../hardware/nucleo-u575zi-q-wiring.md)):

| Signal | Pin |
|---|---|
| SPI1 SCK / MISO / MOSI | PA5 / PA6 / PA7 (AF5, Arduino D13 / D12 / D11) |
| NSS | PF13 (D7) |
| BUSY | PE13 (D3) |
| DIO1 (IRQ) | PE11 (D5, EXTI11) |
| RESET | PA3 (A0) |

An RF-switch control pin may be needed depending on the module.

## To decide and to verify

- [ ] **Region:** EU868 or US915 (sets the band, power limit, duty-cycle or dwell rules and module variant).
- [ ] **Chip and module**, then the **Pi HAT** to match.
- [ ] **Driver** (Semtech reference vs. RadioLib vs. our own), with a decision record.
- [ ] **Radio parameters:** frequency, SF, BW, CR, sync word, preamble, TX power. These go into a planned `firmware/radio/lora_params.h`, shared with the base station.
- [ ] Desk multi-hop testing without `mesh_block`.
- [ ] SX1262 sensitivity at the chosen SF from Semtech's own datasheet (the archived doc used a third-party copy).
- [ ] Measured range per hop: on the ground vs. 1.5 m up, open terrain and woodland.
- [ ] Measured node current in receive and per transmission, at the battery.

---

## Sources

Carried over from the archived doc; see it for the full notes.

[^fspl]: Free-space path loss grows as 20·log10 of both distance and frequency ([Wikipedia: Free-space path loss](https://en.wikipedia.org/wiki/Free-space_path_loss)). *Computed:* 20·log10(2440 / 868) ≈ 9.0 dB; doubling the distance adds about 6 dB.

[^fresnel]: First Fresnel zone radius at the midpoint: F1 = 8.66·√(D / f) m, with D in km and f in GHz; keep at least 60% clear ([RF Cafe: Fresnel zone](https://rfcafe.com/references/electrical/fresnel-zone.htm)). *Computed:* 1 km at 0.868 GHz gives 9.3 m.

[^sx1262]: Semtech, [SX1262 product page](https://www.semtech.com/products/wireless-rf/lora-connect/sx1262): up to +22 dBm, sensitivity "down to −148 dBm", 4.2 mA receive (overview) or 4.6 mA (feature list), 170 dB maximum link budget.

[^sx1262-sens]: SF12 at 125 kHz: −133 dBm in a third-party copy of Semtech's SX1261/2 datasheet (v1.2), and −136.7 dBm claimed for Seeed's Wio-SX1262 module. *Estimate:* SF7 about 12 dB less sensitive (roughly 2.5 dB per SF step). *Computed:* 14 dBm + 121–137 dB ≈ 135–151 dB.

[^toa]: LoRa time-on-air formula from Semtech AN1200.13 and the SX1261/2 datasheet's LoRa modem section. Values in the table computed with that formula for the stated settings.

[^meshtastic]: Meshtastic blog, [Why Meshtastic uses managed flood routing](https://meshtastic.org/blog/why-meshtastic-uses-managed-flood-routing/): rebroadcast up to a hop limit; before rebroadcasting a node listens, and skips its rebroadcast if another node is already repeating the packet.

[^erc]: CEPT [ERC/DEC/(01)04](https://docdb.cept.org/download/2369) and ERC Recommendation 70-03, Annex 1. Check the current REC 70-03 and national rules before quoting.

[^fcc]: 47 CFR §15.247(a)(1)(i) ([eCFR](https://www.ecfr.gov/current/title-47/chapter-I/subchapter-A/part-15/subpart-C/subject-group-ECFR2f2e5828339709e/section-15.247)): in 902–928 MHz, frequency-hopping systems with a 20 dB bandwidth under 250 kHz need at least 50 channels and may occupy any one channel for at most 0.4 s in 20 s.

[^waveshare]: Waveshare, [Pico-LoRa-SX1262](https://www.waveshare.com/pico-lora-sx1262-868m.htm), sold in 433, 868 and 915 MHz versions; and an [SX1262 HAT user guide](https://cdn.shopify.com/s/files/1/0252/6615/9704/files/SX1262_915M_LoRa_HAT_User_Guide.pdf) for full-size Pis listing CS, CLK, MOSI, MISO, BUSY, DIO1, DIO4, RST.

[^sx-driver]: Semtech, [Lora-net/sx126x_driver](https://github.com/Lora-net/sx126x_driver): reference C driver for the SX126x family, BSD-3-Clause-Clear licensed.

[^radiolib]: RadioLib, [jgromes/RadioLib](https://github.com/jgromes/RadioLib): MIT-licensed radio library; its non-Arduino examples show the hardware layer a port provides (SPI, GPIO, timing).
