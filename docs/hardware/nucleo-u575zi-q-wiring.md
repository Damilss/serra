# NUCLEO-U575ZI-Q bring-up wiring

> **This is a planning document.** It describes how the bring-up board will be wired. **No firmware for this wiring exists yet**: `firmware/board/nucleo_u575zi_q/` and the ADF and radio drivers have status "not started". Nothing below has been wired, powered or measured. Every pin has been checked against ST sources (see [How each row was verified](#how-each-row-was-verified)), but the ST PDFs themselves (DS13737, UM2861, MB1549 schematic) could not be downloaded. Re-check against them before the first power-up, using the [bring-up checklist](#bring-up-checklist).

The board is an ST **NUCLEO-U575ZI-Q** (board MB1549, MCU STM32U575ZIT6Q, LQFP144). Two external parts are wired to its headers:

- a **PDM MEMS microphone** breakout (candidate: Infineon IM69D128S) on the **ADF1** digital filter;
- a **LoRa transceiver module**, assumed to be **SX126x-class** (SX1262/SX1261/LLCC68: SPI + BUSY + DIO1). The module isn't chosen yet; see [`../refs/lora/README.md`](../refs/lora/README.md).

The console, LEDs and user button are on the board already.

The firmware pin table that mirrors this document is [`firmware/board/nucleo_u575zi_q/README.md`](../../firmware/board/nucleo_u575zi_q/README.md). Keep the two in sync.

## Connector names

On this Nucleo-144, **CN7, CN8, CN9, CN10** are the ST Zio headers. They carry the Arduino Uno V3 signals (D0–D15, A0–A5) plus extra Zio pins such as D40. **CN11 and CN12** are the ST Morpho headers, which expose every MCU pin. ST's own Nucleo examples use these names, for example "PB8 (Arduino D15 CN7 pin 2, Morpho CN12 pin 3)". Below, "CN10-4" means connector CN10, pin 4.

## Connection table

Status: **OK** means checked against at least one ST source plus an independent board map. **UNVERIFIED** means it couldn't be checked; the reason is given. Source keys are in [References](#references).

| Signal | MCU pin | AF / mode | Nucleo connector + pin | Module pin | Notes | Status |
|---|---|---|---|---|---|---|
| **PDM microphone** | | | | | | |
| Mic power | — | — | 3V3 on the Arduino power header (CN8) | VDD | 1.62–3.6 V. The mic's VDD must equal the MCU's VDD (3.3 V) so that the logic levels match (VIH = 0.7×VDD) [IFX p7] | Pin UNVERIFIED: the CN8 pin number for 3V3 needs UM2861 |
| Mic ground | — | — | GND on CN8 (or any GND) | GND | | Pin UNVERIFIED (UM2861) |
| PDM clock (ADF1_CCK0) | **PE9** | AF3 (`GPIO_AF3_ADF1`) | **CN10-4**, Arduino **D6** | CLOCK (IM69D128S pin 2) | MCU output. Keep the wire short | OK: AF [OPD][HAL]; header [EX-TIM][ZEP][DUINO] |
| PDM data (ADF1_SDI0) | **PE10** | AF3 (`GPIO_AF3_ADF1`) | **CN10-24**, Zio **D40** (not an Arduino Uno pin) | DATA (pin 3) | MCU input. Optional ~100 Ω series resistor at the mic to damp ringing [IFX p10] | OK: AF [OPD][HAL]; header [EX-TIM][DUINO]. **Correction:** the draft plan said only "Morpho" |
| Channel select | — | — | GND | L/R SELECT (pin 4) | Tie to GND: data is then driven on the falling CCK edge and is high-Z on the rising edge [IFX p10, Table 6], so ADF1 samples on the **rising** edge | OK [IFX] |
| **LoRa module (SX126x-class)** | | | | | | |
| SPI1_SCK | **PA5** | AF5 (`GPIO_AF5_SPI1`) | **CN7-10**, Arduino **D13** | SCK | See the LD1 solder-bridge note below | OK: AF [OPD][HAL]; header [EX-SPI][ZEP][DUINO] |
| SPI1_MISO | **PA6** | AF5 | **CN7-12**, Arduino **D12** | MISO | | OK: AF [OPD][HAL]; header [EX-SPI][ZEP][DUINO] |
| SPI1_MOSI | **PA7** | AF5 | **CN7-14**, Arduino **D11** | MOSI | | OK: AF [OPD][HAL]; header [EX-SPI][ZEP][DUINO] |
| NSS (chip select) | **PF13** | GPIO output (software NSS), idle high | Arduino **D7** (expected CN10-2) | NSS | PF13 has no SPI1 AF; software NSS is intended | D7 OK [ZEP][DUINO]; **CN10-2 UNVERIFIED** (inferred from CN10-4 = D6, CN10-6 = D5, CN10-10 = D3) |
| BUSY | **PE13** | GPIO input, polled | **CN10-10**, Arduino **D3** | BUSY | **Must stay polled**: PE13 and the user button PC13 share EXTI line 13, so only one of them can be an interrupt | OK: header [EX-TIM][ZEP][DUINO] |
| DIO1 (IRQ) | **PE11** | GPIO input, EXTI11 | **CN10-6**, Arduino **D5** | DIO1 | Wakes the MCU from Stop 2. That EXTI can wake from Stop 2 still has to be confirmed in RM0456 | Header OK [EX-TIM][ZEP][DUINO]; Stop 2 wake UNVERIFIED (RM0456) |
| RESET | **PA3** | GPIO output (open-drain or push-pull, active low) | **CN9-1**, Arduino **A0** | NRESET | | OK [EX-USART][ZEP][DUINO] |
| ANT_SW (optional) | **PF12** | GPIO output | Arduino **D8** (expected CN7-20) | RF switch / RXEN / TXEN | Only for modules that need a host-driven RF switch; many SX1262 modules drive it from DIO2 | D8 OK [ZEP][DUINO]; **CN7-20 UNVERIFIED** (inferred from CN7-10/12/14 = D13/D12/D11) |
| Module power | — | — | 3V3 on CN8, or a separate 3.3 V supply (see [Power](#power)) | VCC | | Pin UNVERIFIED (UM2861) |
| Module ground | — | — | GND | GND | Common ground with the Nucleo, also when the module has its own supply | — |
| **On-board, no wiring** | | | | | | |
| Console TX (USART1_TX) | **PA9** | AF7 (`GPIO_AF7_USART1`) | ST-LINK V3 virtual COM port (USB) | — | BSP `COM1` | OK [BSP][OPD] |
| Console RX (USART1_RX) | **PA10** | AF7 | ST-LINK VCP | — | | OK [BSP][OPD] |
| LD1 (green) | **PC7** | GPIO output | on board (also CN12-19) | — | Default solder bridges put LD1 on PC7 | OK [BSP][EX-TIM-LED] |
| LD2 (blue) | **PB7** | GPIO output | on board | — | | OK [BSP][DUINO] |
| LD3 (red) | **PG2** | GPIO output | on board | — | | OK [BSP][DUINO] |
| User button B1 | **PC13** | GPIO input, EXTI13 | on board | — | Owns EXTI line 13 (see BUSY) | OK [BSP][EX-IOC] |
| IDD measurement | — | — | **JP5** | — | Remove JP5 and put an ammeter across it to measure MCU current [EX-PWR] | OK [EX-PWR]; what JP5 does and doesn't include is UNVERIFIED (UM2861) |

### Notes from the checks

- **LD1 / PA5 solder bridge.** ST's Arduino-core variant for this board says LD1 is on PC7 with "SB21 ON / SB23 OFF (default)", and on PA5 otherwise [DUINO]. **Keep the default.** With SB23 closed, LD1 would load SPI1_SCK. Not yet checked against UM2861.
- **Alternate functions on the LoRa control pins.** PE13 can also be SPI1_SCK (AF5), and PE11 can be SPI1_RDY (AF5) [OPD]. Both are used as plain GPIO here, so their AF stays unset. Don't enable either as SPI1 by mistake.
- **No conflicts with on-board functions were found** for PE9, PE10, PE11, PE13, PF12, PF13, PA3, PA5, PA6 or PA7 in the BSP. UM2861 must still be checked for solder bridges and other on-board use of these pins.
- **The draft plan was correct** on every MCU pin and AF. The only correction is the PE10 header position: it is Zio **CN10-24 (D40)**. The draft said only "Morpho", and its Morpho pin number is still unknown. The same correction is in `firmware/board/nucleo_u575zi_q/README.md`.

## Diagram

```mermaid
flowchart LR
  subgraph NUCLEO["NUCLEO-U575ZI-Q (STM32U575ZIT6Q)"]
    direction TB
    ADF["ADF1<br/>PE9 CCK0 (AF3) - CN10-4 / D6<br/>PE10 SDI0 (AF3) - CN10-24 / D40"]
    SPI["SPI1<br/>PA5 SCK - CN7-10 / D13<br/>PA6 MISO - CN7-12 / D12<br/>PA7 MOSI - CN7-14 / D11"]
    GPIO["GPIO<br/>PF13 NSS - D7<br/>PE13 BUSY - CN10-10 / D3<br/>PE11 DIO1 (EXTI11) - CN10-6 / D5<br/>PA3 RESET - CN9-1 / A0<br/>PF12 ANT_SW (opt.) - D8"]
    PWR["3V3 / GND (CN8)<br/>JP5 = IDD"]
    ONB["On board: USART1 PA9/PA10 to ST-LINK VCP<br/>LD1 PC7, LD2 PB7, LD3 PG2, B1 PC13"]
  end
  subgraph MIC["PDM mic breakout (IM69D128S)"]
    MVDD["VDD"]; MGND["GND"]; MCLK["CLOCK"]; MDAT["DATA"]; MSEL["L/R SELECT"]
  end
  subgraph LORA["LoRa module (SX126x-class, TBD)"]
    LSCK["SCK"]; LMISO["MISO"]; LMOSI["MOSI"]; LNSS["NSS"]; LBUSY["BUSY"]; LDIO1["DIO1"]; LRST["NRESET"]; LSW["RF switch (opt.)"]; LVCC["VCC"]; LGND["GND"]
  end
  ADF -- CCK0 --> MCLK
  MDAT -- SDI0 --> ADF
  MSEL --- MGND
  PWR --- MVDD
  PWR --- MGND
  SPI --> LSCK
  LMISO --> SPI
  SPI --> LMOSI
  GPIO --> LNSS
  LBUSY --> GPIO
  LDIO1 --> GPIO
  GPIO --> LRST
  GPIO -.-> LSW
  PWR --- LVCC
  PWR --- LGND
```

## Power

- **Logic is 3.3 V throughout.** This assumes the board's default MCU supply of 3.3 V (UNVERIFIED: check the VDD options in UM2861). The mic accepts 1.62–3.6 V [IFX p7]. SX126x parts take 1.8–3.7 V (SX1261/2 datasheet; not yet in `docs/refs`).
- **LoRa transmit current.** An SX1262 at +22 dBm draws about **118 mA** peak (SX1261/2 datasheet, to be confirmed once downloaded), plus the module's own overhead. The capacity of the Nucleo's 3V3 rail, and how much of it the board itself uses, is **UNVERIFIED** (UM2861 power-supply section). Until that is checked:
  - during first bring-up, set TX power low (for example +14 dBm or below);
  - for full-power tests, power the module from a separate 3.3 V supply rated well above 150 mA, with **a common ground** to the Nucleo;
  - don't feed the module from the 3V3 pin while JP5 is open for IDD measurement, or the measurement includes the radio.
- **Decoupling.**
  - Mic: **100 nF** from VDD to GND as close to the mic VDD pad as possible [IFX p10]; Infineon also recommends **1 µF** near VDD for best SNR [IFX p7, note 1]. Most breakouts already fit these; check yours.
  - LoRa module: follow the module datasheet. As a starting point, add a **10–47 µF** bulk capacitor plus **100 nF** at the module's VCC pin, because TX current steps cause dips on long jumper wires.
- **Wiring.** Keep the PDM clock and data wires short (a few cm) and next to a ground wire. The mic's DATA output can drive at most 100 pF [IFX p7].

## PDM clock range vs ADF configuration

**Mic limits** (IM69D128S, [IFX p7, Table 3]):

| Mode | CLOCK frequency |
|---|---|
| Standby | below 350 kHz (DATA is high-Z) |
| Low-power mode | 380 kHz – **1.020 MHz** (typ. 768 kHz), about 180 µA |
| Normal (high-performance) mode | **1.2 MHz** – 3.3 MHz (typ. 3.072 MHz), about 520 µA |

Clock duty cycle must be 45–55 %, with rise and fall times of 13 ns max. Startup takes 20 ms for ±0.5 dB sensitivity accuracy (50 ms for ±0.2 dB) after VDD and CLOCK are applied, and a mode switch takes the same [IFX p8]. Firmware must discard samples for that long after starting the clock.

**Avoid 1.020–1.2 MHz.** Clocks between the two mode ranges are not specified (a 1.024 MHz clock, a common PDM choice, falls in this gap). Pick a value inside one of the two ranges; `firmware/audio/README.md` uses the examples below.

**ADF clock tree** (from the HAL in the pinned STM32CubeU5 v1.9.0; confirm the details in the RM0456 ADF chapter):

- ADF1 kernel clock source: HCLK, PLL1 P, PLL3 Q, the external pin (SAI1_EXTCLK) or **MSIK** (`RCC_ADF1CLKSOURCE_*`, `stm32u5xx_hal_rcc_ex.h`). MSIK can be 48, 24, 16, 12, 4, 2 … MHz (`RCC_MSIKRANGE_*`, `stm32u5xx_hal_rcc.h`). MSIK is the natural choice for running in Stop mode; confirm that in RM0456 and AN5645 or AN5652.
- CCK0 = kernel clock ÷ processing-clock divider (1–128) ÷ output-clock divider (1–16) (`IS_MDF_PROC_CLOCK_DIVIDER`, `IS_MDF_OUTPUT_CLOCK_DIVIDER` in `stm32u5xx_hal_mdf.h`; the ADF uses the MDF HAL driver).
- Output rate = CCK0 ÷ total decimation. The CIC decimation ratio is 2–512 (`IS_MDF_DECIMATION_RATIO`).

**Example settings** for the 16 kHz output rate the classifier expects. These are not decided; they only show which combinations fit the mic's ranges:

| Mic mode | Kernel clock | Proc ÷ | Out ÷ | CCK0 | Decimation | Output |
|---|---|---|---|---|---|---|
| Low-power | MSIK 48 MHz | 5 | 10 | 960 kHz | 60 | 16 kHz |
| Normal | MSIK 48 MHz | 2 | 12 | 2.000 MHz | 125 | 16 kHz |
| Normal | MSIK 48 MHz | 1 | 16 | 3.000 MHz | 187.5: **not an integer, invalid** | — |

Other constraints apply: the ADF's maximum processing-clock frequency, how the decimation splits between the CIC and the following filter stages, and the MSIK accuracy (PLL-mode locking to LSE). These are in the RM0456 ADF chapter and AN5795, which are not yet downloaded. ST's AN5795 has ready-made low-power and high-performance configurations to start from.

## Bring-up checklist

Before wiring:

1. Download DS13737, UM2861 and the MB1549-C05 schematic into `docs/refs/` (see [`../refs/README.md`](../refs/README.md), *Manual download needed*).
2. Clear every **UNVERIFIED** row above against those PDFs: the CN8 3V3/GND pins, CN10-2 = D7 (PF13), CN7-20 = D8 (PF12), the PE10 Morpho pin, SB21/SB23 for LD1, the 3V3 rail capacity, the default MCU VDD, and what JP5 measures. Record the page and table numbers in this file.
3. Check the AF of every pin row by row in the DS13737 alternate-function table and add the table number here.
4. Confirm that the board's solder-bridge defaults (UM2861) leave PA3, PA5–PA7, PE9–PE13, PF12 and PF13 free.

Bring-up, one block at a time:

5. **Board only**, over USB: the ST-LINK enumerates, the VCP opens, LD1–LD3 toggle, and B1 is read.
6. **IDD baseline:** remove JP5, insert an ammeter, and record Run and Stop 2 current with nothing attached.
7. **Mic:** wire VDD/GND/SELECT first, then CLOCK and DATA. Check CCK0 on a scope: frequency inside a mic range, duty cycle 45–55 %. Then check DATA toggles. After the startup time has passed, capture a known 1 kHz tone and check its level.
8. **LoRa module**, with TX power low and a dummy load or antenna **always** attached before transmitting: pulse RESET and wait for BUSY to go low. Read a register over SPI (for example the SX126x `GetStatus` command). Check that DIO1 raises EXTI11.
9. **LoRa TX current:** with the module on a separate or measured supply, step the TX power up to +22 dBm while watching the 3.3 V rail for dips.
10. **Stop 2 wake:** confirm that a DIO1 edge wakes the MCU from Stop 2.
11. Update this document and `firmware/board/nucleo_u575zi_q/README.md` with every result.

## How each row was verified

Checks were run on 2026-11-28. ST's website refused scripted downloads, so the ST PDFs (DS13737, RM0456, UM2861, MB1549 schematic) **were not available**, and no row was checked against them. The ST sources used instead:

| Check | Source | What it confirmed |
|---|---|---|
| Pin → AF number | [OPD] ST's machine-readable CubeMX pin database for **STM32U575ZITxQ** (LQFP144), plus the U5 GPIO modes file | PE9 `ADF1_CCK0` = AF3 (package pin 57); PE10 `ADF1_SDI0` = AF3 (pin 60); PA5/PA6/PA7 `SPI1_SCK/MISO/MOSI` = AF5 (pins 40/41/42); PA9/PA10 `USART1_TX/RX` = AF7 (pins 101/102); PF13 (pin 50), PF12 (pin 47), PC13 (pin 7): plain GPIO, no SPI1/ADF function. This is the database CubeMX uses; it should match the DS13737 AF table, but it was not compared with that PDF |
| AF numeric value | [HAL] `stm32u5xx_hal_gpio_ex.h` | `GPIO_AF3_ADF1` = 3, `GPIO_AF5_SPI1` = 5, `GPIO_AF7_USART1` = 7 |
| LEDs, button, console | [BSP] `stm32u5xx_nucleo.h` (board name "NUCLEO-U575ZI-Q", board ID "MB1549C") | LD1 = PC7, LD2 = PB7, LD3 = PG2; user button = PC13; COM1 = USART1, PA9 TX / PA10 RX, AF7 |
| Connector pins | [EX-TIM] `Examples/TIM/TIM_OCToggle/README.md`, `Examples/TIM/TIM_OCActive/README.md`, `Examples_LL/TIM/TIM_BreakAndDeadtime_Init/README.md` | PE9 = CN10-4, PE11 = CN10-6, PE13 = CN10-10, PE10 = CN10-24 |
| | [EX-TIM-LED] `Examples/TIM/TIM_OCActive/README.md` | LD1 on PC7 = CN12-19 |
| | [EX-SPI] `Examples_MIX/SPI/SPI_FullDuplex_ComPolling_Master/README.md` | PA5 = CN7-10, PA6 = CN7-12, PA7 = CN7-14 |
| | [EX-USART] `Examples_LL/USART/USART_Communication_Rx_IT_Init/README.md` | PA3 = CN9-1 |
| | [EX-PWR] `Examples/PWR/PWR_ModesSelection/README.md` | "remove JP5 jumper and connect an amperemeter to JP5 to measure IDD current" |
| | [EX-IOC] the `.ioc` files of the NUCLEO-U575ZI-Q projects | PC13 `GPXTI13`, label USER_BUTTON; PC7 label LED1 |
| Arduino D/A numbers (independent maps) | [ZEP] Zephyr `boards/st/nucleo_u575zi_q/arduino_r3_connector.dtsi` | A0 = PA3, D3 = PE13, D5 = PE11, D6 = PE9, D7 = PF13, D8 = PF12, D11 = PA7, D12 = PA6, D13 = PA5 |
| | [DUINO] stm32duino `variants/STM32U5xx/U575Z(G-I)TxQ_U585ZITxQ/variant_NUCLEO_U575ZI_Q.h` (© STMicroelectronics) | The same D numbers, plus PE10 = D40; LD1 = PC7 ("SB21 ON/SB23 OFF (default) else PA5"); console on PA9/PA10 |
| Mic electrical | [IFX] Infineon IM69D128SV01 datasheet v1.01, in [`../refs/audio/`](../refs/audio/) | Pinout p11 (Table 7); supply and clock ranges p7 (Table 3); timing and startup p8; L/R channel and decoupling p10 (Table 6) |

## References

| Key | Document / source | Revision / version | Location |
|---|---|---|---|
| IFX | Infineon IM69D128SV01 datasheet | v1.01, 2023-01-18 | [`../refs/audio/infineon-im69d128sv01-datasheet-v1.01.pdf`](../refs/audio/infineon-im69d128sv01-datasheet-v1.01.pdf), pages 7, 8, 10, 11 |
| OPD | STMicroelectronics/STM32_open_pin_data, `mcu/STM32U575ZITxQ.xml` and `mcu/IP/GPIO-STM32U5x_gpio_v1_0_Modes.xml` | commit `45c04599e2e0a788c5ed9b6218dc5a28a36041f7` (2026-11-16) | https://github.com/STMicroelectronics/STM32_open_pin_data |
| HAL | STM32CubeU5 HAL driver: `stm32u5xx_hal_gpio_ex.h`, `stm32u5xx_hal_rcc.h`, `stm32u5xx_hal_rcc_ex.h`, `stm32u5xx_hal_mdf.h` | STM32CubeU5 `v1.9.0` (commit `d88042df24f16799957c24f00c2b234c9e306188`), the pinned checkout | https://github.com/STMicroelectronics/STM32CubeU5 |
| BSP | STMicroelectronics/stm32u5xx-nucleo-bsp, `stm32u5xx_nucleo.h` | commit `ed50f1d2d4940e4efe23104027b8008ce79037f5` | https://github.com/STMicroelectronics/stm32u5xx-nucleo-bsp |
| EX-* | STM32CubeU5 `Projects/NUCLEO-U575ZI-Q/...` example READMEs and `.ioc` files (paths above) | `main` at commit `5f22d95dbfc32112db8d1bb9622a382a046de33d` (2026-11-20) | https://github.com/STMicroelectronics/STM32CubeU5 |
| ZEP | Zephyr RTOS, `boards/st/nucleo_u575zi_q/arduino_r3_connector.dtsi` | `main`, fetched 2026-11-28 | https://github.com/zephyrproject-rtos/zephyr |
| DUINO | stm32duino Arduino_Core_STM32, `variant_NUCLEO_U575ZI_Q.h` | `main`, fetched 2026-11-28 | https://github.com/stm32duino/Arduino_Core_STM32 |
| DS13737 | STM32U575xx datasheet: pinout and AF table | not downloaded | see [`../refs/README.md`](../refs/README.md) |
| RM0456 | STM32U5 reference manual: ADF, RCC, PWR (Stop 2), EXTI chapters | not downloaded | see [`../refs/README.md`](../refs/README.md) |
| UM2861 | STM32U5 Nucleo-144 (MB1549) user manual: power, solder bridges, Zio/Morpho tables, JP5 | not downloaded | see [`../refs/README.md`](../refs/README.md) |
| MB1549-C05 | NUCLEO-U575ZI-Q schematic | not downloaded | see [`../refs/README.md`](../refs/README.md) |
| AN5795 | Sound capture with MDF/ADF | not downloaded | see [`../refs/README.md`](../refs/README.md) |
| SX1261/2 | Semtech SX1261/2 datasheet (TX current, supply range, BUSY/DIO1) | not downloaded | see [`../refs/lora/README.md`](../refs/lora/README.md) |
