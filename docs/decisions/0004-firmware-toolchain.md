# 0004. Firmware toolchain: CMake + STM32CubeU5 HAL

- **Status:** Accepted
- **Date:** 2026-11-28

## Context

The Pico firmware built with the Pico SDK's CMake functions. Moving to the STM32U575 ([ADR 0001](0001-mcu-stm32u575.md)) needs a new build: a cross-compiler, the device startup and linker files, the HAL and CMSIS, TFLM + CMSIS-NN, and host builds for unit tests. ST's usual routes are STM32CubeIDE (Eclipse) projects or CubeMX-generated projects; neither is installed on every team machine, and generated projects are hard to review and to reproduce.

## Decision

- **Build:** CMake (≥ 3.25, presets) + Ninja + **Arm GNU Toolchain `arm-none-eabi-gcc` 15.3**.
- **HAL and CMSIS** come from a **pinned STM32CubeU5 checkout at v1.9.0** outside the repo (sparse clone: HAL driver and CMSIS device submodules only). Startup, `system_stm32u5xx.c` and the linker script are copied from it into `firmware/platform/stm32u5/` (the linker script gains a `.sram4` section).
- **Presets:** `nucleo-debug`, `nucleo-release`, `host-tests` (host compiler with ASan + UBSan). Builds go to `firmware/build/<preset>/` (git-ignored).
- **TFLM:** interim build from the existing pico-tflmicro tree at `dfea53b` (valid for the M33) with its two Pico-specific files replaced, so scores stay bit-exact with the Pico. A follow-up pins upstream `tensorflow/tflite-micro` and generates a `cortex_m_generic` tree.
- **CubeMX:** a slot for an `.ioc` file in `firmware/board/nucleo_u575zi_q/cubemx/`, for pin and clock planning. CMake stays the build; generated code is reviewed and copied in, not built in place.
- **Flash and debug:** STM32CubeProgrammer (`STM32_Programmer_CLI`) over the ST-LINK; OpenOCD for debugging and as a second flasher (VS Code Cortex-Debug).
- **Editor:** `.clangd` uses the STM32U575 flags and `firmware/build/nucleo-debug/compile_commands.json`.

Install steps: [`firmware/README.md`](../../firmware/README.md#planned-toolchain-and-install).

## Consequences

- Builds are plain CMake, reviewable as text, and reproducible from three pins: the compiler version, the STM32CubeU5 tag and the TFLM tree.
- Upgrading any pin is its own PR: bump it, rebuild, rerun host tests and the board checks, update the docs.
- STM32CubeProgrammer needs a manual install (st.com account); it can't be scripted.
- STM32CubeU5 middleware under ST's SLA0044 is not used; the HAL and CMSIS are BSD-3-Clause / Apache-2.0 ([`THIRD_PARTY_NOTICES.md`](../../THIRD_PARTY_NOTICES.md)).
- A tooling install script for these steps is a follow-up; until then the steps are manual.
- **Status today:** none of this exists yet. `firmware/cmake/` and the presets are README plans; the firmware doesn't build.

## Alternatives considered

| Option | Why not |
|---|---|
| STM32CubeIDE projects | IDE-bound, Eclipse project files are hard to review, and not everyone uses it |
| CubeMX-generated CMake project as the build | Regeneration rewrites files; the generated tree mixes our code with tool output |
| Vendoring STM32CubeU5 into the repo | Large, and the HAL is easier to pin and audit as an external checkout |
| Zephyr / an RTOS SDK | Brings its own build, scheduler and drivers; see [ADR 0005](0005-bare-metal.md) |
| PlatformIO | Another layer over the same toolchain, with less control over pins and versions |
