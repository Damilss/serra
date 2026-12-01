# Third-party code

Vendored unmodified. Don't reformat or edit these; update by copying a newer upstream version.

| Folder | What | Source | License |
|---|---|---|---|
| `microfrontend/` | TFLM audio "microfrontend": window, FFT, mel filterbank, noise reduction, PCAN gain control, log scale. The `*_io.c`, `*_main.c` and memmap files are left out | [tensorflow/tensorflow](https://github.com/tensorflow/tensorflow/tree/master/tensorflow/lite/experimental/microfrontend/lib), commit `ff39a90d22a5` | Apache-2.0 (`microfrontend/LICENSE`) |
| `kissfft/` | KISS FFT, the FFT the microfrontend calls. Built with `FIXED_POINT=16` | Copied from [pico-tflmicro](https://github.com/raspberrypi/pico-tflmicro) `src/third_party/kissfft`, commit `dfea53b` | BSD-3-Clause (`kissfft/COPYING`) |

Both are meant to be compiled twice: into the node firmware, and into a host shared library by `model/features.py`, so training and the board compute identical features. Today only the host build exists; the STM32U575 firmware build is planned ([`../../cmake/README.md`](../../cmake/README.md)).

TensorFlow Lite Micro itself (with CMSIS-NN) is not vendored. The Pico build took it from a [pico-tflmicro](https://github.com/raspberrypi/pico-tflmicro) checkout at commit `dfea53b` (Apache-2.0; its bundled third-party code is under its own licenses, mostly Apache-2.0); that build and its install script have been removed. The STM32U575 build plans to reuse that tree in the interim (its two Pico-specific files replaced), then move to a pinned upstream `tensorflow/tflite-micro` `cortex_m_generic` build ([ADR 0004](../../../docs/decisions/0004-firmware-toolchain.md), [`../../cmake/README.md`](../../cmake/README.md#tflm-interim-source-and-follow-up)). Licenses: [`THIRD_PARTY_NOTICES.md`](../../../THIRD_PARTY_NOTICES.md).
