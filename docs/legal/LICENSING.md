# Licensing

How Serra is licensed, what the license covers, and the rules for file headers and third-party
material. The license itself is [`LICENSE`](../../LICENSE) (Serra Proprietary Source License,
Version 1.0). If this page and `LICENSE` disagree, `LICENSE` wins.

> **Not legal advice.** This page and `LICENSE` were drafted by the team, not by a lawyer.
> Before relying on them, and before the repository is shown to anyone outside the team, have
> them reviewed by an attorney licensed in California. See [Open legal items](#open-legal-items).

## Contents

1. [Summary](#summary)
2. [What the license covers](#what-the-license-covers)
3. [What it does not cover](#what-it-does-not-cover)
4. [Earlier GPL-3.0 releases](#earlier-gpl-30-releases)
5. [SPDX identifier and file headers](#spdx-identifier-and-file-headers)
6. [Files that must not get Serra's header](#files-that-must-not-get-serras-header)
7. [Adding third-party code, data or designs](#adding-third-party-code-data-or-designs)
8. [Datasets and attribution](#datasets-and-attribution)
9. [Contributions](#contributions)
10. [Package metadata](#package-metadata)
11. [Open legal items](#open-legal-items)

## Summary

- **All rights reserved, view only.** The repository is proprietary and confidential. Only
  *Authorized Persons* may see it: members of The Serra Authors ([`AUTHORS.md`](../../AUTHORS.md))
  and people the team has given access under a signed written agreement.
- **Team members** may copy, modify, build, flash and test the code, but only to develop Serra for
  The Serra Authors. Everything they make belongs to The Serra Authors.
- **Everyone else** has no right to copy, modify, run, deploy, distribute, build hardware from,
  or train or evaluate AI/ML models on anything here, without a separate signed agreement.
- **The licensor** is The Serra Authors until a legal entity is formed. The entity then takes
  over automatically.
- **Law and venue:** California law; state and federal courts in
  `[PLACEHOLDER: County]` County, California.
- **Contact for legal notices:** `[PLACEHOLDER: legal contact email]`.

## What the license covers

Everything in the repository that The Serra Authors made (`LICENSE` calls it the *Materials*):

| Category | Where | `LICENSE` section |
|---|---|---|
| Source code and scripts | `app/`, `base-station/`, `model/` (code), `scripts/`, build and config files | 1.6, 4 |
| Firmware and every binary built from it | `firmware/` (not `classifier/third_party/`) | 1.7, 4 |
| Hardware designs: schematics, layouts, libraries, BOMs, fabrication outputs, enclosure CAD | `hardware/` | 1.8, 6 |
| Model assets: architectures, trained weights, `.keras` / `.tflite` files, generated `firmware/classifier/model_data.*`, thresholds, evaluation reports, recordings we made, data manifests | `model/`, `firmware/classifier/` | 1.9, 7 |
| Documentation and test reports | `docs/` (not vendor documents), `docs/reports/`, every README, `model/MODEL_CARD.md` | 1.10, 8 |
| Trademarks and brand assets: **Serra**, **SerraNode**, **SerraNet** (any capitalization, including Serranode and Serranet), the logos, the brand kit | `serra_brand/`, and anywhere the marks appear | 1.11, 1.12, 9 |

## What it does not cover

- **Third-party components.** Vendored code (`firmware/classifier/third_party/`), npm and Python
  packages, the planned TFLM, CMSIS-NN, STM32CubeU5 HAL and CMSIS, fonts and datasets. Each keeps
  its own license, which wins over `LICENSE` for that component. The inventory is
  [`THIRD_PARTY_NOTICES.md`](../../THIRD_PARTY_NOTICES.md).
- **Vendor documents.** Datasheets, reference manuals and similar PDFs in `docs/refs/` (and any
  `refs/` folder under `docs/archive/`). Their publishers' terms apply; several Raspberry Pi
  documents are `CC-BY-ND-4.0`, so keep them unmodified.
- **Datasets.** MSWC, Nonspeech7k and DEMAND are not in the repository and are not licensed by
  us. Download them from their publishers and follow their licenses.

## Earlier GPL-3.0 releases

Serra was published under GPL-3.0 before this license was introduced. The tags `v0.1.0` to
`v0.5.2`, and every commit whose `LICENSE` file held the GPL-3.0 text, are *Prior GPL Releases*
(`LICENSE`, Section 12).

- Those versions stay under GPL-3.0 for good. Anyone who has or later obtains a copy of one,
  from the repository history, a fork or anyone else, has the full GPL-3.0 rights in it. GPL-3.0
  grants cannot be taken back (GPL-3.0 section 2), and `LICENSE` does not try to: none of its
  restrictions or confidentiality terms apply to that material.
- No GPL-3.0 rights exist in anything first committed after the new `LICENSE` lands, even where
  it builds on GPL-era code. Files carried over unchanged from a Prior GPL Release can still be
  used under GPL-3.0 in their GPL-era form (`LICENSE`, Section 12.3).
- The team can relicense its own GPL-era code because every contributor to it is a member of
  The Serra Authors. Each member confirms that consent by signing the Contributor Agreement
  (its Section 6); until all have signed, this is an open item (see below).
- The team does not need to re-publish old GPL-era code to keep anyone's rights, and should not:
  it only adds to what is already public.

## SPDX identifier and file headers

The SPDX identifier for Serra's license is:

```
LicenseRef-Serra-Proprietary
```

(`LicenseRef-` is SPDX's prefix for a license that is not on the SPDX list.)

Every first-party source file starts with these two lines, in that language's comment syntax:

```
SPDX-License-Identifier: LicenseRef-Serra-Proprietary
Copyright (c) 2026 The Serra Authors. All rights reserved.
```

Rules:

- Use the year of the file's first publication. Keep `2026` on files that already have it; do
  not bump the year on every edit.
- Do not add personal names or email addresses to file headers. Authorship is in git history and
  in [`AUTHORS.md`](../../AUTHORS.md). A short description of the file may follow the header.
- Put the header after a shebang line (`#!...`), and after a `'use client';` directive, which must
  stay first in the file.
- Do not add headers to JSON, lock files, Markdown, images, PDFs, CAD files or other data
  formats. `LICENSE` covers them anyway; headers are only a convenience for source files.

### Header templates

**C, C++, headers (`.c`, `.cc`, `.cpp`, `.h`)**, merged into the file's existing
kernel-doc block:

```c
/**
 * SPDX-License-Identifier: LicenseRef-Serra-Proprietary
 * Copyright (c) 2026 The Serra Authors. All rights reserved.
 *
 * date: 2026-11-28
 * file: example.c
 *
 * one or two lines on what this file does.
 */
```

**Assembly (`.s`, `.S`) and linker scripts (`.ld`)** written by us (not copied from
STM32CubeU5):

```c
/*
 * SPDX-License-Identifier: LicenseRef-Serra-Proprietary
 * Copyright (c) 2026 The Serra Authors. All rights reserved.
 */
```

**Python (`.py`)**, before the module docstring:

```python
# SPDX-License-Identifier: LicenseRef-Serra-Proprietary
# Copyright (c) 2026 The Serra Authors. All rights reserved.

"""What this module does."""
```

**TypeScript and JavaScript (`.ts`, `.tsx`, `.js`, `.mjs`)**:

```ts
// SPDX-License-Identifier: LicenseRef-Serra-Proprietary
// Copyright (c) 2026 The Serra Authors. All rights reserved.

// What this file does.
```

With a client directive, the directive stays on line 1:

```tsx
'use client';

// SPDX-License-Identifier: LicenseRef-Serra-Proprietary
// Copyright (c) 2026 The Serra Authors. All rights reserved.
```

With a shebang:

```js
#!/usr/bin/env node
// SPDX-License-Identifier: LicenseRef-Serra-Proprietary
// Copyright (c) 2026 The Serra Authors. All rights reserved.
```

**Shell (`.sh`)**:

```sh
#!/usr/bin/env bash
#
# SPDX-License-Identifier: LicenseRef-Serra-Proprietary
# Copyright (c) 2026 The Serra Authors. All rights reserved.
#
# File: scripts/example.sh
```

**CMake (`CMakeLists.txt`, `.cmake`)**, systemd units and other `#`-comment config files:

```cmake
# SPDX-License-Identifier: LicenseRef-Serra-Proprietary
# Copyright (c) 2026 The Serra Authors. All rights reserved.
```

**SQL (`.sql`)**:

```sql
-- SPDX-License-Identifier: LicenseRef-Serra-Proprietary
-- Copyright (c) 2026 The Serra Authors. All rights reserved.
```

**CSS (`.css`)**:

```css
/*
 * SPDX-License-Identifier: LicenseRef-Serra-Proprietary
 * Copyright (c) 2026 The Serra Authors. All rights reserved.
 */
```

### Generated files

`firmware/classifier/model_data.h` and `model_data.cc` are written by `model/train.py`, whose
template (`C_LICENSE`) emits the two header lines. Do not edit them by hand; retrain instead.
The committed copies predate that template; only their header comment was changed by hand to
the lines the template now writes (the model data itself is untouched).

Other generated files (`next-env.d.ts`, build output, CubeMX output) get no header, except that
CubeMX-generated files keep ST's own header (see below).

### Check for missing headers

```sh
git ls-files -co --exclude-standard '*.c' '*.cc' '*.h' '*.py' '*.ts' '*.tsx' '*.js' '*.mjs' \
    '*.sh' '*.sql' '*.css' '*.cmake' '*CMakeLists.txt' '*.service' \
  | grep -v -e '/third_party/' -e '^docs/' \
  | xargs grep -L 'SPDX-License-Identifier: LicenseRef-Serra-Proprietary'
```

The command prints nothing when every first-party source file has the header (tracked or new). Run it on a clean checkout: files deleted but not yet committed make `grep` print errors.

## Files that must not get Serra's header

Never add Serra's SPDX or copyright lines to, or remove existing notices from:

- **Vendored third-party code**: everything under `firmware/classifier/third_party/` (KISS FFT,
  TFLM microfrontend), and any future `third_party/` folder.
- **Files copied from a vendor**: `startup_stm32u575xx.s`, `system_stm32u5xx.c`,
  `STM32U575xx_FLASH.ld`, `stm32u5xx_hal_conf.h`, and anything else taken from STM32CubeU5,
  CubeMX templates or CubeMX output. They keep ST's or Arm's header. If we change such a file,
  add a line under the original header saying what we changed, for example
  `Modified by The Serra Authors, 2026: added the .sram4 section.`, and keep the file under its
  original license.
- **Archived third-party files**: the Pico SDK `async_context` files (BSD-3-Clause).
- **Vendor documents**: PDFs and other files in `docs/refs/` and archived `refs/` folders.
- **Generated files**: see [Generated files](#generated-files).
- **Installed dependencies**: `node_modules/`, `.venv/`, anything a package manager writes.

## Adding third-party code, data or designs

Before anything from outside the team goes into the repository, or into a build:

1. **Check the license allows it.** OK: permissive licenses (`MIT`, `BSD-2-Clause`,
   `BSD-3-Clause`, `Apache-2.0`, `ISC`, `Zlib`, `0BSD`). Ask first: `MPL-2.0`, `LGPL-*`,
   `CC-BY-*` data, fonts, vendor-specific licenses (ST `SLA0044`, Raspberry Pi), and anything with
   "no patent grant" (`BSD-3-Clause-Clear`). Not allowed in code that ships: `GPL-*`, `AGPL-*`,
   `SSPL`, "non-commercial" or "no derivatives" terms, and anything with no license at all.
2. **Keep it separate and unmodified.** Put vendored code in a `third_party/` folder with its
   original `LICENSE` / `COPYING` file, a README row stating source URL, exact commit or version,
   and license, and its original file headers.
3. **Record it.** Add or update an entry in
   [`THIRD_PARTY_NOTICES.md`](../../THIRD_PARTY_NOTICES.md) in the same change: name, version or
   commit, location, SPDX license, copyright holder, obligations.
4. **Hardware libraries.** Footprints, symbols and 3D models from manufacturers or library sites
   (for example SnapEDA or Ultra Librarian) have their own terms. Note the source and terms in
   `hardware/boards/libraries/README.md` and in `THIRD_PARTY_NOTICES.md`.
5. **Vendor documents.** Prefer a link. Commit a PDF only if its terms allow redistribution, and
   record its ID, revision, URL, SHA-256 and terms in `docs/refs/README.md`.
6. **AI-generated material.** Team members may use AI tools (coding assistants, code
   generators and similar) to develop Serra (`LICENSE` Section 3.5). All AI-generated code,
   docs, designs and other material **must be reviewed and approved by a human member of The
   Serra Authors before it is merged** into `main` or a release branch, or ships in a release,
   build, model or hardware output. Approval is an approved pull request. The submitter and the
   approver are both responsible for it as if they wrote it, including checking that it does not
   reproduce third-party material. Using our code to train or evaluate AI models is still not
   allowed (Section 4(f)), apart from our own Model Assets.

## Datasets and attribution

- Datasets are never committed. Each one is fetched by a script in `model/`, and every clip used
  is listed in the dataset manifest (`model/data/README.md`) with its source and license.
- Use only datasets whose license allows training a model that we keep proprietary. `CC-BY-4.0`
  is fine with attribution. `CC-BY-NC`, `CC-BY-SA` and unlicensed data are not allowed without
  review.
- Wherever a trained model, its evaluation or firmware that embeds it is published or delivered,
  include the attributions listed in `THIRD_PARTY_NOTICES.md` section 7 (MSWC, Nonspeech7k,
  DEMAND).
- Recordings of people (team members or volunteers) need their consent. Keep consent records
  outside the repository.

## Contributions

Only members of The Serra Authors contribute. Each member signs the
[Contributor Copyright Assignment and License Agreement](CONTRIBUTOR-AGREEMENT.md), which assigns
their contributions to The Serra Authors (and later to the Serra entity), with a license-back
fallback and a moral-rights waiver. `LICENSE` Section 13 says the same for anything submitted to
the repository.

Contributors who are students or employees should check whether their school's or employer's
intellectual-property policy claims rights in work made with its time, equipment or funding, and
raise it before contributing.

## Package metadata

| File | Field |
|---|---|
| `app/package.json` | `"license": "SEE LICENSE IN ../LICENSE"` (and `"private": true`, which blocks `npm publish`) |
| `base-station/pyproject.toml` | `license = "LicenseRef-Serra-Proprietary"` |
| `model/pyproject.toml` | `license = "LicenseRef-Serra-Proprietary"` |

Never publish any Serra package to npm, PyPI or another public registry.

## Open legal items

These need a California-licensed attorney. Nothing here is settled.

1. **Form an entity and assign.** "The Serra Authors" is an unincorporated group of individuals.
   It has no legal personality of its own, and under California law a group that works together
   for profit may be treated as a general partnership by default. Form an entity (for example an
   LLC or corporation), then have every member sign a written assignment of their rights in Serra
   to it (the Contributor Agreement provides for this) and update `LICENSE`, `AUTHORS.md` and the
   copyright lines.
2. **Review `LICENSE`.** It is original drafting, structured after PolyForm Strict 1.0.0 and
   common proprietary source-available terms. Have counsel check enforceability, the
   acceptance-by-access ("browse-wrap") language, which courts often do not enforce against
   people who never saw the terms, the confidentiality term while the repository is still
   public, the liability cap, and the U.S. Government rights clause.
3. **Fill the placeholders.** `[PLACEHOLDER: County]` and `[PLACEHOLDER: legal contact email]` in
   `LICENSE` and on this page.
4. **Public history.** The repository has been public. Confidentiality and trade-secret claims
   are weak for anything that was already published, and Prior GPL Releases stay under GPL-3.0.
   Make the repository private as soon as possible.
5. **Sign the Contributor Agreement.** Every member of The Serra Authors signs it, including for
   past contributions, and the signed copies are stored outside the repository.
6. **School and employer IP policies.** Confirm that no member's school or employer has a claim
   on their contributions.
7. **Trademarks.** Run a clearance search for Serra, SerraNode and SerraNet before using them
   commercially, and consider registration.
8. **Patents.** Decide whether to file before any public disclosure. Check the BC-ResNet patent
   position (its reference code grants no patent rights) before shipping a model based on it.
9. **Datasets.** Confirm that training on the CC-BY-4.0 datasets and keeping the model
   proprietary, with attribution, meets their terms.
10. **AI tools used by the team.** Resolved in v0.5.3a: `LICENSE` Section 3.5 allows team
    members to use AI tools for development, provided every piece of AI-generated material is
    reviewed and approved by a human team member before it is merged. Section 4(f) still bans
    using the Materials to train or evaluate AI models (apart from our own Model Assets). The
    license does not require any particular tool settings; turning off model training on our
    code in each tool's account settings is recommended. Have counsel confirm that sending code
    to a hosted AI tool under Section 3.5 is consistent with the confidentiality terms (Section 5).
11. **Author list.** Confirm that the five names in `AUTHORS.md` are five different people and
    the complete list (git history shows five author names, two of them "Emilio").
12. **Repository files still saying GPL-3.0.** Done in v0.5.3a: the root `README.md` (License
    section) and `CONTRIBUTING.md` now point at `LICENSE` and mention GPL-3.0 only for the Prior
    GPL Releases. Re-check before this license is committed that no other file still says
    contributions are under GPL-3.0.
