# firmware/cmake

**Status: not started.** No CMake files exist yet. The Pico SDK build (`firmware/CMakeLists.txt`, `pico_sdk_import.cmake`, `classifier/classifier.cmake`, `tools/*/CMakeLists.txt`) was removed in v0.5.3a.

Planned build: **CMake + Ninja + arm-none-eabi-gcc 15.3**, with HAL and CMSIS from a pinned **STM32CubeU5 v1.9.0** checkout.

## Planned files

| File | Role |
|---|---|
| `arm-none-eabi-gcc.cmake` | Toolchain file: `CMAKE_SYSTEM_NAME Generic`, `CMAKE_SYSTEM_PROCESSOR cortex-m33`, `-mcpu=cortex-m33 -mthumb -mfpu=fpv5-sp-d16 -mfloat-abi=hard`, `--specs=nano.specs`, `-ffunction-sections -fdata-sections`, `-Wl,--gc-sections`, `CMAKE_TRY_COMPILE_TARGET_TYPE STATIC_LIBRARY` |
| `stm32cubeu5.cmake` | Finds the Cube checkout (`STM32CUBEU5_PATH`, default `~/stm32/STM32CubeU5`), checks its tag, and defines `stm32u5_hal` + `stm32u5_cmsis` libraries with `STM32U575xx` and `USE_HAL_DRIVER` |
| `tflm.cmake` | TFLM + CMSIS-NN as a static library (see below) |
| `image.cmake` | `elf → .bin/.hex`, a map file, an `arm-none-eabi-size` memory report, and flash targets (STM32CubeProgrammer CLI or OpenOCD) |
| `cubemx.cmake` | Optional: pull in generated CubeMX sources ([`../board/nucleo_u575zi_q/cubemx/README.md`](../board/nucleo_u575zi_q/cubemx/README.md)) |
| `../CMakePresets.json` | Presets **`nucleo-debug`**, **`nucleo-release`** (cross) and **`host-tests`** (host compiler, ASan/UBSan). Build dirs `firmware/build/<preset>`; `.clangd` reads `firmware/build/nucleo-debug/compile_commands.json` |

## TFLM: interim source and follow-up

- **Interim:** build from the existing `~/pico/pico-tflmicro` checkout at commit **`dfea53b`**. It's a generated TFLM tree with CMSIS-NN that works for any Cortex-M33. Only two of its files include Pico SDK headers: `src/tensorflow/lite/micro/micro_time.cpp` and `src/tensorflow/lite/micro/system_setup.cpp`. Exclude those two and provide them from `platform/stm32u5/tflm_port.cc`. Everything else stays the same, so classifier scores can be checked bit for bit against the Pico numbers (`model/board_test.py`).
- **Follow-up:** pin upstream `tensorflow/tflite-micro` at a fixed commit and generate a `cortex_m_generic` tree with CMSIS-NN, then drop the pico-tflmicro dependency.

What the removed `classifier.cmake` did, which `tflm.cmake` and the classifier target must keep:

- Glob `src/tensorflow/**/*.{c,cc,cpp}` and `src/third_party/cmsis_nn/Source/**/*.c`, excluding `*_test.cpp`. Include dirs: `src`, `third_party/{ruy,gemmlowp,flatbuffers/include,cmsis/CMSIS/Core/Include,cmsis_nn/Include}`.
- Defines `TF_LITE_STATIC_MEMORY=1`, `TF_LITE_DISABLE_X86_NEON=1`, `CMSIS_NN=1`, `ARDUINO=1` (selects pico-tflmicro's microcontroller code paths). Compile TFLM itself with `-w`.
- **GCC 15 workaround:** C++ files get `-include cstdint`, because with `ARDUINO` set flatbuffers skips `<cstdint>` and newer GCCs no longer pull it in. Also `-fno-rtti -fno-exceptions -fno-threadsafe-statics`.
- Classifier library: `classifier/classifier.cc`, `features.c`, `model_data.cc`, the vendored microfrontend (`third_party/microfrontend/.../lib/*.c, *.cc`) and KISS FFT (`kiss_fft.c`, `tools/kiss_fftr.c`) **built as C++** (its headers have no `extern "C"`, and `model/features.py` does the same on the PC). Define `FIXED_POINT=16`. The vendored microfrontend include dir comes **before** TFLM's so its headers win. `firmware/` is on the include path because `classifier.h` includes `mesh/packet.h`.
