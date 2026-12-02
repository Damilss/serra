# Contributing to Serra

Serra is a search-and-rescue sensor network. Battery-powered nodes listen for a distress whistle, a scream or a shouted "help", classify the sound on the device, and flood an alert over a LoRa mesh to a base station: a Raspberry Pi 5 with a LoRa HAT, linked to a laptop over USB, where the app shows the alerts on a map. The [README](README.md) covers the what and the why; [`docs/`](docs/README.md) has the architecture, the decision records and the guides. This file covers the how: getting set up, where things go, code style, and getting changes merged.

---

## Table of contents

1. [Project status](#project-status)
2. [Repository layout](#repository-layout)
3. [Getting set up](#getting-set-up)
4. [Code style](#code-style)
5. [Project ground rules](#project-ground-rules)
6. [Commits](#commits)
7. [Branches and pull requests](#branches-and-pull-requests)
8. [Reporting bugs and proposing ideas](#reporting-bugs-and-proposing-ideas)
9. [License](#license)

---

## Project status

**Scaffold.** Serra is moving from its Pico 2 W / BLE prototype to an STM32U575 node with a PDM mic and LoRa ([`docs/architecture/system-overview.md`](docs/architecture/system-overview.md#what-exists-and-what-is-planned)).

| Part | State |
|---|---|
| `firmware/` | **Doesn't build.** The Pico SDK build was removed. Portable code (`mesh/`, `classifier/`, `tools/`) is kept unchanged and marked "to port"; every other module is a README plan. The planned toolchain is documented but not scripted ([`firmware/README.md`](firmware/README.md)) |
| `model/` | Training pipeline works on the PC. The model in the firmware tree is the **legacy v0.5 model**; the DS-CNN is not trained yet. Recording and board-test tools still speak the Pico workflow |
| `base-station/` | Decoder, dedup, `/events` and `/health` work and are tested with `--source sim`. The LoRa source is planned; the LoRa module is **not chosen** |
| `app/` | Works against the simulator and the mock feed. Unchanged by the migration |
| `hardware/` | Folder structure and conventions only. No board or enclosure yet |

- **Looking for something to do?** The open items in [`firmware/README.md`](firmware/README.md#open-items), [`base-station/README.md`](base-station/README.md#open-items) and [`docs/architecture/radio-lora.md`](docs/architecture/radio-lora.md#to-decide-and-to-verify) list what's open.

---

## Repository layout

| Path | What goes there |
|---|---|
| `firmware/` | STM32U575 node firmware (C, plus C++ for TFLM), split into `app/`, `runtime/`, `platform/`, `board/`, `audio/`, `classifier/`, `mesh/`, `radio/`, `tools/`, `tests/`. [`firmware/README.md`](firmware/README.md) |
| `model/` | Classifier training pipeline (Python, uv). [`model/README.md`](model/README.md) |
| `base-station/` | Pi 5 decoder (Python, uv): sources, decode, dedup, SSE server. The contract `app/` codes against. [`base-station/README.md`](base-station/README.md) |
| `app/` | Laptop app: Next.js dashboard and a local Supabase. [`app/README.md`](app/README.md) |
| `hardware/` | Altium board projects and Fusion enclosure releases (Git LFS). [`hardware/README.md`](hardware/README.md) |
| `docs/` | Architecture, decision records, wiring, model docs, guides, legal. [`docs/README.md`](docs/README.md) |
| `docs/decisions/` | Architecture decision records (ADRs) |
| `docs/refs/` | Vendor documents, indexed in [`docs/refs/README.md`](docs/refs/README.md) with ID, revision, URL, SHA-256 and terms. Prefer a link; commit a PDF only if its terms allow it |
| `docs/reports/` | Dated test reports, `docs/reports/<area>/YYYY-MM-DD-<topic>.md`. Conventions and a template in [`docs/reports/README.md`](docs/reports/README.md) |
| `docs/archive/pico-2w/` | Frozen Pico 2 W / BLE prototype material. Don't edit |
| `scripts/` | Setup helpers: `install-dev-tooling.sh`/`.ps1` (everyone), `install-app-tooling.sh` (app) |
| `serra_brand/` | Brand assets |

Adding a new top-level folder? Update the README's layout in the same PR.

**Don't commit:**
- Audio recordings and datasets (see [Data and recordings](#data-and-recordings)).
- Build output (`firmware/build/`, `*.elf`, `*.bin`, `*.hex`, `*.map`, `model/build/`), virtual environments (`.venv/`) and caches.
- Altium and Fusion junk (`History/`, `__Previews/`, project logs, lock files); `hardware/.gitignore` covers them.
- Supabase keys (the `service_role` key especially), Wi-Fi credentials or any other secret. Keep them in an untracked `.env.local`. `npm run secrets` in `app/` scans the repository with gitleaks.

---

## Getting set up

You only need the toolchain for the part you're working on.

### Everyone

- An editor with [EditorConfig](https://editorconfig.org) support. VS Code suggests the extensions in `.vscode/extensions.json`.
- Git, **Git LFS** and `clang-format`: run `scripts/install-dev-tooling.sh` (macOS, apt-based Linux) or `powershell -ExecutionPolicy Bypass -File scripts\install-dev-tooling.ps1` (Windows). It also runs `git lfs install` and fetches any LFS files your clone is missing. To do it by hand:
- **Git LFS**, installed **before** you clone or add files: `brew install git-lfs && git lfs install` (or your package manager). `.gitattributes` stores hardware binaries in LFS (the rule for the reference PDFs in `docs/refs/` is written but not enabled yet; see [`docs/refs/README.md`](docs/refs/README.md#git-lfs)); without Git LFS they go in as normal blobs.
- `clang-format` if you'll touch C or C++ (`brew install clang-format` or `sudo apt install clang-format`).

### Firmware (STM32U575)

**Planned, not scripted yet, and the firmware doesn't build.** The full list and commands are in [`firmware/README.md`](firmware/README.md#planned-toolchain-and-install); in short:

| Tool | Version |
|---|---|
| Arm GNU Toolchain `arm-none-eabi-gcc` | **15.3** |
| CMake (with presets) and Ninja | CMake ≥ 3.25 |
| STM32CubeU5 (HAL + CMSIS only, sparse clone outside the repo) | **v1.9.0**, pinned |
| STM32CubeProgrammer (`STM32_Programmer_CLI`) | current; manual install from st.com |
| OpenOCD (STM32U5 support) | for debugging with Cortex-Debug |
| TFLM source tree | interim: the pico-tflmicro checkout at `dfea53b` |

- **Board:** NUCLEO-U575ZI-Q. Draft pin plan in [`firmware/board/nucleo_u575zi_q/README.md`](firmware/board/nucleo_u575zi_q/README.md); checked wiring in [`docs/hardware/nucleo-u575zi-q-wiring.md`](docs/hardware/nucleo-u575zi-q-wiring.md).
- **Planned build:** `cmake --preset nucleo-debug && cmake --build --preset nucleo-debug`; host tests with the `host-tests` preset and `ctest`. Outputs go to `firmware/build/<preset>/`.
- **Console:** ST-LINK virtual COM port on USART1, planned at 921600 baud.
- **Editor:** `.clangd` already uses the STM32U575 flags and reads `firmware/build/nucleo-debug/compile_commands.json`.

### Model (training)

- Python and [uv](https://docs.astral.sh/uv/). In `model/`: `uv sync` installs dependencies, `uv run <script>` runs things, `uv add <package>` adds one. Steps in [`model/README.md`](model/README.md).
- Commit both `pyproject.toml` and `uv.lock`.

### Base station

- Python and uv, same workflow as `model/`. In `base-station/`: `uv sync`, then `uv run serra-base --source sim` runs the whole pipeline with simulated nodes; `uv run pytest` and `uv run ruff check` before a PR.
- **Pi 5:** Raspberry Pi OS with uv, set up for USB gadget mode ([Pi setup](base-station/README.md#pi-setup)). The LoRa HAT and its source are planned; until then the Pi service isn't deployable.
- Decoder and app work don't need the Pi or any node: use `--source sim` on the laptop ([`docs/receiving-packets-on-laptop.md`](docs/receiving-packets-on-laptop.md)).

### App (laptop)

- Run `scripts/install-app-tooling.sh` (Node.js from `app/.nvmrc`, `npm ci`, Playwright Chromium, gitleaks, Docker, the pinned Supabase CLI; `SKIP_DOCKER=1` for UI-only work). `npm ci` also points git at the repo-wide hooks folder, `app/.husky` (its pre-commit and pre-push hook scripts are missing on this branch; flagged as an open item).
- In `app/`: `npm run dev`; `npm run check` runs lint, typecheck, format check and the Playwright tests.
- Pull the Supabase images once with internet before working offline.

### Hardware

- Altium Designer for boards, Autodesk Fusion for the enclosure. Conventions, LFS rules and the release flow are in [`hardware/README.md`](hardware/README.md).

---

## Code style

The config files are the source of truth; this is the summary.

**All files** (`.editorconfig`): UTF-8, LF line endings, a final newline, no trailing whitespace (except Markdown).

**C and C++** (`.clang-format`): LLVM style with tabs, shown 4 wide, and a 100-column limit.
- Format only the lines you changed: stage your work, run `git clang-format`, review the result, then stage again. `git clang-format main` covers everything changed on your branch, and `clang-format -i <file>` formats a whole file.
- Keep formatting-only changes in their own `style:` commit, and don't reformat files you aren't otherwise changing.
- Leave third-party and vendored code (`firmware/classifier/third_party/`, STM32CubeU5 files copied into `platform/` or `board/`, radio drivers, TFLM) as it is.
- Naming: `snake_case` for functions and variables, a module prefix on public names (`mesh_`, `audio_in_`, `radio_`, `platform_`, ...), a `_t` suffix on typedefs (`mesh_pkt_t`), and `UPPER_SNAKE` for macros and enum constants.
- Data that lives in flash is `const` all the way down (for example `const void *const` for pointer tables), so the compiler rejects writes that would silently fail on hardware.
- ISRs only set event flags or push into a ring; real work goes in the superloop ([`docs/architecture/firmware.md`](docs/architecture/firmware.md#superloop-and-events)).

**Python:** PEP 8, formatted and linted with [Ruff](https://docs.astral.sh/ruff/) (100 columns; rules in each `pyproject.toml`): `uv run ruff format` and `uv run ruff check`.

**TypeScript and JavaScript (`app/`):** Prettier (`app/.prettierrc.json`: 110 columns, single quotes, trailing commas) and ESLint: `npm run format`, `npm run lint`, `npm run typecheck`.

**Shell** (`scripts/`): tabs, like C. Start scripts with `#!/usr/bin/env bash` and `set -euo pipefail`, and keep them clean under [ShellCheck](https://www.shellcheck.net).

**Markdown:** 2-space indentation for nested lists, one paragraph per line (no hard wrapping). Trailing whitespace is kept in `.md` files on purpose, because two trailing spaces mean a line break.

**File headers:** every first-party source file starts with the SPDX header (see [License](#license)). No personal names or email addresses in file headers.

---

## Project ground rules

These are specific to Serra, and reviewers will check them.

### The packet format is a contract

Nodes (C), the base station (Python) and the app's packet view (TypeScript) have to agree byte for byte. The source of truth is [`firmware/mesh/packet.h`](firmware/mesh/packet.h); the layout is described in [`docs/architecture/packet-format.md`](docs/architecture/packet-format.md). If you change `mesh_pkt_t`, a payload struct, a message type or a pinned constant:
- Update `packet.h`, `base-station/src/serra_base/protocol.py`, `base-station/tests/vectors.json`, `app/src/lib/packets.ts`, `docs/architecture/packet-format.md` and, if stored fields change, the Supabase migration, **in the same PR**.
- The contract tests must pass: `base-station/tests/test_protocol.py` reads `packet.h` and fails if a pinned constant differs, and checks every golden packet in `vectors.json`. The planned firmware `test_packet.c` uses the same vectors.
- Keep wire structs `__attribute__((packed))` with fixed-width types, and keep the `static_assert`s on their sizes.
- Multi-byte fields are little-endian. Decode them with `<` format strings in Python's `struct`.
- The LoRa payload is the raw packet. Every byte costs airtime ([`docs/architecture/radio-lora.md`](docs/architecture/radio-lora.md#airtime-vs-spreading-factor)); justify growth.
- If old and new nodes can no longer understand each other, say so in the PR: every node needs reflashing.
- LoRa radio parameters (band, SF, BW, CR, sync word) are a contract between the nodes and the base-station HAT once chosen; change both together.

### Build on pinned dependencies

- **No new dependencies without a decision.** The firmware base is the STM32CubeU5 HAL and CMSIS, TFLM with CMSIS-NN, and the vendored microfrontend and KISS FFT. Anything else (a LoRa driver, an RTOS, a library) needs an ADR first and a license check.
- **One STM32CubeU5 version for everyone:** v1.9.0. An upgrade is its own PR: bump the pin, rebuild, rerun host tests and the board checks, update the docs.
- **One TFLM tree for everyone:** interim pico-tflmicro `dfea53b`, later a pinned upstream `tensorflow/tflite-micro`. Moving it is its own PR: rebuild `classifier_bench`, rerun `model/board_test.py` against the PC scores, update the docs.
- **One compiler version:** `arm-none-eabi-gcc` 15.3.
- **HAL or CMSIS before hand-typed registers.** When you need register access, use the CMSIS device header's definitions, not raw addresses.
- **Vendored code stays unmodified** in a `third_party/` folder with its license file, and is listed in [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md).

### Mind the power budget

Nodes run on batteries. The design is: listen in Stop 2 with the audio path running autonomously, wake for features and the occasional inference, sleep again ([`docs/architecture/firmware.md`](docs/architecture/firmware.md#power-states)).
- Don't block or busy-wait in the superloop or in an ISR. Do a little work, return, and let the loop sleep.
- Changes to always-on paths (mic and capture, wake trigger, radio receive schedule, relay behavior, tx retries) cost battery life. State the expected impact in your PR, with numbers if you have them: current, duty cycle, wakes per second, inference time, airtime.
- Power claims come from measurements at the battery, written up as a report in `docs/reports/`.

### Record decisions

Decisions live in [`docs/decisions/`](docs/decisions/README.md) as numbered ADRs (Status, Date, Context, Decision, Consequences, Alternatives). If your change adds or reverses a decision (a part, a dependency, a contract, the power design), add an ADR in the same PR. Never edit an accepted ADR's decision; supersede it with a new one.

### Data and recordings

- Recordings and datasets live in `model/data/` on your machine and stay out of git. Every clip used for training is listed in the dataset manifest with its source, license and hash ([`docs/model/weights-and-sources.md`](docs/model/weights-and-sources.md)).
- Only use datasets whose license allows training a model we keep proprietary ([`docs/legal/LICENSING.md`](docs/legal/LICENSING.md#datasets-and-attribution)). The "help" and other-speech clips come from the [Multilingual Spoken Words Corpus](https://mlcommons.org/datasets/multilingual-spoken-words/) (CC-BY 4.0, so credit it).
- **Get consent before recording people**, even as background noise. That includes anyone recorded saying "help" or screaming. Keep consent records outside the repository.
- Record through the same mic and enclosure the nodes use when you can; the mic shapes the signal. Audio from the old INMP441 chain is not a substitute for the new PDM chain.

---

## Commits

We use [Conventional Commits](https://www.conventionalcommits.org): `type(scope): summary`.

- **Types:** `feat`, `fix`, `docs`, `style` (formatting and formatter config, no behavior change), `refactor`, `perf`, `test`, `build`, `ci`, `chore`.
- **Scopes** (optional) follow the layout:
  - firmware: `app` is taken by the laptop app, so firmware modules use their folder names: `runtime`, `platform`, `board`, `audio`, `classifier`, `mesh`, `radio`, and `firmware` for changes across several of them;
  - `model`, `base-station`, `app` (the laptop app), `hardware`, `scripts`, `legal`, `docs`.
- **Summary:** imperative, lowercase, no trailing period, under 72 characters.
- **Body:** explain why, especially for protocol, radio and power changes.
- One logical change per commit.
- Pairing? Credit your partner with a `Co-authored-by: Name <email>` trailer.

```
feat(radio): add airtime calculation for the chosen lora settings
fix(audio): restart lpdma1 after an adf overrun
docs(hardware): check nucleo pin table against um2861
build(platform): copy stm32u575 linker script with a .sram4 section
feat(app): show snr next to rssi in the packet view
```

---

## Branches and pull requests

`main` should always pass every test and check that exists for each part.

1. Branch from `main` with a short name, `<type>/<topic>`: for example `feat/lora-airtime` or `fix/adf-overrun`.
2. Keep the PR small and focused on one thing.
3. Give the PR a Conventional Commits title. PRs are squash-merged, so the title becomes the commit on `main`.
4. Describe what changed and why, and fill in the checklist below.
5. A teammate approves, then the author squash-merges.
6. **AI-generated code must be reviewed and approved by a human before it is merged.** AI tools are fine to use, but a human team member must read and approve every AI-written change in the PR, and the author must say in the description which parts an AI tool wrote. The author and the approver are both responsible for it as if they wrote it ([`LICENSE`](LICENSE) Section 3.5).

Copy this into your PR description:

```markdown
- [ ] Formatted (`git clang-format` / `uv run ruff format` / `npm run format`)
- [ ] Firmware: builds with the `nucleo-release` preset (arm-none-eabi-gcc 15.3, STM32CubeU5 v1.9.0) with no new warnings, and `host-tests` pass
- [ ] Base station: `uv run pytest` and `uv run ruff check` pass
- [ ] App: `npm run check` passes
- [ ] Tested on hardware where it matters: board, mic, radio module and settings, classes exercised (whistle / scream / help); report in `docs/reports/`
- [ ] Packet format changed? `packet.h`, `protocol.py`, `vectors.json`, `packets.ts` and `packet-format.md` updated together
- [ ] Decision added or changed? ADR in `docs/decisions/`
- [ ] New third-party code, data or design? License checked, `THIRD_PARTY_NOTICES.md` updated
- [ ] New source files carry the SPDX header
- [ ] AI-generated code? Marked in the description, and every line read and approved by a human
- [ ] Numbers where relevant (current, wakes/s, inference time, airtime, hop count, latency, screenshots)
```

Leave out the checklist lines that don't apply to your change.

---

## Reporting bugs and proposing ideas

Open an [issue](https://github.com/Damilss/serra/issues).

**Bugs:** include what you expected and what happened; the hardware (board and revision, mic, LoRa module, power source); the build (commit, preset, `arm-none-eabi-gcc --version`, STM32CubeU5 tag, model version); for the base station or app, the `serra-base` version and source; steps to reproduce; and console output or logs. Leave out device serial numbers and full MCU UIDs.

**Ideas:** check the open items listed under [Project status](#project-status) first; it may already be there. Ideas that change a part, a dependency or a contract become an ADR.

---

## License

Serra is proprietary: **Serra Proprietary Source License, Version 1.0** ([`LICENSE`](LICENSE)), all rights reserved, view only for authorized persons. The licensor is The Serra Authors ([`AUTHORS.md`](AUTHORS.md)). Releases before v0.5.3a keep their GPL-3.0 terms. How the license works, in plain language: [`docs/legal/LICENSING.md`](docs/legal/LICENSING.md).

- **Contributor agreement.** Every contributor signs the [Contributor Copyright Assignment and License Agreement](docs/legal/CONTRIBUTOR-AGREEMENT.md) before their first contribution. It assigns contributions to The Serra Authors.
- **SPDX header.** Every first-party source file starts with these two lines in its comment syntax (after a shebang or a `'use client';` directive):

  ```
  SPDX-License-Identifier: LicenseRef-Serra-Proprietary
  Copyright (c) 2026 The Serra Authors. All rights reserved.
  ```

  Templates per language, and the files that must not get it (third-party code, generated data, JSON, Markdown), are in [`docs/legal/LICENSING.md`](docs/legal/LICENSING.md#spdx-identifier-and-file-headers).
- **Third-party material.** Only bring in code, models, datasets or hardware libraries whose license allows it ([rules](docs/legal/LICENSING.md#adding-third-party-code-data-or-designs)). GPL and other copyleft code can't go into anything that ships. Keep vendored code unmodified with its license file, and add it to [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md) in the same PR.
