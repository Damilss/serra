# hardware/boards/libraries

Shared Altium libraries used by more than one board. Owner: **Power & Boards team**.

Status: **empty**. Parts start board-local (`hardware/boards/<board>/libraries/`)
and move here once a second board uses them.

| Folder | Contents | LFS |
|---|---|---|
| [`symbols/`](symbols/) | Schematic symbol libraries (`.SchLib`) | yes |
| [`footprints/`](footprints/) | PCB footprint libraries (`.PcbLib`) | yes |
| [`3d-models/`](3d-models/) | Component 3D models (`.step`) referenced by footprints | yes |

Integrated libraries (`.IntLib`) are LFS-tracked too, but prefer the source
`.SchLib` / `.PcbLib` pair so changes can be reviewed per part.

## Naming

- Libraries are grouped by function, lowercase with hyphens:
  `serra-mcu.SchLib`, `serra-rf.PcbLib`, `serra-passives.PcbLib`.
- Components are named by manufacturer part number: `STM32U575ZIT6Q`, `IM69D128S`.
- Footprints follow IPC-7351 style names where one exists (`QFN-48_7x7mm_P0.5mm`);
  otherwise the manufacturer package code.
- 3D models are named after the footprint they belong to: `QFN-48_7x7mm_P0.5mm.step`.

## Sources and licenses for vendor models

Vendor symbols, footprints and 3D models come with their own terms. Add a row
here for every file not drawn by the team, before it is committed.

| File | Part / package | Source (URL or vendor tool) | License / terms | Added |
|---|---|---|---|---|
| _none yet_ | | | | |

Rules:

- Prefer models from the part manufacturer. Record the exact download URL.
- Do not commit files whose terms forbid redistribution in a repository.
- Models drawn by the team need a row too, with "drawn in-house" as the source.

## Promoting a part from board-local to shared

1. A second board needs a part that lives in `hardware/boards/<board>/libraries/`.
2. Move the symbol, footprint and 3D model into the shared libraries here, in one commit.
3. Re-point both board projects to the shared library and update their components from it.
4. Add or move the row in the source/license table above.
5. Remove the board-local copy so there is one source for the part.
