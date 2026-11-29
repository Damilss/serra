# Serra base station (decoder)

The base station is the **decoder**. It runs on a Raspberry Pi 5, receives Serranet packets from the sensor nodes, decodes and deduplicates them, and streams them as JSON to the laptop over a USB cable. The app (local Supabase and the dashboard, in `app/`) runs on the laptop and does everything after decoding.

Python 3.13 and [aiohttp](https://docs.aiohttp.org), managed with [uv](https://docs.astral.sh/uv/).

**Status:**

- **BLE removed.** The BLE scanner from the first prototype is gone, along with the `bleak` dependency, `--company-id` and `company_id` in `/health`.
- **LoRa receive planned, not started.** Nodes will reach the base station over LoRa, received through an SPI LoRa HAT on the Pi. **The module is not chosen yet** (TBD). The planned design is in [Planned: LoRa source](#planned-lora-source).
- **Runs today with `--source sim` only.** Decode, dedup, the `/events` SSE stream, `/health`, `--record` and the source-retry loop all work and are tested against the simulator. There is no radio source, so the Pi's systemd unit is **not deployable** until the LoRa source exists (see [Pi setup](#pi-setup)).

This README is the contract `app/` codes against.

---

## Contents

1. [Data flow](#data-flow)
2. [What runs where](#what-runs-where)
3. [Repository layout](#repository-layout)
4. [Input: Serranet packets](#input-serranet-packets)
5. [Planned: LoRa source](#planned-lora-source)
6. [Output: event stream](#output-event-stream)
7. [Running it](#running-it)
8. [Pi setup](#pi-setup)
9. [Gotchas](#gotchas)
10. [Development](#development)
11. [Open items](#open-items)

---

## Data flow

```
  Field                Raspberry Pi 5 (serra-base)                        Laptop (app/)

  sensor nodes ─LoRa─▶ SPI HAT ─▶ decode ─▶ dedup ─▶ /events ══USB-C══▶ ingest ─▶ Supabase ─▶ dashboard
  (STM32U575)  (planned) │                              (SSE)  10.12.194.1                (Realtime)
                         └─▶ recorder ─▶ captures/*.ndjson
```

Inside `serra-base`, every source produces the same raw packets, so the rest of the pipeline can't tell a real radio from a simulation or a recording:

```
sources/lora.py   ─┐  (planned)
sources/sim.py    ─┼─▶ raw packet ─┬─▶ protocol.decode() ─▶ dedup ─▶ events ─▶ server (/events, /health)
sources/replay.py ─┘  (planned)    └─▶ recorder (--record) ─▶ captures/*.ndjson
```

### The USB link

The Pi 5's USB-C port runs in gadget mode with Raspberry Pi's [`rpi-usb-gadget`](https://github.com/raspberrypi/rpi-usb-gadget) package. The laptop sees a USB Ethernet adapter (CDC-ECM on macOS and Linux, RNDIS on Windows), so the link is plain IP. In the default SHARED mode the Pi is always **`10.12.194.1`** and hands the laptop an address in `10.12.194.0/28`. No Wi-Fi, no router, no internet.

### Why the laptop connects to the Pi

The laptop pulls events from the Pi; the Pi doesn't push into Supabase.

- **Fixed address.** The Pi is always `10.12.194.1`. The laptop's address on the link comes from DHCP.
- **Secrets stay on the laptop.** The Supabase `service_role` key never leaves it.
- **No Supabase dependency here.** `app/` can be built against `--source sim` today, with no Pi and no sensor nodes.
- **Survives cable blips.** SSE clients reconnect on their own and resume with `Last-Event-ID`.

---

## What runs where

| Step | Where | Why there |
|---|---|---|
| Receive LoRa packets (planned) | Pi | The Pi carries the LoRa HAT |
| Decode bytes into fields | Pi | `protocol.py` is the Python side of the wire format |
| Drop repeats by `(src, msg_id)` | Pi | The same alert arrives via several paths |
| Record raw packets | Pi | Replay later; a backup if the radio misbehaves in the field |
| Stamp wall-clock time | Laptop | The Pi's clock isn't reliable here (see [Gotchas](#gotchas)) |
| Group alerts into events (~2 s window) | Laptop (`app/`) | It owns the `alerts` and `alert_readings` rows |
| Estimate location (loudness-weighted) | Laptop (`app/`) | Needs node positions, which live in Supabase |
| Write Supabase, summaries, dashboard | Laptop (`app/`) | Holds the `service_role` key |

---

## Repository layout

```
base-station/
├── README.md               # this file: data flow, the event contract, the planned LoRa source
├── pyproject.toml          # uv project: aiohttp · dev: ruff, pytest · script: serra-base
├── uv.lock                 # committed, with pyproject.toml
├── .python-version         # 3.13 (Raspberry Pi OS Trixie)
├── src/serra_base/         # import name serra_base; the command is serra-base
│   ├── __init__.py
│   ├── __main__.py         # CLI: picks the source, starts the server, retries a failed source
│   ├── protocol.py         # wire format: constants, struct layouts, decode(). Python twin of mesh_pkt_t
│   ├── dedup.py            # recently-seen cache keyed on (src, msg_id), expires after 60 s unheard
│   ├── events.py           # decoded packet -> JSON event (the Pi <-> laptop contract)
│   ├── server.py           # aiohttp: GET /events (SSE), GET /health
│   ├── recorder.py         # appends raw packets to NDJSON (feeds replay)
│   └── sources/
│       ├── __init__.py     # Source interface: async iterator of raw packets (`Advert`)
│       ├── sim.py          # fake mesh (placeholder node IDs until app/supabase/seed.sql exists)
│       └── replay.py       # empty: planned replay of a recorded capture with its original timing
├── tests/
│   ├── vectors.json        # golden packets: hex bytes + expected fields
│   ├── test_protocol.py    # decode the vectors, reject bad magic / short packets, constants match packet.h
│   ├── test_dedup.py       # repeats dropped, entries expire
│   ├── test_events.py      # packet -> event JSON
│   ├── test_server.py      # /events framing, resume, slow clients; /health
│   └── test_cli.py         # a failed source is retried without ending the run
├── captures/               # recorded sessions; not committed (.gitignore allows one small sample.ndjson; none yet)
└── deploy/
    ├── setup-pi.sh         # one-time Pi setup: uv sync, installs and starts the unit; --uninstall removes it
    └── serra-base.service  # systemd unit template (ExecStart commented out until the LoRa source exists)
```

---

## Input: Serranet packets

Source of truth: the root README's [Mesh protocol (Serranet)](../README.md#mesh-protocol-serranet). `protocol.py` mirrors `firmware/mesh/packet.h`, and changes follow the [packet format contract](../CONTRIBUTING.md#the-packet-format-is-a-contract): firmware, base station, README and the Supabase migration change in the same PR.

A source hands `protocol.decode()` the raw bytes of one Serranet packet, starting at the magic byte. Everything is little-endian. An `ALERT` packet is 18 bytes (9-byte header + 9-byte payload).

**Header**, `struct` format `<BHHHBB`, 9 bytes:

| Field | Type | Notes |
|---|---|---|
| `magic` | u8 | Not ours → dropped (counted in `/health`) |
| `src` | u16 | Origin node ID |
| `dst` | u16 | `0xFFFF` = broadcast. Passed through; the base station accepts every `dst` |
| `msg_id` | u16 | Per-origin sequence number. `(src, msg_id)` is the dedup key |
| `ttl` | u8 | Hops remaining. `hops = TTL_INITIAL - ttl` |
| `type` | u8 | `ALERT`, `HEARTBEAT` |

**`ALERT` payload**, `struct` format `<BBhIB`, 9 bytes:

| Field | Type | Decoded as |
|---|---|---|
| `class_id` | u8 | `1` → `whistle`, `2` → `scream`, `3` → `help` |
| `confidence` | u8 | `confidence / 255`, rounded to 4 decimals |
| `peak_level` | i16 | Tenths of a dB; `peak_db = peak_level / 10` |
| `timestamp` | u32 | Origin node uptime in ms. Not synced across nodes; never compared between nodes |
| `blast_count` | u8 | Whistles only (3 = distress pattern); 0 for scream and help |

**`HEARTBEAT` payload:** not defined yet. Until it is, heartbeats are passed through with their bytes in `raw` and no decoded payload.

**Constants**, pinned to `firmware/mesh/packet.h`. `tests/test_protocol.py` reads that header and fails if any of them differ, so the two sides change together:

| Constant | Value | Firmware twin |
|---|---|---|
| `MAGIC` | `0x5E` | `MESH_MAGIC` |
| `DST_BROADCAST` | `0xFFFF` | `MESH_DST_BROADCAST` |
| `TYPE_ALERT`, `TYPE_HEARTBEAT` | `1`, `2` | `MESH_TYPE_ALERT`, `MESH_TYPE_HEARTBEAT` |
| `TTL_INITIAL` | `4` | `MESH_TTL_DEFAULT`: every packet starts with it, so `hops = 4 - ttl` (the Supabase schema assumes the same). Change both sides together |
| `CLASS_WHISTLE`, `CLASS_SCREAM`, `CLASS_HELP` | `1`, `2`, `3` | same names |

**Dropped before decoding:** wrong magic, too short for the header or the payload, unknown `type`. Each case has its own counter in `/health`, and `--record` keeps the raw bytes, so nothing is lost while the firmware is changing.

**Dedup:** the first copy of each `(src, msg_id)` wins; later copies are dropped and counted. An entry expires once 60 seconds pass without a copy of it, the same window the nodes use, so a node that reboots and reuses a `msg_id` still gets through after a minute of quiet. Every copy restarts the 60 s, so a packet that stays on air is dropped for as long as it is heard, not re-emitted every minute.

---

## Planned: LoRa source

**Status: not started.** Nothing below exists in code yet. The LoRa module (and so its chip, driver and pinout) is **TBD**; this section fixes the shape so the rest of the pipeline doesn't have to change when it lands.

**Hardware:** an SPI LoRa HAT on the Pi 5's 40-pin header. SPI via `/dev/spidev0.*`; the chip's reset and DIO/IRQ lines via `/dev/gpiochip*`.

**Shape:** a new `sources/lora.py` exposing `--source lora`, built in two layers so the source can be tested without a radio:

```python
class LoRaDriver(Protocol):
    """Talks to one LoRa transceiver. One implementation per chip family, chosen with the module."""

    # Reset, configure (frequency, SF, BW, CR, sync word), start RX.
    async def open(self) -> None: ...

    # Next received frame; raises OSError if the radio is lost.
    async def receive(self) -> LoRaFrame: ...

    async def close(self) -> None: ...


@dataclass(frozen=True)
class LoRaFrame:
    payload: bytes  # the raw Serranet packet, starting at the magic byte
    rssi: int  # dBm, of the last hop
    snr: float  # dB


async def run(driver: LoRaDriver) -> AsyncIterator[Advert]:
    """The Source: open the driver, then yield one Advert per received frame."""
```

- **Source contract:** like `sim.run()`, it is an async iterator of `Advert` (`t_ms`, `addr`, `rssi`, `data`). `data` is the LoRa payload as received, which is the raw Serranet packet; no extra framing, so `protocol.decode()`, dedup, `--record` and the event JSON are unchanged.
- **I/O:** `spidev` for SPI and `gpiod` (libgpiod v2) for reset and the RX-done interrupt, wrapped so nothing blocks the asyncio loop (see [Gotchas](#gotchas)).
- **Radio metadata:** `rssi` maps onto the existing `rssi` field. `snr` has no field yet; adding it to `Advert`, the capture and the event is an additive change (see [Open items](#open-items)). LoRa has no sender address, so `addr` would carry a fixed placeholder or be dropped when `Advert` is renamed.
- **Failure:** the driver raises `OSError` when the radio is lost. `__main__._open_source()` already treats a source's errors as "source failed": `/health` reports `scanner: "down"` and the source is reopened every 5 s without ending the run.
- **Radio parameters** (frequency plan, spreading factor, bandwidth, sync word) must match the nodes' firmware; they get pinned with the module choice.

---

## Output: event stream

`serra-base` serves HTTP on port `8080`, on all interfaces.

### `GET /events`

A [Server-Sent Events](https://html.spec.whatwg.org/multipage/server-sent-events.html) stream (`text/event-stream`), one message per deduplicated packet:

```
id: 6f1c2a:1832
event: packet
data: {"run_id":"6f1c2a","seq":1832,"t_ms":5123456,"rssi":-66,"raw":"5e4e1cffff1e010101019e5503c089460103", ...}
```

The `data` line, expanded:

```json
{
  "run_id": "6f1c2a",
  "seq": 1832,
  "t_ms": 5123456,
  "rssi": -66,
  "raw": "5e4e1cffff1e010101019e5503c089460103",
  "magic": 94,
  "src": 7246,
  "node_id": 7246,
  "node_hex": "0x1C4E",
  "dst": 65535,
  "msg_id": 286,
  "ttl": 1,
  "hops": 3,
  "type": "ALERT",
  "alert": {
    "class": "whistle",
    "confidence": 0.6196,
    "peak_level": 853,
    "peak_db": 85.3,
    "timestamp": 21400000,
    "blast_count": 3
  }
}
```

| Field | Meaning |
|---|---|
| `run_id` | Random ID chosen when `serra-base` starts. A new value means `seq` and `t_ms` restarted |
| `seq` | Event counter for this run, starting at 1 |
| `t_ms` | Pi monotonic clock, in ms, when the packet arrived. Use it for the ~2 s grouping window, never as wall-clock time |
| `rssi` | Signal strength at the base, in dBm, of the **last hop**, not of the origin node. `null` when the radio gave no reading |
| `raw` | The packet bytes as received from the source, lowercase hex. Goes into `packets.raw` |
| `magic` … `type` | Header fields, as in [Input](#input-serranet-packets). `type` is `"ALERT"` or `"HEARTBEAT"` |
| `node_id` | The origin node, the node that heard the sound (same value as `src`). Matches `nodes.node_id` in Supabase, so the ingest writes it to `alerts.src_node_id` as is. A relayed packet still carries the origin's ID, not the relay's |
| `node_hex` | `node_id` as four uppercase hex digits, e.g. `"0x0B16"`. For people; the ingest uses `node_id` |
| `hops` | `TTL_INITIAL - ttl` |
| `alert` | Present only when `type` is `"ALERT"` |

The example is a real encoding: node `7246` (`0x1C4E`), `msg_id` 286, three hops out, a whistle at 62% confidence, 85.3 dB, three blasts. It is the first entry in `tests/vectors.json`.

The stream opens with `retry: 2000` (reconnect after 2 s) and sends a `: ping` comment line after 15 s with no events, so proxies and dead connections don't hang. Responses carry `Access-Control-Allow-Origin: *`, so the dashboard can open the stream straight from the browser.

**Resuming:** the server keeps the last 1,000 events. A client that reconnects with `Last-Event-ID` gets what it missed, as long as it's still buffered. If the `run_id` in that ID no longer matches, the client gets the whole buffer. A client that connects **without** `Last-Event-ID` gets live events only, nothing from before it connected. Browsers' `EventSource` sends `Last-Event-ID` automatically when it reconnects. A non-browser ingest should remember the last ID it stored and send it when it starts up.

**Slow clients:** a client that falls 256 events behind is disconnected instead of being waited for, because waiting would stall the source. It reconnects with `Last-Event-ID` and catches up from the buffer.

**Ingest note:** `peak_db` is in the event for display. The Supabase schema generates `peak_db` from `peak_level`, so the ingest writes `peak_level` only (writing `peak_db` is an error).

**Debugging:** `curl -N http://10.12.194.1:8080/events` prints the live stream.

### `GET /health`

Decoder status as JSON, for the dashboard's boot screen and for checking the setup before a field test. Exactly these fields:

```json
{
  "version": "0.3.0",
  "run_id": "6f1c2a",
  "source": "sim",
  "scanner": "up",
  "magic": 94,
  "uptime_s": 812,
  "clients": 1,
  "counts": {
    "adverts": 4210,
    "packets": 57,
    "duplicates": 112,
    "bad_magic": 3,
    "too_short": 0,
    "unknown_type": 0
  }
}
```

`company_id` was removed in 0.3.0 with BLE; every other field is unchanged.

`scanner` is `up`, `starting` or `down` (the source failed; serra-base keeps running and retries every 5 s). With `--source sim` it's always `up`. The name is a leftover from the BLE scanner; renaming it to `radio` is an [open item](#open-items) and would need the same change in `app/`. `uptime_s` and the counters belong to the `run_id`; `clients` is the number of open `/events` streams. `adverts` counts every raw packet the source handed over (also a BLE-era name); `packets` counts what went out on `/events`.

---

## Running it

Commands, from `base-station/`. Run `uv sync` once first.

**Works today:** `uv run serra-base` (same as `--source sim`). It serves `/events` and `/health` on port 8080, and also prints one JSON event per line (the [event](#output-event-stream) without the SSE framing) to stdout, with counters on stderr. If the port is taken, serra-base exits 2 with a one-line error. Ctrl-C (SIGINT) stops it cleanly with a final counters line.

| Where | Command | For | |
|---|---|---|---|
| Laptop | `uv run serra-base --source sim` | Building `app/` with no Pi and no sensor nodes: fake alerts and heartbeats from three placeholder node IDs (`0x1C4E`, `0x2A10`, `0x3B7F`) until `app/supabase/seed.sql` exists | now |
| Laptop | `uv run serra-base --source replay captures/sample.ndjson` | Replaying a recorded session, timing included | planned |
| Pi | `uv run serra-base --source lora --record captures/field.ndjson` | The real thing, through the SPI LoRa HAT | planned |

| Option | Default | | |
|---|---|---|---|
| `--source` | `sim` | `sim` now; `lora` and `replay <file>` planned | now |
| `--record <file>` | off | Append every raw packet the source hands over, **before** decoding, as NDJSON: `{"t_ms": ..., "addr": "...", "rssi": -66, "data": "<hex>"}` | now |
| `--magic` | `0x5E` | Magic byte to accept. Override while firmware and decoder disagree | now |
| `--verbose`, `-v` | off | Log dropped packets to stderr | now |
| `--seed` | random | `sim` only: seed for a repeatable fake mesh | now |
| `--interval` | `2.0` | `sim` only: seconds between simulated alerts. Each alert is heard over several paths (2–4 packets), with an occasional heartbeat or bad-magic packet in between | now |
| `--host` | `0.0.0.0` | Listen address | now |
| `--port` | `8080` | Listen port | now |

---

## Pi setup

The Pi 5 stays the base station: decoder only, linked to the laptop over the USB Ethernet gadget. Do the setup **while the Pi still has internet**; in gadget mode it has none, so dependencies have to be installed beforehand.

1. **Flash** Raspberry Pi OS Trixie (64-bit). Images dated 2025-10-20 or later ship `rpi-usb-gadget`; on older ones, `sudo apt install rpi-usb-gadget`.
2. **Get the code onto the Pi** over Wi-Fi: clone the repo, install uv, then run `uv sync` in `base-station/`.
3. **Turn on gadget mode:** `sudo rpi-usb-gadget on`, then reboot.
4. **Install the service — not deployable yet.** `sudo deploy/setup-pi.sh` (from your normal user) runs `uv sync` and installs `serra-base.service` from this checkout, but the unit's `ExecStart` is commented out until `--source lora` exists, so the install stops with an error at `systemctl restart`. `--source sim` is deliberately not used on the Pi: it would serve fake alerts as if they were real.
5. **Planned for the LoRa HAT** (TODO block in `deploy/setup-pi.sh`, not implemented): enable SPI (`dtparam=spi=on` in `/boot/firmware/config.txt`, then reboot), add the service user to the `spi` and `gpio` groups, and set `SupplementaryGroups=spi gpio` in the unit.
6. **Connect** the Pi's USB-C port to the laptop (through a powered hub, see below), wait for it to boot, then from the laptop:
   ```bash
   ssh <user>@10.12.194.1
   curl http://10.12.194.1:8080/health
   ```

**Power:** in gadget mode the Pi 5 is powered through the same USB-C cable that carries the data, and laptop ports often can't supply enough. Raspberry Pi recommends a powered USB hub between the laptop and the Pi. On the Pi, `vcgencmd get_throttled` should print `throttled=0x0`; anything else means undervoltage or throttling.

**Stopping or removing the service** (once it is deployable):

- **To run `serra-base` by hand on the Pi** while debugging, stop the service first. Otherwise the second instance can't get port 8080 and exits 2.
  ```bash
  sudo systemctl stop serra-base     # free port 8080; it comes back on the next boot
  sudo systemctl start serra-base    # back to normal
  ```
- **To remove it:** `sudo deploy/setup-pi.sh --uninstall` stops and disables the service and removes the unit. It keeps `captures/` (recordings) and `.venv`. Running `sudo deploy/setup-pi.sh` again reinstalls it. `DRY_RUN=1` previews either one.

---

## Gotchas

- **The Pi's clock is wrong.** In gadget mode the Pi has no internet, so no NTP, and the Pi 5's real-time clock only keeps time with a battery fitted. Events therefore carry `t_ms` (Pi monotonic time) for grouping, and the laptop stamps wall-clock time. Never compare a Pi timestamp with a laptop timestamp.
- **RSSI is the last hop.** The base hears whichever node relayed the packet to it, so `rssi` says nothing about how loud or far away the origin node was. Location comes from `peak_level` in the alerts.
- **The magic byte tells our packets apart.** Other devices may share the radio channel; anything without magic `0x5E` is dropped and counted. Watch `bad_magic` in `/health`.
- **Never block the event loop.** The source, the dedup cache and the SSE server share one asyncio loop. A blocking call stalls the source and packets can be missed while it waits; the planned LoRa source has to keep SPI and GPIO waits off the loop.

---

## Development

Follows [CONTRIBUTING](../CONTRIBUTING.md): Python with uv, formatted and linted with Ruff.

```bash
uv sync                  # install dependencies
uv run pytest            # tests
uv run ruff format       # format
uv run ruff check        # lint
```

- **Golden vectors.** `tests/vectors.json` lists packets as hex bytes with their expected fields, and the Python tests decode every one. Firmware should produce exactly these bytes for the same fields, so a vector is the quickest way to check that both sides agree.
- **Changing the wire format** means updating, in one PR: the firmware structs, `protocol.py`, `tests/vectors.json`, the root README's Mesh protocol section and the Supabase migration in `app/`. If old and new nodes can't understand each other, say so in the PR.
- **Changing the event JSON** means updating this README and the ingest in `app/` together. Adding a field is safe; renaming or removing one breaks the ingest.

---

## Open items

- [ ] **Choose the LoRa module** (and so the transceiver chip, frequency plan and HAT pinout). Everything LoRa-specific below waits on it.
- [ ] **Write the LoRa source** (`sources/lora.py`, `--source lora`) as in [Planned: LoRa source](#planned-lora-source), with a fake-driver test like the old BLE source had.
- [ ] **Make the Pi deployable again:** restore `ExecStart` in `deploy/serra-base.service` with `--source lora`, and implement the SPI/group TODO in `deploy/setup-pi.sh`.
- [ ] **Rename `scanner` → `radio`** in `/health` (and `adverts` → a transport-neutral name), together with `app/`. Not done yet so the app's contract doesn't change in this step.
- [ ] **Rename `Advert`** in `sources/__init__.py` to a transport-neutral frame type; decide what replaces `addr`, and add `snr` (an additive change to the capture and the event).
- [ ] **Replay source:** `sources/replay.py` is empty. Planned: `--source replay <file>` replays a `--record` capture with its original timing.
- [ ] **Define the `HEARTBEAT` payload** with firmware. The Supabase schema expects battery percentage and millivolts from it, and the app's packet view proposes `battery_pct` u8 then `millivolts` u16 (3 bytes). Until it's pinned, heartbeats pass through with their bytes in `raw`.
