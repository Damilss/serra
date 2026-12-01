# hardware/enclosure/releases

Frozen milestone exports of the enclosure. The live design stays in Fusion
(see [`../README.md`](../README.md)). Released folders are never edited; a
change is a new milestone.

## Layout

```
releases/
└── <milestone>/
    ├── <name>.step          STEP export (LFS)
    ├── <name>.f3d | .f3z    editable Fusion archive; .f3z if the design has linked components (LFS)
    └── NOTES.md             what this milestone is (template below)
```

## Naming

- Milestones: `proto1`, `proto2`, ... for prototypes, then `v1`, `v2`, ... for releases.
- `<name>` is `<part>-<milestone>`, lowercase with hyphens:
  `serranode-enclosure-proto1.step`, `serranode-enclosure-proto1.f3z`.
- A multi-part enclosure may export one STEP per body
  (`serranode-enclosure-proto1-lid.step`) plus a single archive for the whole design.

## NOTES.md template

```markdown
# <name> — <milestone>

- Date: YYYY-MM-DD
- Fusion design version: vNN
- Fusion app version: x.y.z
- Board checked against: hardware/boards/<board>/releases/<rev>/
- Manufacturing: (3D print material and settings / moulding / CNC)

## Changes since the previous milestone
-

## Fit and test results
- Board fit:
- Mic acoustic port alignment:
- Antenna / LoRa clearance:
- Sealing / weather:

## Known issues
-
```
