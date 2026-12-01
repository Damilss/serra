# docs/refs/lora: LoRa radio references

**Status: decision open.** No LoRa chip or module is chosen yet, so this folder holds no PDFs. It lists the candidates and the documents to fetch once a choice is made. The firmware side is in [`../../../firmware/radio/README.md`](../../../firmware/radio/README.md). The bring-up wiring for a generic SX126x-class module is in [`../../hardware/nucleo-u575zi-q-wiring.md`](../../hardware/nucleo-u575zi-q-wiring.md).

Nodes flood alerts over a LoRa mesh, node to node and on to the base station ([`../../architecture/radio-lora.md`](../../architecture/radio-lora.md)). It does not use LoRaWAN. Each node is an STM32U575. The base station is a Raspberry Pi 5 with an **SPI** LoRa HAT, and it only decodes packets. The existing 18-byte Serra packet ([`firmware/mesh/packet.h`](../../../firmware/mesh/packet.h)) is the payload.

The figures below are from memory of the vendor documents. They are **not yet checked against PDFs in this repo**: confirm each one against the datasheet once it is downloaded.

## Candidate transceiver chips

| Chip | Vendor | Notes | Control pins besides SPI | Datasheet to fetch |
|---|---|---|---|---|
| **SX1262** (lead) | Semtech | Sub-GHz LoRa/(G)FSK, up to +22 dBm. About 118 mA TX at +22 dBm, about 4.6 mA RX (DC-DC mode, per the datasheet's current table; verify). Command-based SPI interface. | NSS, BUSY, DIO1 (IRQ), NRESET; often an RF switch line (DIO2 or a GPIO) and a TCXO supply on DIO3 | SX1261/2 datasheet (DS.SX1261-2), semtech.com |
| SX1261 | Semtech | Same family as SX1262, low-power PA (up to +15 dBm), lower TX current. Suits short range. | Same as SX1262 | Same datasheet as SX1262 |
| LLCC68 | Semtech | Lower-cost and register-compatible with SX1262, but limited spreading-factor/bandwidth combinations (no SF10–SF12 at 125 kHz). Check that the range target fits those limits. | Same as SX1262 | LLCC68 datasheet, semtech.com |
| SX1276 / SX1278 (e.g. HopeRF RFM95W / RFM98W) | Semtech (HopeRF modules) | Older generation, register-based SPI, up to +20 dBm on PA_BOOST. Widely stocked. | NSS, RESET, DIO0 (TxDone/RxDone) plus DIO1..DIO5; **no BUSY line**, so the Nucleo pin plan would change | SX1276/77/78/79 datasheet, semtech.com; RFM95W datasheet, hoperf.com |

The draft Nucleo pin plan assumes an **SX126x-class** part (BUSY + DIO1). Choosing an SX127x part means replanning the control pins.

## Module families to evaluate

Before buying, check: the band (EU868 vs US915: the module's matching network is band-specific), the interface (**raw SPI**, not a UART "transparent" module with its own MCU), TCXO vs crystal, the RF-switch control scheme, and the antenna connector.

| Family | Chip | Interface | Notes |
|---|---|---|---|
| Semtech SX1262 evaluation shields (SX1262MB2xAS) | SX1262 | SPI on Arduino headers | Reference design; plugs into the Nucleo's Arduino headers. Pin mapping to confirm against the draft plan |
| Ebyte E22-xxxM22S | SX1262 | SPI | Small SMD module. Note: Ebyte's **E22-xxxT22D/S** variants are UART modules, which is not what we want |
| Seeed Wio-SX1262 | SX1262 | SPI | Small module |
| HopeRF RFM95W / RFM96W | SX1276 / SX1277 | SPI | SX127x generation, see above |

## Raspberry Pi 5 HATs (base station)

The base station needs a HAT that exposes the transceiver on the Pi's **SPI** bus (plus GPIO for BUSY/DIO/RESET). It must use the same chip family and band as the nodes.

| HAT | Chip | Interface | Notes |
|---|---|---|---|
| Waveshare SX1262 LoRa HAT | SX1262 (Ebyte E22 module) | **UART**, as far as is known | Probably a UART-transparent design, so it doesn't meet the SPI requirement. Confirm before ruling it out: [`radio-lora.md`](../../architecture/radio-lora.md#base-station-hat-options) cites an SX1262 HAT user guide that lists SPI pins (CS, CLK, MOSI, MISO, BUSY, DIO1, DIO4, RST), so check which product and variant that guide is for |
| Adafruit LoRa Radio Bonnet (RFM95W) | SX1276 | SPI | SX127x only |
| Uputronics Raspberry Pi LoRa expansion board | SX1276 (RFM95/98) | SPI | SX127x only |
| A Semtech SX1262 reference board or module on a breakout HAT | SX1262 | SPI | Matches the node choice exactly |

LoRaWAN gateway concentrators (SX1302/SX1303 HATs such as RAK2287) are a different product class. They are not needed for a private node-to-base-station link.

## Airtime and link budget

| Reference | Where | Use |
|---|---|---|
| Semtech LoRa Calculator | semtech.com (desktop tool), plus the online calculators that implement the same formula | Time-on-air, sensitivity and link budget for a given SF/BW/CR/payload |
| AN1200.13, "LoRa Modem Designer's Guide" | semtech.com | Time-on-air formula, symbol time, and the meaning of SF/BW/CR/preamble/header settings |
| SX1261/2 datasheet, "LoRa packet" and "time-on-air" sections | semtech.com | The same formula for the SX126x family, plus the LDRO rule for long symbols |
| Regional rules: ETSI EN 300 220 (EU868 duty cycle, for example 1% in the g1 sub-band); FCC Part 15.247 (US915) | etsi.org, ecfr.gov | Transmit duty-cycle and dwell-time limits that cap how often a node can send |

An 18-byte payload at SF7/125 kHz takes a few tens of milliseconds. At SF12/125 kHz it takes over a second. Use the calculator to confirm before fixing the radio settings.

## When a module is chosen

1. Download the chip datasheet, the module datasheet and the HAT schematic into this folder (`sx1262-datasheet-<rev>.pdf`, and so on).
2. Add them to the index in [`../README.md`](../README.md) with revision, URL, SHA-256 and size.
3. Re-check the LoRa rows in [`../../hardware/nucleo-u575zi-q-wiring.md`](../../hardware/nucleo-u575zi-q-wiring.md) and [`../../../firmware/board/nucleo_u575zi_q/README.md`](../../../firmware/board/nucleo_u575zi_q/README.md) against the module's pinout.
