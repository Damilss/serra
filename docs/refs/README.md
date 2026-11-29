# docs/refs: vendor reference documents

These are the vendor PDFs Serra's firmware and hardware work is checked against. The target is an **STM32U575** node (bring-up on a **NUCLEO-U575ZI-Q**, board MB1549), an **Infineon IM69D128S** PDM microphone on ADF1, and a **LoRa** radio. The LoRa module isn't chosen yet. The old Raspberry Pi Pico 2 W / RP2350 references are in [`../archive/pico-2w/refs/`](../archive/pico-2w/refs/).

Each folder has a table. Every row has the document ID, title, revision, source URL, SHA-256 and size of the file in this repo. A **Manual download needed** table lists the documents that are not in the repo yet.

## Terms

- Every document here is © its vendor (STMicroelectronics, Infineon Technologies). We keep unmodified copies as an **internal engineering reference** so that a pin or register claim in this repo can be traced to the exact revision it was checked against.
- They are not Serra's work and are not covered by Serra's license. Don't redistribute them outside the project. The vendor's own site is always the authoritative, current source.
- The repository is going private. Until then, don't add any document whose vendor terms forbid copies of this kind.

## Git LFS

Reference PDFs are stored with Git LFS by the rule `docs/refs/**/*.pdf filter=lfs diff=lfs merge=lfs -text` in the root [`.gitattributes`](../../.gitattributes). The old Pico PDFs moved to [`../archive/pico-2w/refs/`](../archive/pico-2w/refs/) and stay normal blobs. Install Git LFS (`brew install git-lfs && git lfs install`) before you `git add` anything here, otherwise the PDFs go in as normal blobs.

## stm32u575/: STM32U575 MCU

No files yet. Every download failed (see [Manual download needed](#manual-download-needed)).

| Doc ID | Title | Revision / date | Source URL | SHA-256 | Size |
|---|---|---|---|---|---|
| | | | | | |

## nucleo-u575zi-q/: NUCLEO-U575ZI-Q (MB1549) bring-up board

No files yet. Every download failed (see [Manual download needed](#manual-download-needed)).

| Doc ID | Title | Revision / date | Source URL | SHA-256 | Size |
|---|---|---|---|---|---|
| | | | | | |

## stm32cube/: STM32Cube tools and firmware package

| Doc ID | Title | Revision / date | Source URL | SHA-256 | Size |
|---|---|---|---|---|---|
| UM2883 | Getting started with STM32CubeU5 for STM32U5 series (user manual) | Rev 4, 2024-01 (PDF metadata `/Revision 4`, footer "UM2883 - Rev 4", modified 2024-01-16) | Copied from the pinned STM32CubeU5 checkout, tag `v1.9.0` (commit `d88042df24f16799957c24f00c2b234c9e306188`), file `Documentations/um2883-getting-started-with-stm32cubeu5-for-stm32u5-series-stmicroelectronics.pdf`; upstream https://github.com/STMicroelectronics/STM32CubeU5/tree/v1.9.0/Documentations | `5b3974bf5a7c0dea5566435268371f3954b8139ac8ead6aec435bc22bb0a72fe` | 1,585,721 B (1.5 MiB), 30 pages |

File: [`stm32cube/um2883-getting-started-with-stm32cubeu5-for-stm32u5-series-stmicroelectronics.pdf`](stm32cube/um2883-getting-started-with-stm32cubeu5-for-stm32u5-series-stmicroelectronics.pdf)

## audio/: microphone

| Doc ID | Title | Revision / date | Source URL | SHA-256 | Size |
|---|---|---|---|---|---|
| IM69D128SV01 datasheet (doc reference IFX-jrg1646838873) | IM69D128SV01: ultra-low power digital PDM XENSIV MEMS microphone | v1.01, 2023-01-18 ("Edition 2023-01-18"; revision history p. 18) | https://www.infineon.com/dgdl/Infineon-IM69D128S-DataSheet-v01_00-EN.pdf?fileId=8ac78c8c7e7124d1017f01a3fe8146dc (the URL says v01_00, but the file served is v1.01) | `859eb686500d9bd0a5921e26369509bfe09181d5eaa8bf12ff2b92115d3e456c` | 1,377,630 B (1.3 MiB), 19 pages |

File: [`audio/infineon-im69d128sv01-datasheet-v1.01.pdf`](audio/infineon-im69d128sv01-datasheet-v1.01.pdf)

## lora/: radio (not chosen)

No PDFs until a module is chosen. [`lora/README.md`](lora/README.md) lists the candidates and the documents to fetch.

## toolchain/

Text references for the build toolchain (for example the GNU `ld` manual). That folder is maintained with the build system, not from this index.

## Manual download needed

`www.st.com` and `www.st.com.cn` dropped every scripted request on 2026-11-28, for the PDFs and the HTML product pages alike (HTTP/2 `INTERNAL_ERROR`, then an empty reply over HTTP/1.1). These look like bot checks. Download the files below in a browser, save them under the file name given, then add a row to the folder table above (see [How to update](#how-to-update)). The document numbers, and every URL not marked *(pattern, unconfirmed)*, were confirmed against st.com search results on the same day. The revisions in the last column are what those results showed, **not** read from a file, so record the revision printed on the copy you download.

| Folder | Doc ID | Title | URL | Save as | Revision seen in search (unconfirmed) |
|---|---|---|---|---|---|
| `stm32u575/` | DS13737 | STM32U575xx datasheet (pinout, alternate-function table, electrical characteristics) | https://www.st.com/resource/en/datasheet/stm32u575zi.pdf | `ds13737-stm32u575xx-datasheet.pdf` | Rev 10, 2024-07 |
| `stm32u575/` | RM0456 | STM32U5 series reference manual | https://www.st.com/resource/en/reference_manual/rm0456-stm32u5-series-armbased-32bit-mcus-stmicroelectronics.pdf *(pattern, unconfirmed; fallback: the Documentation tab of the STM32U575ZI product page)* | `rm0456-stm32u5-reference-manual.pdf` | |
| `stm32u575/` | PM0264 | STM32 Cortex-M33 MCUs programming manual (number confirmed) | https://www.st.com/resource/en/programming_manual/pm0264-stm32-cortexm33-mcus-programming-manual-stmicroelectronics.pdf | `pm0264-stm32-cortex-m33-programming-manual.pdf` | Rev 8, 2026-03 |
| `stm32u575/` | ES0499 | STM32U575xx and STM32U585xx device errata | https://www.st.com/resource/en/errata_sheet/es0499-stm32u575xx-and-stm32u585xx-device-errata-stmicroelectronics.pdf | `es0499-stm32u575-u585-errata.pdf` | Rev 12, 2026-06 |
| `stm32u575/` | AN5373 | Getting started with STM32U5 MCU hardware development | https://www.st.com/resource/en/application_note/an5373-getting-started-with-stm32u575585-mcu-hardware-development-stmicroelectronics.pdf | `an5373-stm32u5-hardware-development.pdf` | Rev 7 |
| `stm32u575/` | AN5652 | How to optimize power consumption on STM32U5 MCUs | https://www.st.com/resource/en/application_note/an5652-how-to-optimize-power-consumption-on-stm32u5-mcus-stmicroelectronics.pdf | `an5652-stm32u5-power-optimization.pdf` | Rev 3, 2023-06 |
| `stm32u575/` | AN5645 | STM32U5 series power optimization using LPBAM | https://www.st.com/resource/en/application_note/an5645-stm32u5-series-power-optimization-using-lpbam-stmicroelectronics.pdf | `an5645-stm32u5-lpbam.pdf` | Rev 1, 2021-12 |
| `stm32u575/` | AN5795 | How to use the multifunction digital filter (MDF) to capture sound on STM32 MCUs (also covers the ADF) | https://www.st.com/resource/en/application_note/an5795-how-to-use-multifunction-digital-filter-mdf-to-capture-sound-on-stm32-mcus-stmicroelectronics.pdf | `an5795-mdf-adf-sound-capture.pdf` | Rev 3, 2026-06 |
| `nucleo-u575zi-q/` | UM2861 | STM32U5 Nucleo-144 board (MB1549) user manual | https://www.st.com/resource/en/user_manual/um2861-stm32u5-nucleo144-board-mb1549-stmicroelectronics.pdf | `um2861-stm32u5-nucleo144-mb1549.pdf` | |
| `nucleo-u575zi-q/` | MB1549-U575ZIQ-C05 | NUCLEO144_Q (int-SMPS) schematic, board revision C-05 | https://www.st.com/resource/en/schematic_pack/mb1549-u575ziq-c05-schematic.pdf | `mb1549-u575ziq-c05-schematic.pdf` | C-05, 2023-07-12 |
| `nucleo-u575zi-q/` | DB3171 | STM32 Nucleo-144 boards data brief (covers NUCLEO-U575ZI-Q) | https://www.st.com/resource/en/data_brief/NUCLEO-U575ZI-Q.pdf | `db3171-nucleo-144-data-brief.pdf` | Rev 20 or 21 (results disagree) |
| `stm32cube/` | UM2237 | STM32CubeProgrammer software description | https://www.st.com/resource/en/user_manual/dm00403500.pdf | `um2237-stm32cubeprogrammer.pdf` | Rev 31, 2026-06 |
| `stm32cube/` | UM1718 | STM32CubeMX for STM32 configuration and initialization C code generation | https://www.st.com/resource/en/user_manual/um1718-stm32cubemx-for-stm32-configuration-and-initialization-c-code-generation-stmicroelectronics.pdf *(pattern, unconfirmed; fallback: the Documentation tab of https://www.st.com/en/development-tools/stm32cubemx.html)* | `um1718-stm32cubemx.pdf` | Rev 51, 2026-05. ST says the PDF covers CubeMX up to v6.17.0; later versions are documented online |

Product pages, which also have the Documentation tabs: https://www.st.com/en/microcontrollers-microprocessors/stm32u575zi.html and https://www.st.com/en/evaluation-tools/nucleo-u575zi-q.html

## How to update

1. Download from the vendor's own site, never from a third-party mirror. Keep the vendor's PDF unmodified.
2. Check it is a real PDF: `head -c 5 file.pdf` prints `%PDF-`, and the size is plausible. An HTML error page saved as `.pdf` is a few kB.
3. Read the document ID and revision off the PDF itself: the footer ("DS13737 Rev 10"), the revision-history table, or the metadata (`uv run --with pypdf python -c "from pypdf import PdfReader as R; import sys; print(R(sys.argv[1]).metadata)" file.pdf`).
4. Hash it: `shasum -a 256 file.pdf`. Size: `wc -c < file.pdf`.
5. Put it in the right folder with a lower-case name that starts with the document ID. When you replace a revision, delete the old file and update its row; Git history keeps the old one.
6. If a pin, register or figure in another doc (for example [`../hardware/nucleo-u575zi-q-wiring.md`](../hardware/nucleo-u575zi-q-wiring.md)) was checked against the old revision, re-check it and update the reference there.
7. To check the whole table: `cd docs/refs && shasum -a 256 */*.pdf`, then compare the output with the SHA-256 column.
