# hardware/boards

Altium Designer projects for Serra's circuit boards. Owner: **Power & Boards team**.

| Board | Folder | Status |
|---|---|---|
| Sensor node (STM32U575, PDM mic, LoRa) | [`serranode/`](serranode/README.md) | not started |

Shared symbols, footprints and 3D models: [`libraries/`](libraries/README.md).

## Layout: one folder per board

```
hardware/boards/<board>/
├── README.md               what the board is, current revision, open issues
├── <board>.PrjPcb          Altium project (text, not LFS)
├── <board>.OutJob          output job: Gerbers/ODB++, drill, BOM, P&P, PDF, STEP (text, not LFS)
├── <board>-<sheet>.SchDoc  schematic sheets (LFS)
├── <board>.PcbDoc          layout (LFS)
├── libraries/              board-local .SchLib / .PcbLib / .step, until a second board needs them
└── releases/
    └── <rev>/              frozen fabrication outputs (see below)
```

Everything a reviewer needs to open the project lives in the board folder or in
[`libraries/`](libraries/README.md). Do not reference files outside the repo
(personal library folders, `Downloads/`): the project must open on a clean checkout.

## Working from a Git checkout

The Git repository is the source of truth. Altium Designer opens a project
straight from an existing local checkout:

1. Clone the repo (with Git LFS installed, see [`hardware/README.md`](../README.md#git-lfs-is-required)).
2. In Altium Designer, **File > Open Project** and pick
   `hardware/boards/<board>/<board>.PrjPcb` from the checkout.
3. Edit and save as usual. Altium's built-in version-control panel shows Git
   status for files in the checkout.
4. Commit and push with `git` (command line or any Git client). Commit the
   `.PrjPcb` and `.OutJob` together with the documents they reference.

Conventions:

- Do not convert the project to a server-managed project; that would move the
  source of truth out of Git.
- Binary documents cannot be merged. Tell the team before editing a `.PcbDoc` or
  `.SchDoc` someone else is working on (Git LFS file locking can be used once
  the remote supports it).
- Commit early, with messages that say what changed on the board
  ("serranode: move mic port 2 mm toward board edge").
- Altium's local history, previews and project logs are ignored by
  [`hardware/.gitignore`](../.gitignore).

## Revisions

- Revisions are letters: `revA` is the first fabricated board, then `revB`, ...
- Record the current revision on the silkscreen, in the schematic title block,
  and in the board README.
- Work between releases happens on the next revision; the previous release
  folder stays untouched.

## Release outputs

Run the board's OutJob and copy the results into
`hardware/boards/<board>/releases/<rev>/`:

| Output | File (example for `serranode` revA) |
|---|---|
| Gerber X2 or ODB++ | `serranode-revA-gerbers.zip` / `serranode-revA-odb.zip` |
| NC drill | included in the fabrication zip |
| Bill of materials | `serranode-revA-bom.csv` (or `.xlsx`) |
| Pick-and-place | `serranode-revA-pnp.csv` |
| Schematic PDF | `serranode-revA-schematic.pdf` |
| 3D model (for the enclosure team) | `serranode-revA.step` |
| Release notes | `NOTES.md`: date, Git commit of the sources, changes since the previous revision, known issues |

Outputs are committed explicitly in `releases/<rev>/`. Altium's default
`Project Outputs for <project>/` folder is ignored, so scratch runs never land in
Git by accident. Then follow the [release flow](../README.md#release-flow).

## Design-review checklist

Run before every release. Record the result in the release `NOTES.md`.

- [ ] Schematic compiles with no errors; warnings reviewed and explained.
- [ ] ERC clean; DRC clean against the chosen fab house's rules.
- [ ] Every part has a manufacturer part number, footprint and 3D model; BOM has no blanks.
- [ ] Footprints checked against datasheets (pin 1, pad sizes, courtyard).
- [ ] Power: rail voltages and currents checked; battery charge/protection path reviewed; Stop 2 sleep current budget estimated.
- [ ] MCU: STM32U575 pinout matches the firmware pin plan (PDM mic on ADF1, LoRa on SPI, debug/SWD, boot pins).
- [ ] PDM microphone: acoustic port aligned with the enclosure port; clock/data routing kept short.
- [ ] LoRa: RF path, matching network and antenna keep-out follow the module vendor's layout guide.
- [ ] Debug access: SWD header or test pads reachable with the board in the enclosure (or noted if not).
- [ ] Mechanical: board outline, mounting holes and connector positions agreed with the Electronics Packaging & Casing team; STEP exported.
- [ ] Silkscreen: board name, revision and polarity marks legible.
- [ ] Outputs regenerated from the committed sources; Gerbers checked in a viewer.
