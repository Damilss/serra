# hardware/enclosure

The sensor-node enclosure, designed in Autodesk Fusion. Owner:
**Electronics Packaging & Casing team**.

Status: **not started**.

Live design: [PLACEHOLDER: Fusion share link]

## Where the design lives

- **Fusion is the working copy.** Day-to-day edits, branches and version history
  stay in Fusion. Do not commit every save here.
- **Git holds milestone snapshots.** At each prototype or release milestone,
  record the exact Fusion versions and commit the exports, so anyone can
  rebuild, print or review that milestone without Fusion access.

## At each milestone

1. In Fusion, note the **design version** (from the Data Panel / version
   history, e.g. `v14`) and the **Fusion app version** (Help > About).
2. Export the design as **STEP** (`.step`).
3. Export an editable archive: **`.f3d`**, or **`.f3z`** if the design has
   linked (external) components, so the references come along.
4. Put both in `releases/<milestone>/` with a `NOTES.md`
   (see [`releases/README.md`](releases/README.md)).
5. Add a row to the milestone table below and commit the folder and the table
   together. The `.step`, `.f3d` and `.f3z` files are stored with Git LFS
   (see [`hardware/README.md`](../README.md#git-lfs-is-required)).

Fit checks use the board STEP from
`hardware/boards/<board>/releases/<rev>/`; note which board revision the
milestone was checked against.

## Milestones

| Milestone | Date | Fusion design version | Fusion app version | STEP | Archive (.f3d/.f3z) | Notes |
|---|---|---|---|---|---|---|
| _none yet_ | | | | | | |
