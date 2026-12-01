# Packet format (Serranet)

The exact bytes every node and the base station agree on. **This is a contract** ([CONTRIBUTING](../../CONTRIBUTING.md#the-packet-format-is-a-contract)): the source of truth is [`firmware/mesh/packet.h`](../../firmware/mesh/packet.h), mirrored by [`base-station/src/serra_base/protocol.py`](../../base-station/src/serra_base/protocol.py) and drawn by the app's packet view ([`app/src/lib/packets.ts`](../../app/src/lib/packets.ts)). The layout is unchanged from the Pico prototype; only the radio framing around it changed (BLE manufacturer data → raw LoRa payload).

- **Byte order:** little-endian for every multi-byte field (the Cortex-M33's native order; `packet.h` asserts it at build time).
- **Structs:** `__attribute__((packed))`, fixed-width types only.
- **Python formats:** header `'<BHHHBB'`, alert `'<BBhIB'`.

---

## Header: `mesh_pkt_t` (9 bytes)

| Offset | Size | Field | Type | Meaning |
|---|---|---|---|---|
| 0 | 1 | `magic` | `uint8_t` | `MESH_MAGIC` = `0x5E`. Anything else is dropped as not Serranet |
| 1 | 2 | `src` | `uint16_t` | Origin node ID. Relays never change it |
| 3 | 2 | `dst` | `uint16_t` | `MESH_DST_BROADCAST` = `0xFFFF` |
| 5 | 2 | `msg_id` | `uint16_t` | Per-origin sequence number, randomly seeded at boot. `(src, msg_id)` identifies a message for dedup |
| 7 | 1 | `ttl` | `uint8_t` | Hops remaining. Starts at `MESH_TTL_DEFAULT` = 4; each relay decrements it, and a packet at 0 is not relayed. The base station computes `hops = 4 − ttl` |
| 8 | 1 | `type` | `uint8_t` | `mesh_type_t`: `MESH_TYPE_ALERT` = 1, `MESH_TYPE_HEARTBEAT` = 2 |
| 9 | … | `payload` | `uint8_t[]` | Type-specific bytes |

## Alert payload: `alert_payload_t` (9 bytes, `type` = 1)

| Offset in packet | Size | Field | Type | Meaning |
|---|---|---|---|---|
| 9 | 1 | `class_id` | `uint8_t` | `alert_class_t`: `CLASS_WHISTLE` = 1, `CLASS_SCREAM` = 2, `CLASS_HELP` = 3 |
| 10 | 1 | `confidence` | `uint8_t` | Classifier confidence, 0–255 |
| 11 | 2 | `peak_level` | `int16_t` | Calibrated peak loudness in tenths of a dB (853 = 85.3 dB) |
| 13 | 4 | `timestamp` | `uint32_t` | Origin node uptime in ms. Not synced across nodes |
| 17 | 1 | `blast_count` | `uint8_t` | Whistles only: blasts in the event, 3 = distress pattern. 0 for scream and help |

**An alert is 18 bytes.** `packet.h` fails the build if the header or the alert payload is not exactly 9 bytes, or if an alert doesn't fit the packet limit.

## Heartbeat (`type` = 2)

The payload is **not defined yet**. It has to be agreed between firmware, base station and app before nodes send it.

## Example

The alert from the [laptop guide](../receiving-packets-on-laptop.md), byte by byte:

```
5e 160b ffff 81c5 04 01 | 01 f7 fc03 fa2f7000 02
│  │    │    │    │  │    │  │  │    │        └ blast_count 2
│  │    │    │    │  │    │  │  │    └ timestamp 0x00702FFA = 7,352,314 ms
│  │    │    │    │  │    │  │  └ peak_level 0x03FC = 1020 → 102.0 dB
│  │    │    │    │  │    │  └ confidence 0xF7 = 247
│  │    │    │    │  │    └ class_id 1 = whistle
│  │    │    │    │  └ type 1 = ALERT
│  │    │    │    └ ttl 4 → 0 hops
│  │    │    └ msg_id 0xC581 = 50561
│  │    └ dst 0xFFFF (broadcast)
│  └ src 0x0B16 = 2838
└ magic 0x5E
```

---

## Constants

| `packet.h` | Value | `protocol.py` | Notes |
|---|---|---|---|
| `MESH_MAGIC` | `0x5E` | `MAGIC` | |
| `MESH_DST_BROADCAST` | `0xFFFF` | `DST_BROADCAST` | |
| `MESH_TTL_DEFAULT` | 4 | `TTL_INITIAL` | Tuning for LoRa range is a TODO |
| `MESH_TYPE_ALERT`, `MESH_TYPE_HEARTBEAT` | 1, 2 | `TYPE_ALERT`, `TYPE_HEARTBEAT` | |
| `CLASS_WHISTLE`, `CLASS_SCREAM`, `CLASS_HELP` | 1, 2, 3 | `CLASS_WHISTLE`, `CLASS_SCREAM`, `CLASS_HELP` | |
| `MESH_ADV_BUDGET` | 24 | — | Legacy name and value from the BLE advertisement limit, still used by the to-port `mesh.c` and `tx_queue.c`. Planned to become `MESH_MAX_PACKET` (32) when the mesh is ported |

The BLE-only `MESH_COMPANY_ID` was removed in v0.5.3a, together with `COMPANY_ID` in `protocol.py` and `company_id` in the base station's `/health`.

## Node IDs

`src` is a 16-bit node ID derived from the MCU's factory unique ID. On the STM32U575 the plan is an XOR fold of the 96-bit UID, never `0xFFFF` (`mesh_node_id_from_uid()`, [`firmware/platform/README.md`](../../firmware/platform/README.md)). IDs from the Pico prototype don't carry over.

---

## LoRa framing

**The LoRa payload is the raw Serranet packet**, starting at the magic byte. There is no wrapper (the BLE prototype carried it inside a manufacturer-data field with a company ID; that is gone).

- **Explicit header mode, CRC on.** The radio checks the length and CRC; a frame that fails CRC never reaches the mesh code.
- The receiver still checks `MESH_MAGIC` and the minimum length (`mesh_on_rx()` on the nodes, `protocol.decode()` on the base station), because other LoRa traffic on the same channel and sync word can pass the CRC.
- The radio adds **RSSI and SNR** per frame. They are metadata, not part of the packet. The base station reports RSSI on each event; SNR has no field yet.
- LoRa frames carry **no last-hop address**, so a node can't tell which neighbor a relay came from. See [`radio-lora.md`](radio-lora.md#what-changes-in-the-mesh).
- Radio settings (band, SF, BW, CR, sync word, preamble) are not part of this contract yet; they will be pinned with the module choice.

Because the payload is the raw packet, `protocol.decode()` works unchanged on what the LoRa source hands over.

---

## Contract tests

| Test | Where | State |
|---|---|---|
| Pinned constants: reads `firmware/mesh/packet.h` and fails if any value in its `PINNED` table differs from `protocol.py` | `base-station/tests/test_protocol.py` | **Exists** |
| Golden packets: encode / decode every case in `vectors.json` | `base-station/tests/test_protocol.py`, `base-station/tests/vectors.json` | **Exists** |
| Firmware side of the golden packets: encode every `vectors.json` case in C and compare bytes | `firmware/tests/test_packet.c` ([plan](../../firmware/tests/README.md)) | Planned |
| App packet view against the same layout | `app/tests/e2e/packets.spec.js` | Exists |
| Struct sizes and byte order | `static_assert`s in `packet.h` | Exists (checked by any build that includes it) |

**Changing the format** means updating `packet.h`, `protocol.py`, `vectors.json`, the app's packet view, this page and (if it adds or changes stored fields) the Supabase migration, in one PR. If old and new nodes can no longer understand each other, say so in the PR: every node needs reflashing.
