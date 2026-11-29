# firmware/board/nucleo_u575zi_q

**Status: not started.** This is the bring-up board: ST **NUCLEO-U575ZI-Q** (MB1549), an STM32U575ZIT6Q with an on-board ST-LINK V3. The PDM mic and the LoRa module are wired to its Zio headers (CN7–CN10: the Arduino Uno V3 signals plus extra Zio pins such as D40).

## Pin plan: DRAFT

**Every row has been checked against ST's CubeMX pin database, the Nucleo BSP and ST's NUCLEO-U575ZI-Q example READMEs, but not yet against the DS13737 and UM2861 PDFs. Connector pins, verification sources and the rows still UNVERIFIED are in [`docs/hardware/nucleo-u575zi-q-wiring.md`](../../../docs/hardware/nucleo-u575zi-q-wiring.md).** Nothing is wired or tested yet.

| Function | MCU pin | AF / mode | Nucleo header | Notes |
|---|---|---|---|---|
| PDM mic clock (ADF1 CCK0) | PE9 | AF3 | Arduino D6 | |
| PDM mic data (ADF1 SDI0) | PE10 | AF3 | Zio CN10 pin 24 (D40) | Corrected from "Morpho" |
| LoRa SPI1 SCK | PA5 | AF5 | Arduino D13 | |
| LoRa SPI1 MISO | PA6 | AF5 | Arduino D12 | |
| LoRa SPI1 MOSI | PA7 | AF5 | Arduino D11 | |
| LoRa NSS (chip select) | PF13 | GPIO out | Arduino D7 | Software NSS |
| LoRa BUSY | PE13 | GPIO in | Arduino D3 | Polled, no interrupt |
| LoRa DIO1 (IRQ) | PE11 | GPIO in, EXTI11 | Arduino D5 | Wakes the MCU from Stop 2 |
| LoRa RESET | PA3 | GPIO out | Arduino A0 | |
| LoRa ANT_SW | PF12 | GPIO out | Arduino D8 | Optional; depends on the module |
| Console TX / RX (USART1) | PA9 / PA10 | AF7 | ST-LINK VCP (USB) | No wiring needed |
| LD1 (green) | PC7 | GPIO out | on board | |
| LD2 (blue) | PB7 | GPIO out | on board | |
| LD3 (red) | PG2 | GPIO out | on board | |
| User button B1 | PC13 | GPIO in, EXTI13 | on board | |

The LoRa control pins assume an SX126x-class module (BUSY + DIO1). The module isn't chosen yet ([`../../radio/README.md`](../../radio/README.md)).

## Planned files

| File | Role |
|---|---|
| `board_pins.h` | The table above as `#define`s (the one place pins are named) |
| `board.c` | `SystemClock_Config()`, GPIO, LEDs, button |
| `radio_bus.c` | SPI1 + NSS/BUSY/RESET/DIO1 for the radio driver |
| `stm32u5xx_hal_conf.h` | HAL module selection |
| `stm32u5xx_it.c` | IRQ handlers that forward to the drivers or set event flags |
| `stm32u5xx_hal_msp.c` | HAL MSP init (clocks and pins per peripheral) |
| [`cubemx/`](cubemx/README.md) | Slot for a CubeMX `.ioc` |
