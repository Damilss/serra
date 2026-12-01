# hardware/boards/serranode

The first Serra sensor-node board. Owner: **Power & Boards team**.

Status: **not started**. No Altium project exists yet; `serranode.PrjPcb` will
go in this folder (layout in [`../README.md`](../README.md#layout-one-folder-per-board)).

## Planned contents

| Block | Plan | Status |
|---|---|---|
| MCU | STM32U575 (same family as the NUCLEO-U575ZI-Q bring-up board) | chosen |
| Microphone | Digital PDM MEMS mic on the MCU's ADF1 (Infineon IM69D128S is the candidate) | candidate |
| Radio | LoRa module to the base station on SPI | **module not chosen** |
| Power | Battery, charging/protection and regulation for a Stop 2 duty-cycled node | open |
| Debug | SWD (ST-LINK) header or test pads, UART console | open |
| Mechanical | Outline, mounting holes and mic port agreed with the Electronics Packaging & Casing team | open |

The firmware pin plan (PDM mic on ADF1, LoRa on SPI1, console UART, LEDs) is
defined first on the bring-up board, so the schematic can follow it:
[`firmware/board/nucleo_u575zi_q/README.md`](../../../firmware/board/nucleo_u575zi_q/README.md)
(draft), with connector pins, power notes and the bring-up checklist in
[`docs/hardware/nucleo-u575zi-q-wiring.md`](../../../docs/hardware/nucleo-u575zi-q-wiring.md).

## Libraries

Parts used only by this board go in `libraries/` inside this folder
(`.SchLib`, `.PcbLib`, `.step`). Once a second board uses a part, promote it to
the shared [`hardware/boards/libraries/`](../libraries/README.md). Every vendor
model needs a row in the source/license table there.

## Revisions

| Rev | Date | Release folder | Notes |
|---|---|---|---|
| _none yet_ | | | |

Releases go in `releases/<rev>/` following the
[release outputs](../README.md#release-outputs) list and the
[design-review checklist](../README.md#design-review-checklist).
