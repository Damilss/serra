# firmware/platform/stm32u5

**Status: not started.** This is the STM32U575 side of [`platform.h`](../README.md), plus the device startup files.

## Files taken from STM32CubeU5 (pinned v1.9.0)

Copied into this folder (not built in place) so the build doesn't depend on Cube's `Projects/` tree. Paths are in the STM32CubeU5 checkout:

| Planned file | Source |
|---|---|
| `startup_stm32u575xx.s` | `Drivers/CMSIS/Device/ST/STM32U5xx/Source/Templates/gcc/startup_stm32u575xx.s` |
| `system_stm32u5xx.c` | `Drivers/CMSIS/Device/ST/STM32U5xx/Source/Templates/system_stm32u5xx.c` (the non-TrustZone variant) |
| `STM32U575xx_FLASH.ld` | `Drivers/CMSIS/Device/ST/STM32U5xx/Source/Templates/gcc/linker/STM32U575xx_FLASH.ld`, with a **`.sram4` section** added |

The template linker script already declares `SRAM4 (xrw) : ORIGIN = 0x28000000, LENGTH = 16K`. The plan adds a `NOLOAD` output section `.sram4` there for the ADF/LPDMA audio ring ([`../../audio/README.md`](../../audio/README.md)). The cross-build check confirms the ring lands in `.sram4` and the vectors at `0x08000000`.

Memory, from the CMSIS device header in that checkout (`stm32u575xx.h`): SRAM1 192 KB at `0x20000000`, SRAM2 64 KB, SRAM3 512 KB, SRAM4 16 KB at `0x28000000`, and 2 MB flash on the U575ZI. Check against DS13737 / RM0456.

## Planned files of our own

| File | Role |
|---|---|
| `time.c` | `platform_now_ms()` on LPTIM1 + LSE (runs in Stop 2); `platform_time_us()` on DWT CYCCNT |
| `rng.c` | `platform_rand32()` on the RNG peripheral |
| `uid.c` | `platform_uid()`, `platform_node_id()` (XOR fold, never `0xFFFF`) |
| `power.c` | `platform_sleep_until()`: Stop 2 entry and exit, clock restore |
| `syscalls.c` | newlib stubs: `_write` → console, `_sbrk` (the classifier's feature tables use `malloc` at init), the rest return errors |
| `fault.c` | HardFault / MemManage / BusFault / UsageFault handlers that print the stacked PC and LR on the console |
| `uart_console.c` | USART1 on the ST-LINK VCP, receive through an SPSC ring |
| `adf_pdm.c` / `adf_pdm.h` | ADF1 + LPDMA1 → SRAM4 ring; backs `audio_in.h` |
| `tflm_port.cc` | Replaces the two Pico-specific files of the interim TFLM tree, `tensorflow/lite/micro/micro_time.cpp` and `tensorflow/lite/micro/system_setup.cpp`. It provides the TFLM tick functions and `DebugLog` on our console ([`../../cmake/README.md`](../../cmake/README.md)) |

## Clocks and power (to verify)

- SYSCLK up to 160 MHz from the PLL; the final source and frequency are set in the board's clock config (CubeMX later).
- LSE 32.768 kHz from the Nucleo's crystal, for LPTIM1 (check against UM2861).
- Stop 2 wake sources: LPTIM1, EXTI lines (radio DIO1, user button), ADF1/LPDMA1.
- SysTick stops in Stop 2. Whether the HAL tick stays on SysTick or moves to a timer is open.
