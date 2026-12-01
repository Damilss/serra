# 0006. License: proprietary

- **Status:** Accepted. Pending review by counsel ([`docs/legal/LICENSING.md`](../legal/LICENSING.md#open-legal-items)).
- **Date:** 2026-11-28

## Context

The prototype was released under GPL-3.0. Serra is now being developed as a product: the code, the hardware designs, the trained model weights, the docs and the brand are meant to stay under the team's control. Only the core team has contributed, so the team can relicense its own work.

## Decision

- From v0.5.3a, the repository is under the **Serra Proprietary Source License, Version 1.0** ([`LICENSE`](../../LICENSE)): all rights reserved, view only for authorized persons.
- The licensor is **The Serra Authors** ([`AUTHORS.md`](../../AUTHORS.md)) until a legal entity is formed, which then takes over. California law.
- It covers code, hardware designs, model weights, docs and trademarks (Serra, SerraNode, SerraNet, the logos).
- **Releases before this change keep their GPL-3.0 rights.** Anyone who received a GPL-3.0 release keeps those rights for that release.
- **Third-party components keep their own licenses**, and those win where they conflict ([`THIRD_PARTY_NOTICES.md`](../../THIRD_PARTY_NOTICES.md)).
- Every first-party source file carries `SPDX-License-Identifier: LicenseRef-Serra-Proprietary` and `Copyright (c) 2026 The Serra Authors. All rights reserved.`, replacing per-file author lines.
- Every contributor signs the [contributor agreement](../legal/CONTRIBUTOR-AGREEMENT.md), which assigns their contributions to The Serra Authors.
- **AI tools are allowed for development, with human review.** All AI-generated code and other material must be reviewed and approved by a human team member before it is merged into the codebase (`LICENSE` Section 3.5). Using the Materials to train or evaluate AI models stays prohibited, apart from our own models (Section 4(f)).

How-to: [`docs/legal/LICENSING.md`](../legal/LICENSING.md).

## Consequences

- No outside contributions without a signed agreement. The repository must not be shared outside the team without one.
- GPL-licensed code cannot be added to anything that ships. Dependencies are limited to permissive licenses unless reviewed (`LICENSING.md` lists the rules); BSD-3-Clause-Clear (no patent grant) and vendor-specific licenses need review first.
- Datasets must allow training a proprietary model (CC-BY-4.0 with attribution is fine; non-commercial or share-alike is not without review).
- Package metadata points at `LICENSE` (`app/package.json`, the `pyproject.toml` files).
- An unincorporated licensor is legally weak; assignment to an entity is planned. Placeholders for venue county and legal contact remain in `LICENSE`.

## Alternatives considered

| Option | Why not |
|---|---|
| Stay on GPL-3.0 | Requires releasing derived firmware and designs; doesn't fit a product |
| Permissive open source (MIT, Apache-2.0) | Gives away the code, designs and weights |
| Source-available (PolyForm Strict, BSL) as is | `LICENSE` borrows PolyForm Strict 1.0.0's structure, but needs terms for hardware, model weights, trademarks and confidentiality that those licenses don't cover |
