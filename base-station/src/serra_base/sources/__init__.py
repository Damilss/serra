# SPDX-License-Identifier: LicenseRef-Serra-Proprietary
# Copyright (c) 2026 The Serra Authors. All rights reserved.

"""Sources of raw packets: simulator today; a LoRa receiver and a recorded capture planned.

Every source is an async iterator of `Advert`, so the rest of the pipeline can't
tell a real radio from a simulation. (`Advert` is a leftover name from the BLE
prototype; renaming it to a transport-neutral frame type is a follow-up.)
"""

import time
from collections.abc import AsyncIterator
from dataclasses import dataclass


@dataclass(frozen=True, slots=True)
class Advert:
    """One received Serranet packet, as raw bytes, plus what the radio said about it."""

    t_ms: int  # monotonic receive time, ms
    addr: str  # last-hop sender identifier from the radio (a fake one for sim)
    rssi: int | None
    data: bytes  # starts at the magic byte


def now_ms() -> int:
    """Monotonic milliseconds; only meaningful as differences within one run."""
    return time.monotonic_ns() // 1_000_000


type Source = AsyncIterator[Advert]
