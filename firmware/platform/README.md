# firmware/platform

**Status: not started.** This is the thin layer between portable code (mesh, classifier, app) and the MCU. Portable code includes only `platform.h`, never a HAL or SDK header, so it builds both for the STM32U575 and on the host for unit tests.

| Folder | Status |
|---|---|
| [`stm32u5/`](stm32u5/README.md) | Not started. The real implementation |
| `host/` | Not started. Fake clock, random numbers and UID for the host tests ([`../tests/README.md`](../tests/README.md)) |

## Planned API: `platform.h` (Markdown only; no code yet)

| Function | Meaning | STM32U575 plan |
|---|---|---|
| `void platform_init(void)` | Clocks, time base, RNG, DWT | `SystemClock_Config()` from the board, then the items below |
| `uint32_t platform_now_ms(void)` | ms since boot; wraps every ~49.7 days. Compare with `(int32_t)(a - b)`, as `tx_queue.c` already does | **LPTIM1 clocked from LSE** (32.768 kHz), so it keeps counting in Stop 2 |
| `uint32_t platform_time_us(void)` | Free-running µs counter, **for measurement only** (inference and feature timing) | **DWT CYCCNT** / (SystemCoreClock / 1 MHz). Stops in Stop 2, so never use it for deadlines |
| `uint32_t platform_rand32(void)` | 32 random bits | **RNG** peripheral (true random) |
| `void platform_uid(uint8_t out[12])` | The 96-bit unique device ID | Read from `UID_BASE` (`0x0BFA0700` in the STM32CubeU5 v1.9.0 device header; check against RM0456) |
| `uint16_t platform_node_id(void)` | 16-bit Serranet node ID | See below |
| `void platform_sleep_until(uint32_t deadline_ms)` | Sleep until the deadline or any wake event | **Stop 2**; LPTIM1 compare, EXTI (radio DIO1, button), or LPDMA/ADF wakes it. Clocks are restored on wake |
| `void platform_console_write(const char *s, size_t n)` / `int platform_console_getc(void)` | Serial console. `getc` returns −1 when nothing is waiting | USART1 on the ST-LINK VCP, receive through an SPSC ring |

### Node ID: XOR fold, never 0xFFFF

The 96-bit UID is read as six little-endian 16-bit halves, which are XORed together. The result is never `MESH_DST_BROADCAST`: if the fold gives `0xFFFF`, use `0xFFFE`. This is the same rule as the legacy `node_id_from_board()` in [`../mesh/mesh.c`](../mesh/mesh.c), which folded the Pico's 64-bit board ID. The new IDs differ from the RP2350 ones, so calibration tables start empty ([`../audio/README.md`](../audio/README.md#calibration-method-kept-from-listenc)). The boot log prints the ID so collisions can be spotted. The plan names the mesh-side helper `mesh_node_id_from_uid()`.

## Legacy Pico SDK call → platform call

| Pico SDK (in kept files) | Replacement |
|---|---|
| `to_ms_since_boot(get_absolute_time())` | `platform_now_ms()` |
| `time_us_32()` | `platform_time_us()` |
| `get_rand_32()` | `platform_rand32()` |
| `pico_get_unique_board_id()` + `PICO_UNIQUE_BOARD_ID_SIZE_BYTES` | `platform_uid()` / `platform_node_id()` |
| `sleep_us()` / `sleep_ms()` busy waits in the tools | Event wait, or `platform_sleep_until()` |
| `stdio_init_all()`, `stdio_usb_connected()`, `stdio_put_string()`, `stdio_flush()`, `getchar_timeout_us()` | `platform_console_*` over the VCP (see the tool notes in [`../README.md`](../README.md#porting-table)) |
| `async_context_*` workers, `cyw43_arch_*` | No equivalent: superloop + `runtime/` events |
