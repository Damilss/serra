# firmware/tests

**Status: not started.** Host unit tests for the portable firmware code, built with the `host-tests` CMake preset (host compiler, ASan + UBSan) and run with `ctest --preset host-tests`. They need no board. Portable code reaches the MCU only through `platform.h`, so on the host it links against `platform/host/` fakes.

## Planned tests

| Test | Covers |
|---|---|
| `test_packet.c` | `mesh/packet.h` layout: 9-byte header, 9-byte alert, little-endian. Encodes every case in `base-station/tests/vectors.json` and compares the bytes, so firmware and base station share one set of golden packets |
| `test_mesh.c` | Dedup on `(src, msg_id)`: 64 slots, 60 s expiry, oldest evicted, safe across the ms counter wrapping. Own packets dropped. Relay once with `ttl − 1`, none at `ttl == 0`. Node ID fold never `0xFFFF`. Relay suppression when another relay is heard first |
| `test_tx_queue.c` | Expiry, send-after delays, listen-before-talk retries (fake CAD busy/free), duty-cycle budget |
| `test_lora_airtime.c` | Time on air against hand-computed values from the Semtech formula ([`../radio/README.md`](../radio/README.md#airtime)) |
| `test_features.c` | `classifier/features.c` on fixed input against reference frames, the same ones `model/features.py` produces on the PC |
| `test_spsc_ring.c` | Push and pop, full and empty, wraparound ([`../runtime/README.md`](../runtime/README.md)) |

Planned support files: `CMakeLists.txt`, `check.h` (a tiny assert/report helper, no framework), `fakes/fake_radio.c`, and `gen_vectors.cmake` (turns `vectors.json` into a C table at build time).
