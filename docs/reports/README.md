# Test reports

Records of tests run on real hardware or end to end: what was run, on what, what came out, and what it does and doesn't prove. A report is a dated record; it isn't updated afterwards. If a later session changes the conclusion, write a new report and link back.

Reports from the Pico 2 W / BLE prototype (seven, 2026-11-14 and 2026-11-15) are archived in [`../archive/pico-2w/reports/`](../archive/pico-2w/reports/). No reports exist yet for the STM32U575 / LoRa design.

## Where they go

```
docs/reports/<area>/YYYY-MM-DD-<topic>.md
```

- **`<area>`** follows the repo layout: `firmware`, `radio`, `audio`, `model`, `base-station`, `app`, `hardware`, `power`. Create the folder with the first report in it.
- **Date** is the day of the session (UTC is fine; be consistent within a report).
- **`<topic>`** is a few lowercase words with hyphens: `2026-12-05-adf-capture-first-light.md`, `2026-12-10-stop2-listen-current.md`.
- One session per file. Two separate sessions on the same day get two files.

## Rules

- **Raw output in, interpretation separate.** Paste the commands and their real output. Put what you think it means in its own section.
- **Say what it does not show.** Every report has that section, even if it is short.
- **Pin the setup:** board and revision, commit hash (and whether the tree was dirty), toolchain versions, STM32CubeU5 tag, model hash, radio settings, power source and how current was measured.
- **No device-unique or personal data:** leave out full MCU UIDs and serial numbers (the 16-bit Serranet node ID is fine), names of people recorded, and anything from `.env` files.
- **Audio files and large captures stay out of git.** Describe where they are kept and their hash.
- **Measurements carry units and conditions** (supply voltage, clock, temperature if it matters).

## Template

Copy this into a new file:

````markdown
# YYYY-MM-DD: <What was tested, in a few words>

One or two sentences: why this session happened and the headline result.

## Setup

| | |
|---|---|
| Hardware | e.g. NUCLEO-U575ZI-Q (MB1549 rev …), mic module …, LoRa module … |
| Firmware | commit `abc1234` (clean / dirty), preset `nucleo-release` |
| Toolchain | arm-none-eabi-gcc 15.3.x, CMake …, STM32CubeU5 v1.9.0 |
| Model | legacy v0.5 / DS-CNN-32 `<hash>` |
| Radio | region, frequency, SF, BW, CR, TX power (or "not used") |
| Power | supply and how current was measured |
| Host | OS, tool versions (e.g. `uv run …`, `serra-base` version) |

## What was run

Commands, in order, with the real output:

```sh
…
```

## Results

Tables or numbers, with units.

## What it shows

## What it does not show

## Follow-ups

- [ ] …
````
