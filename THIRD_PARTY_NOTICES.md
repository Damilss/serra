# Third-party notices

Serra is proprietary (see [`LICENSE`](LICENSE), `LicenseRef-Serra-Proprietary`). This file lists the
third-party material that is in the repository, that the repository's code uses, or that is
planned for the STM32U575 firmware. Each item is governed by its own license, not by Serra's
`LICENSE`. Where the two conflict, the third-party license wins for that item (`LICENSE`,
Section 11).

How this list was made (2026-11-28): read from the license files and file headers in the
repository, `app/package-lock.json`, `base-station/uv.lock`, `model/uv.lock`, and the package
metadata installed from those lock files. It is a record kept in good faith, not legal advice, and
it may be incomplete. The license that ships with each component governs. Update this file in the
same change that adds, removes or upgrades a dependency (see
[`docs/legal/LICENSING.md`](docs/legal/LICENSING.md)).

Status words used below:

- **Vendored**: a copy is committed in this repository.
- **Dependency**: installed from a lock file, not committed.
- **Planned**: not used by any build yet; will be needed by the STM32U575 firmware.
- **Reference only**: read for design ideas; no code, weights or data copied.
- **Tool**: used on a developer machine; not part of anything Serra distributes.

## Contents

1. [Firmware: vendored code](#1-firmware-vendored-code)
2. [Firmware: planned dependencies](#2-firmware-planned-dependencies)
3. [Firmware: toolchain runtime](#3-firmware-toolchain-runtime)
4. [App (`app/`): npm packages](#4-app-app-npm-packages)
5. [Base station (`base-station/`): Python packages](#5-base-station-base-station-python-packages)
6. [Model (`model/`): Python packages](#6-model-model-python-packages)
7. [Datasets](#7-datasets)
8. [Reference-only sources](#8-reference-only-sources)
9. [Archived Raspberry Pi material](#9-archived-raspberry-pi-material)
10. [Vendor documents](#10-vendor-documents)
11. [Development tools](#11-development-tools)
12. [License texts](#12-license-texts)

---

## 1. Firmware: vendored code

Both components are copied unmodified into `firmware/classifier/third_party/` (see
[that folder's README](firmware/classifier/third_party/README.md)). Today `model/features.py`
compiles them into a host shared library for training. They will also be compiled into the node
firmware once the STM32U575 build exists (the Pico build that compiled them was removed).

### 1.1 KISS FFT

| | |
|---|---|
| Status | Vendored |
| Version | As bundled in `raspberrypi/pico-tflmicro` at commit `dfea53b`, path `src/third_party/kissfft` |
| Location | `firmware/classifier/third_party/kissfft/` |
| License | `BSD-3-Clause` (text in `firmware/classifier/third_party/kissfft/COPYING`) |
| Copyright | Copyright (c) 2003-2010 Mark Borgerding |
| Obligations | Keep the copyright notice, conditions and disclaimer in the source files. Reproduce them in the documentation or other materials that come with any firmware binary. Do not use the author's or contributors' names to endorse or promote Serra. |

### 1.2 TensorFlow Lite audio microfrontend

| | |
|---|---|
| Status | Vendored |
| Version | `tensorflow/tensorflow` commit `ff39a90d22a5`, path `tensorflow/lite/experimental/microfrontend/lib` (the `*_io.c`, `*_main.c` and memmap files are left out) |
| Location | `firmware/classifier/third_party/microfrontend/` |
| License | `Apache-2.0` (text in `firmware/classifier/third_party/microfrontend/LICENSE`). The same file carries TensorFlow's appendix for code derived from Caffe, under a BSD-2-Clause-style license |
| Copyright | Copyright 2018 The TensorFlow Authors (every vendored file). Caffe appendix: Copyright (c) 2014, The Regents of the University of California, and Copyright (c) 2014, the respective contributors |
| Obligations | Give recipients of the firmware (source or binary) a copy of the Apache-2.0 license. Keep every copyright, patent, trademark and attribution notice in the source files. Mark any file we change with a notice saying it was changed. Include the Caffe notice and disclaimer with binary distributions, as the `LICENSE` file does. Apache-2.0 includes a patent license that ends if we bring a patent claim over the work. |

## 2. Firmware: planned dependencies

None of these is committed. The planned build is described in
[`firmware/cmake/README.md`](firmware/cmake/README.md) and [`firmware/README.md`](firmware/README.md).
When a build starts using one, record the exact version or commit here.

### 2.1 TensorFlow Lite for Microcontrollers (TFLM)

| | |
|---|---|
| Status | Planned |
| Version | Interim: the generated tree in `raspberrypi/pico-tflmicro` at commit `dfea53b` (its two Pico-specific files are replaced). Follow-up: upstream `tensorflow/tflite-micro` pinned to a commit, not chosen yet |
| Location | Outside the repository (a local checkout); compiled into the node firmware |
| License | `Apache-2.0`. The tree also bundles flatbuffers (`Apache-2.0`), gemmlowp (`Apache-2.0`), ruy (`Apache-2.0`) and CMSIS, each with its own license file under `third_party/` |
| Copyright | The TensorFlow Authors; the flatbuffers, gemmlowp and ruy authors (Google LLC and contributors) |
| Obligations | As in 1.2: ship the Apache-2.0 text, and any `NOTICE` file the pinned tree contains, with the firmware; keep notices in source; mark changed files. |

### 2.2 CMSIS-NN

| | |
|---|---|
| Status | Planned |
| Version | As bundled in the TFLM tree chosen in 2.1 |
| Location | Outside the repository; compiled into the node firmware |
| License | `Apache-2.0` |
| Copyright | Copyright Arm Limited and/or its affiliates |
| Obligations | Same as 2.1. |

### 2.3 STM32CubeU5: HAL and LL drivers

| | |
|---|---|
| Status | Planned |
| Version | STM32CubeU5 `v1.9.0` (pinned), `Drivers/STM32U5xx_HAL_Driver` |
| Location | Outside the repository (sparse clone, `STM32CUBEU5_PATH`). Template files such as `stm32u5xx_hal_conf.h`, `stm32u5xx_it.c` and `stm32u5xx_hal_msp.c` may be copied into `firmware/board/` |
| License | `BSD-3-Clause` (the `LICENSE.md` in the driver folder) |
| Copyright | Copyright (c) STMicroelectronics |
| Obligations | Keep ST's copyright and license header in every copied or generated file. Reproduce the notice, conditions and disclaimer in the documentation of any firmware binary. Do not use ST's name to endorse Serra. |

### 2.4 CMSIS (Core and STM32U5 device files)

| | |
|---|---|
| Status | Planned |
| Version | As included in STM32CubeU5 `v1.9.0`: `Drivers/CMSIS/Core` and `Drivers/CMSIS/Device/ST/STM32U5xx` |
| Location | Outside the repository. The planned copies of `startup_stm32u575xx.s`, `system_stm32u5xx.c` and `STM32U575xx_FLASH.ld` go in `firmware/platform/stm32u5/` |
| License | `Apache-2.0`. Check the header of each copied file: keep whatever license it states |
| Copyright | CMSIS Core: Copyright Arm Limited. Device files and templates: Copyright (c) STMicroelectronics |
| Obligations | As in 1.2. Copied files keep their own headers and never get Serra's SPDX header. |

### 2.5 STM32CubeU5 middleware

Not used. ST middleware under the ST Software License Agreement (`SLA0044`) or other terms is
excluded from the sparse clone. If any middleware is ever needed, check the license of each file
before use and add an entry here.

## 3. Firmware: toolchain runtime

| | |
|---|---|
| Component | Arm GNU Toolchain `arm-none-eabi` `15.3` (GCC, binutils, newlib and newlib-nano, libstdc++) |
| Status | Planned (Tool, plus runtime libraries linked into firmware) |
| Location | Installed on developer machines; not in the repository |
| License | The compiler and binutils are `GPL-3.0-or-later`. The parts linked into firmware are covered by exceptions or permissive licenses: libgcc and libstdc++ are `GPL-3.0-or-later WITH GCC-exception-3.1`; newlib and newlib-nano are a collection of BSD-style and similar permissive licenses (see `COPYING.NEWLIB` in the toolchain) |
| Copyright | Free Software Foundation, Inc.; Red Hat, Inc. and the many newlib contributors; Arm Limited |
| Obligations | Compiling with GCC places no license on our code. For each firmware binary that leaves the team, reproduce the newlib notices that apply to the linked parts (the toolchain's `COPYING.NEWLIB` lists them), in the documentation that accompanies the binary. |

## 4. App (`app/`): npm packages

Source: `app/package-lock.json`, 458 packages (all transitive, including platform-specific
optional binaries of which only one installs per machine). Most are build or test tools; the
browser bundle includes only React, Next.js runtime code, Zustand, clsx, tailwind-merge, the
Supabase client and their dependencies. Every package ships its license in
`node_modules/<package>/`.

| License (SPDX) | Count | Notable packages |
|---|---|---|
| `MIT` | 358 | `next` 16.4.6, `react` / `react-dom` 19.3.1, `zustand` 5.1.0, `@supabase/supabase-js` 2.119.0, `clsx` 2.1.1, `tailwind-merge` 3.7.0, `tailwindcss` 4.3.5, `eslint` 10.15.0, `prettier` 3.10.1, `husky` 9.1.7 |
| `Apache-2.0` | 36 | `@playwright/test` / `playwright` 1.65.1, `typescript` 6.0.3, `sharp` 0.35.5 (optional dependency of `next`), `@swc/helpers`, `detect-libc`, `baseline-browser-mapping` |
| `ISC` | 18 | `semver`, `picocolors` |
| `MPL-2.0` | 13 | `lightningcss` 1.33.0 and its 12 platform binaries (CSS build step of Tailwind), `axe-core` 4.14.0 (dev, through the ESLint accessibility rules) |
| `LGPL-3.0-or-later` | 10 | `@img/sharp-libvips-*` 1.3.4: prebuilt libvips binaries for `sharp` |
| `BSD-2-Clause` | 7 | `espree`, `eslint-scope`, `estraverse`, `esutils`, `uri-js` (dev) |
| `BlueOak-1.0.0` | 4 | `minimatch` 10 and 11, `graceful-fs`, `@isaacs/nonrecursive-glob-match` (dev) |
| `Apache-2.0 AND LGPL-3.0-or-later` | 3 | `@img/sharp-win32-*` 0.35.5 |
| `OFL-1.1` | 2 | `@fontsource-variable/instrument-sans` 5.3.0, `@fontsource-variable/jetbrains-mono` 5.3.0 |
| `0BSD` | 2 | `tslib` 2.8.1 |
| `BSD-3-Clause` | 2 | `source-map-js`, `esquery` |
| `Apache-2.0 AND LGPL-3.0-or-later AND MIT` | 1 | `@img/sharp-wasm32` 0.35.5 |
| `CC-BY-4.0` | 1 | `caniuse-lite` 1.0.30001826 (browser-support data read at build time) |
| `CC0-1.0` | 1 | `language-subtag-registry` (dev) |

Packages that carry obligations beyond keeping a notice:

- **Fonts (`OFL-1.1`).** Instrument Sans (Copyright 2022 The Instrument Sans Project Authors) and
  JetBrains Mono (Copyright 2020 The JetBrains Mono Project Authors) are bundled into the
  dashboard build and served to browsers. The font files may be bundled and redistributed with
  Serra, but must not be sold on their own, must keep their copyright and license notice, and
  modified versions must not use the reserved font names. The OFL does not cover documents or
  artwork made with the fonts, such as the outlined wordmarks in `serra_brand/`.
- **libvips binaries (`LGPL-3.0-or-later`).** `sharp` and its libvips binaries install as optional
  dependencies of `next` for image optimization. They are dynamically loaded, never part of the
  browser bundle. If Serra ever distributes them (for example in a container image or an
  installer that includes `node_modules`), include the LGPL-3.0 text and the libvips notices,
  keep them replaceable by the user, and provide or offer the corresponding libvips source.
- **`MPL-2.0` packages.** Used as build and lint tools, not shipped. If an MPL-2.0 file is ever
  modified and distributed, that file's source must be made available under MPL-2.0.
- **`caniuse-lite` (`CC-BY-4.0`).** Data from caniuse.com by Alexis Deveria. Credit it if the data
  itself is redistributed.

To regenerate the table:

```sh
cd app && node -e 'const p=require("./package-lock.json").packages,c={};for(const[k,v]of Object.entries(p))if(k)c[v.license]=(c[v.license]||0)+1;console.log(c)'
```

## 5. Base station (`base-station/`): Python packages

Source: `base-station/uv.lock`. Runtime packages are installed on the Pi 5; dev packages only on
developer machines. Licenses as declared in each package's metadata.

| Package | Version | License (SPDX) | Use |
|---|---|---|---|
| aiohttp | 3.14.5 | `Apache-2.0 AND MIT` (bundles llhttp, MIT) | Runtime: HTTP server |
| aiohappyeyeballs | 2.7.1 | `PSF-2.0` | Runtime |
| aiosignal | 1.4.0 | `Apache-2.0` | Runtime |
| attrs | 26.1.0 | `MIT` | Runtime |
| frozenlist | 1.8.0 | `Apache-2.0` | Runtime |
| idna | 3.20 | `BSD-3-Clause` | Runtime |
| multidict | 7.2.1 | `Apache-2.0` | Runtime |
| propcache | 0.5.4 | `Apache-2.0` | Runtime |
| yarl | 1.25.1 | `Apache-2.0` | Runtime |
| pytest | 9.2.0 | `MIT` | Dev |
| iniconfig | 2.3.1 | `MIT` | Dev |
| pluggy | 1.7.0 | `MIT` | Dev |
| packaging | 26.3 | `Apache-2.0 OR BSD-2-Clause` | Dev |
| pygments | 2.21.0 | `BSD-2-Clause` | Dev |
| colorama | 0.4.6 | `BSD-3-Clause` | Dev (Windows only) |
| ruff | 0.17.5 | `MIT` | Dev |

Obligations: keep the license files that come with each wheel when installing on a device that
leaves the team. `PSF-2.0` requires keeping its copyright notice and license text.

The base-station host runs Raspberry Pi OS (Debian-based) with its own package licenses; Serra
does not distribute that image.

## 6. Model (`model/`): Python packages

Source: `model/uv.lock`. Used only to train and export models on developer machines; none of
these is shipped to a node. TensorFlow's TFLite converter produces `model_data.*`; the generated
model is Serra's (a Model Asset under `LICENSE`).

| Package | Version | License (SPDX) | Notes |
|---|---|---|---|
| tensorflow | 2.20.0 | `Apache-2.0` | Training, int8 quantization, TFLite export |
| keras | 3.15.1 | `Apache-2.0` | |
| tensorboard / tensorboard-data-server | 2.20.0 / 0.7.2 | `Apache-2.0` | |
| absl-py, flatbuffers, google-pasta, grpcio, libclang, ml-dtypes, optree, requests, namex | see lock | `Apache-2.0` | |
| numpy | 2.4.6 | `BSD-3-Clause AND 0BSD AND MIT AND Zlib AND CC0-1.0` | Linux wheels also bundle OpenBLAS (`BSD-3-Clause`) and the GCC runtime |
| scipy | 1.17.1 | `BSD-3-Clause` | Wheels bundle OpenBLAS / LAPACK (`BSD-3-Clause`) and libgfortran, libgcc, libquadmath (`GPL-3.0-or-later WITH GCC-exception-3.1`; libquadmath `LGPL-2.1-or-later`), listed in its `LICENSE.txt` |
| soundfile | 0.14.0 | `BSD-3-Clause` | Its wheels bundle **libsndfile** (`LGPL-2.1-or-later`, text in `_soundfile_data/COPYING`), dynamically loaded |
| h5py | 3.16.0 | `BSD-3-Clause` | Wheels bundle HDF5 (BSD-style HDF5 license) and zlib (`Zlib`) |
| pyserial | 3.5 | `BSD-3-Clause` (declared as "BSD") | Talks to the board tools |
| protobuf | 7.36.2 | `BSD-3-Clause` | |
| gast, markdown, markupsafe, pycparser, werkzeug, idna | see lock | `BSD-3-Clause` | |
| astunparse | 1.6.3 | BSD (declared as "BSD"; contains code derived from CPython) | |
| pygments, wrapt | see lock | `BSD-2-Clause` | |
| pillow | 13.0.0 | `MIT-CMU` | |
| cffi | 2.1.1 | `MIT-0` | |
| certifi | 2026.10.23 | `MPL-2.0` | CA bundle used by `requests` |
| typing-extensions | 4.16.0 | `PSF-2.0` | |
| charset-normalizer, markdown-it-py, mdurl, opt-einsum, rich, setuptools, six, termcolor, urllib3, wheel, ruff | see lock | `MIT` | |
| packaging | 26.3 | `Apache-2.0 OR BSD-2-Clause` | |

Obligations: none while these stay on developer machines. If a packaged training environment is
ever distributed, include every bundled license, and for libsndfile and libquadmath (LGPL) keep
them replaceable and provide or offer their source.

## 7. Datasets

Not committed (`model/data/` is git-ignored except its README and `.gitkeep`); each is downloaded by
`model/fetch_mswc.py` or `model/fetch_sounds.py`. The Licensor grants no rights in these
datasets (`LICENSE`, Section 7.2). Models trained on them carry the attributions below wherever a
model, its evaluation or the firmware that embeds it is published or distributed. Details and the
manifest format: [`model/data/README.md`](model/data/README.md).

| Dataset | Version / record | Used for | License | Attribution |
|---|---|---|---|---|
| Multilingual Spoken Words Corpus (MSWC), English | MLCommons release via the Hugging Face mirror `MLCommons/ml_spoken_words`; six of the 112 English shards | `help`, `other_speech` | `CC-BY-4.0` | Mazumder, M., et al., "Multilingual Spoken Words Corpus", NeurIPS Datasets and Benchmarks, 2021. MLCommons. |
| Nonspeech7k | Zenodo record 6967442 | `scream` (screaming), `background` (breath, cough, crying, laugh, sneeze, yawn) | `CC-BY-4.0` | Rashid, M. M., Li, G., Du, C., "Nonspeech7k dataset: Classification and analysis of human non-speech sound", IET Signal Processing, 2023. |
| DEMAND | Zenodo record 1227121, 16 kHz version, channel 1 | background noise | `CC-BY-4.0` | Thiemann, J., Ito, N., Vincent, E., "DEMAND: a collection of multi-channel recordings of acoustic noise in diverse environments", 2013. |

CC-BY 4.0 obligations: credit the creators as above, link the license
(<https://creativecommons.org/licenses/by/4.0/>), indicate that the audio was changed (resampled,
mixed, cut into one-second windows, converted to features), and do not imply endorsement.

Synthetic whistles (`model/synth.py`) and recordings made by the team are Serra's own data.

## 8. Reference-only sources

Read for architecture and training ideas. No code, weights or data from these is in the
repository; Serra trains its own models. If any code is ever copied, it becomes a vendored
component and needs an entry in section 1 with its notices kept.

| Source | License | Copyright | Note |
|---|---|---|---|
| ARM ML-KWS-for-MCU (DS-CNN keyword spotting) | `Apache-2.0` | Arm Limited | DS-CNN architecture reference |
| MLPerf Tiny, keyword-spotting benchmark (DS-CNN) | `Apache-2.0` | MLCommons and contributors | DS-CNN reference and benchmark setup |
| Qualcomm BC-ResNet | `BSD-3-Clause-Clear` | Qualcomm Innovation Center, Inc. | Challenger architecture only. **The license expressly grants no patent rights**; implementing the architecture from the paper may still need patent review before any commercial release |
| ST model zoo (YAMNet-256 audio classifier) | Check before use | STMicroelectronics; YAMNet by Google | Possible fallback only; not used |

Papers are cited and linked from the docs, not committed.

## 9. Archived Raspberry Pi material

Kept for history from the Pico 2 W prototype. Nothing here is built.

| Item | Location | License | Copyright | Obligations |
|---|---|---|---|---|
| Pico SDK `pico_async_context` files: `async_context.h`, `async_context_poll.c`, `async_context_poll.h` | `docs/archive/pico-2w/refs/pico-sdk-async-context/` | `BSD-3-Clause` (`LICENSE.TXT` in the same folder) | Copyright (c) 2020, 2022 Raspberry Pi (Trading) Ltd. | Keep the headers and `LICENSE.TXT` with the files; do not use the Raspberry Pi name to endorse Serra |
| Raspberry Pi datasheets and guides (section 10) | `docs/archive/pico-2w/refs/RP-*.pdf` | Vendor documents | Raspberry Pi Ltd | See section 10 |
| `flashing_pico.md` | `docs/archive/pico-2w/` | Serra's own document | The Serra Authors | None |

Earlier GPL-3.0 releases of Serra itself (tags v0.1.0 to v0.5.2, and every commit whose `LICENSE`
held the GPL-3.0 text) stay under GPL-3.0; see `LICENSE`, Section 12.

## 10. Vendor documents

Manufacturer documents committed for reference. They are not Serra's and are not covered by
Serra's `LICENSE` (`LICENSE`, Section 8.2); each publisher's terms apply.

| File | Publisher | Terms found in the file |
|---|---|---|
| `docs/archive/pico-2w/refs/RP-008257-DS-3-connecting-to-the-internet-with-pico-w.pdf` | Raspberry Pi Ltd | `CC-BY-ND-4.0` |
| `docs/archive/pico-2w/refs/RP-008276-DS-4-getting-started-with-pico.pdf` | Raspberry Pi Ltd | `CC-BY-ND-4.0` |
| `docs/archive/pico-2w/refs/RP-008304-DS-3-pico-2-w-datasheet.pdf` | Raspberry Pi Ltd | `CC-BY-ND-4.0` |
| `docs/archive/pico-2w/refs/RP-008373-DS-3-rp2350-datasheet.pdf` | Raspberry Pi Ltd | `CC-BY-ND-4.0` |
| `docs/archive/pico-2w/refs/RP-008302-DS-2-pico-2-product-brief.pdf` | Raspberry Pi Ltd | No license stated; publisher's terms |
| `docs/archive/pico-2w/refs/RP-008305-DS-1-pico-2-w-pinout.pdf` | Raspberry Pi Ltd | No license stated; publisher's terms |
| `docs/archive/pico-2w/refs/RP-008306-DS-1-pico-2-w-schematic.pdf` | Raspberry Pi Ltd | No license stated; publisher's terms |

`CC-BY-ND-4.0` allows sharing the unmodified document with attribution; it does not allow
distributing modified versions. Keep these files unmodified.

Vendor documents for the STM32U575 node, kept unmodified in `docs/refs/` as an internal
engineering reference (index, revisions and SHA-256: [`docs/refs/README.md`](docs/refs/README.md)):

| File | Publisher | Terms found in the file |
|---|---|---|
| `docs/refs/stm32cube/um2883-getting-started-with-stm32cubeu5-for-stm32u5-series-stmicroelectronics.pdf` | STMicroelectronics | "© 2024 STMicroelectronics – All rights reserved"; ST's "Important notice" (no license to any IP granted) |
| `docs/refs/audio/infineon-im69d128sv01-datasheet-v1.01.pdf` | Infineon Technologies AG | "© 2023 Infineon Technologies AG. All Rights Reserved."; Infineon's "Important notice" |

The other STMicroelectronics documents planned for `docs/refs/` (datasheet, reference manual,
application notes, board schematic; see the manual download list in `docs/refs/README.md`) and
any LoRa-module documents are covered by ST's and each vendor's website terms of use. Record the document ID, revision, source URL, SHA-256 and terms in
`docs/refs/README.md` when they are added, and link instead of committing any document whose terms
do not allow redistribution.

## 11. Development tools

Used on developer machines only; nothing from them is distributed with Serra.

| Tool | License |
|---|---|
| CMake, Ninja | `BSD-3-Clause`, `Apache-2.0` |
| OpenOCD | `GPL-2.0-or-later` |
| STM32CubeProgrammer, STM32CubeMX | STMicroelectronics proprietary license (accepted in the installer) |
| uv | `Apache-2.0 OR MIT` |
| Node.js | `MIT` (bundles components under their own licenses) |
| Supabase CLI and its local Docker images (PostgreSQL and others) | `MIT`; PostgreSQL License; per image |
| gitleaks | `MIT` |
| Altium Designer, Autodesk Fusion | Commercial licenses held by the team |

## 12. License texts

Full texts are kept next to the vendored code (`firmware/classifier/third_party/*/COPYING`,
`LICENSE`) and inside each installed package. Canonical copies of every SPDX license named here
are at <https://spdx.org/licenses/>.
