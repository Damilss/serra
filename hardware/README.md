# hardware

Physical design sources for Serra: the circuit boards and the enclosure.

| Folder | Tool | What lives here | Owner |
|---|---|---|---|
| [`boards/`](boards/README.md) | Altium Designer | One editable Altium project per board, shared libraries, release outputs | Power & Boards team |
| [`enclosure/`](enclosure/README.md) | Autodesk Fusion | Milestone snapshots of the enclosure (STEP + editable archive); the live design stays in Fusion | Electronics Packaging & Casing team |

Status: **not started**. The first board is [`boards/serranode/`](boards/serranode/README.md)
(STM32U575 sensor node). Until it exists, firmware bring-up happens on a
NUCLEO-U575ZI-Q; the draft pin plan is in
[`firmware/board/nucleo_u575zi_q/README.md`](../firmware/board/nucleo_u575zi_q/README.md),
and the checked wiring (connector pins, power, bring-up checklist) is in
[`docs/hardware/nucleo-u575zi-q-wiring.md`](../docs/hardware/nucleo-u575zi-q-wiring.md).

## Git LFS is required

Altium documents, libraries, STEP models, Fusion archives and release zips are
binary. They are stored with [Git LFS](https://git-lfs.com/); the patterns are
in the root [`.gitattributes`](../.gitattributes). Install LFS **before** you
`git add` anything here, or the files go in as normal Git blobs and bloat the
history for everyone:

```sh
brew install git-lfs   # or your platform's package manager
git lfs install        # once per machine
```

Check that a file is tracked by LFS before committing it:

```sh
git check-attr filter -- hardware/boards/serranode/serranode.PcbDoc   # -> filter: lfs
git lfs status
```

LFS-tracked under `hardware/`: `*.SchDoc`, `*.PcbDoc`, `*.SchLib`, `*.PcbLib`,
`*.IntLib`, `*.step`, `*.stp`, `*.STEP`, `*.f3d`, `*.f3z`, `*.zip`.
Text, not LFS: `*.PrjPcb`, `*.OutJob` (small INI-style files that diff well),
plus Markdown and any PDF.

Altium's local noise (history, previews, project logs, lock files) is ignored by
[`hardware/.gitignore`](.gitignore).

## Release flow

Day-to-day work is committed as it happens. A **release** is a frozen, reviewed
snapshot that someone can fabricate or print from.

1. **Freeze.** Agree the revision (boards: `revA`, `revB`, ...; enclosure: a
   milestone name such as `proto1`).
2. **Review.** Boards: run the design-review checklist in
   [`boards/README.md`](boards/README.md#design-review-checklist). Enclosure:
   check fit against the current board STEP.
3. **Export.** Boards: run the project OutJob and copy its outputs to
   `boards/<board>/releases/<rev>/`. Enclosure: export STEP and an editable
   `.f3d`/`.f3z` archive to `enclosure/releases/<milestone>/` and record the
   Fusion versions in the [milestone table](enclosure/README.md#milestones).
4. **Commit.** One commit per release containing only the release folder and the
   README/table update, so the release is easy to find in history.
5. **Tag** (optional). `hw/<board>/<rev>` or `hw/enclosure/<milestone>`.

Released folders are never edited afterwards. A fix is a new revision.

## Naming

- Folders and file stems are lowercase with hyphens: `serranode`, `serranode-power.SchDoc`.
- A board's Altium project is named after its folder: `boards/serranode/serranode.PrjPcb`.
- Board revisions: `revA`, `revB`, ... Enclosure milestones: `proto1`, `proto2`, ..., then `v1`, ...
- Release files carry the name and revision: `serranode-revA-gerbers.zip`, `serranode-enclosure-proto1.step`.

## Owners

| Area | Team |
|---|---|
| `boards/` (schematics, layout, libraries, power and battery design) | Power & Boards team |
| `enclosure/` (casing, mounting, acoustic port, weatherproofing) | Electronics Packaging & Casing team |

Changes that cross the boundary (board outline, mounting holes, connector and
microphone-port positions) need sign-off from both teams.
