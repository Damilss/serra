# Receiving packets on the laptop

How to see decoded Serranet packets on the laptop: today from the simulator, and later from the Pi 5 base station over USB. The full event contract is in [`base-station/README.md`](../base-station/README.md#output-event-stream).

> **Status.** The only working source today is the simulator (`--source sim`). The Pi will receive the nodes through an SPI LoRa HAT, but **the LoRa source and the module are not built or chosen yet**, so the Pi's `serra-base.service` isn't deployable. Everything on this page works against the simulator; the Pi-specific parts describe the planned setup.

```
sensor nodes ─LoRa─▶ SPI LoRa HAT ─▶ Pi 5 (serra-base) ══USB-C══▶ laptop
  (planned)          (module TBD)    10.12.194.1:8080             10.12.194.x
                                     GET /events (SSE)
                                     GET /health

today:  laptop: serra-base --source sim  →  localhost:8080
```

In the commands below, `$BASE` is where `serra-base` is answering:

```bash
BASE=http://localhost:8080        # simulator on the laptop (works today)
BASE=http://10.12.194.1:8080      # Pi over USB (once the LoRa source exists)
```

---

## Start the simulator (no hardware)

```bash
cd base-station
uv sync                              # once
uv run serra-base --source sim       # in one terminal
```

The simulator invents three nodes (`0x1C4E`, `0x2A10`, `0x3B7F`) and sends an alert every 2 s (`--interval`), each heard over 2–4 paths, with an occasional heartbeat or bad-magic packet. `--seed 42` makes it repeatable. Add `--record captures/sim.ndjson` to keep every raw packet.

## Connect to the Pi (planned)

Once the LoRa source exists:

- The Pi has been set up once ([Pi setup](../base-station/README.md#pi-setup)): gadget mode is on and `serra-base.service` is installed.
- The Pi's USB-C port is connected to the laptop, through a powered hub if the laptop port can't power the Pi.
- After boot, the laptop has a USB Ethernet adapter with an address in `10.12.194.0/28`:

  ```bash
  ifconfig | grep 10.12.194     # macOS: e.g. "inet 10.12.194.5 netmask 0xfffffff0"
  ```

  No address means the link isn't up yet. Check the cable and hub, and that the Pi has finished booting.

The USB link itself (gadget mode, addresses) is independent of the radio and can be checked now with `--source sim` running on the Pi by hand.

---

## 1. Check the decoder is up

```bash
curl $BASE/health
```

```json
{"version": "0.3.0", "run_id": "6f1c2a", "source": "sim", "scanner": "up", "magic": 94,
 "uptime_s": 812, "clients": 1,
 "counts": {"adverts": 4210, "packets": 57, "duplicates": 112, "bad_magic": 3, "too_short": 0, "unknown_type": 0}}
```

- `source` is `sim` today (`lora` once it exists).
- `scanner` is `up`, `starting` or `down`. It's always `up` with the simulator. The name is left over from the BLE scanner; renaming it is an open item in `base-station/`.
- `counts.adverts` is every raw packet the source handed over (also a BLE-era name); `counts.packets` is what was decoded and sent out on `/events`.
- There is no `company_id` any more: it went with BLE in 0.3.0.

| You see | It means |
|---|---|
| Connection refused or timeout | Nothing is listening at `$BASE`: the simulator isn't running, or (Pi) the link is down or the service isn't running. See [Troubleshooting](#troubleshooting) |
| `"scanner": "down"` | The source failed (for the LoRa source: radio missing or not responding). serra-base keeps running and retries every 5 s |
| `adverts` goes up, `packets` doesn't | Packets arrive but are dropped: look at `duplicates`, `bad_magic`, `too_short`, `unknown_type` |
| `bad_magic` goes up | Something on the same channel isn't sending Serranet packets, or the firmware's magic byte differs from `0x5E` (the simulator sends a few on purpose) |

## 2. Watch packets live

```bash
curl -N $BASE/events
```

Each decoded packet prints as one SSE message:

```
id: 6367eb:24
event: packet
data: {"run_id":"6367eb","seq":24,"t_ms":7125567,"rssi":-56,"raw":"5e160bffff81c5040101f7fc03fa2f700002","magic":94,"src":2838,"node_id":2838,"node_hex":"0x0B16","dst":65535,"msg_id":50561,"ttl":4,"hops":0,"type":"ALERT","alert":{"class":"whistle","confidence":0.9686,"peak_level":1020,"peak_db":102.0,"timestamp":7352314,"blast_count":2}}
```

- `raw` is the 18-byte Serranet packet; [`architecture/packet-format.md`](architecture/packet-format.md#example) decodes this one byte by byte.
- `node_id` is the node that heard the sound. It matches `nodes.node_id` in Supabase, and a relayed packet (`hops` > 0) still carries the origin's ID. `node_hex` is the same ID in hex, as a node prints it at boot.
- `rssi` is the signal strength of the last hop, in dBm.
- `-N` turns off curl's buffering. Without it, events show up late or in batches.
- The stream opens with `retry: 2000`. A `: ping` line after 15 s with no events means the connection is alive and nothing new has been decoded.
- Without `Last-Event-ID`, you get **live events only**, nothing from before you connected.

To print only the JSON:

```bash
curl -sN $BASE/events | sed -n 's/^data: //p'
```

Add `| jq .` to pretty-print, or `| jq -c '{node_hex, hops, class: .alert.class, peak_db: .alert.peak_db, rssi}'` for one short line per packet.

## 3. See packets from before you connected

`serra-base` keeps its last 1,000 events. Send a `Last-Event-ID` from a different run and you get the whole buffer, then the live stream:

```bash
curl -N -H 'Last-Event-ID: none:0' $BASE/events
```

To pick up after a packet you already have, send that packet's `id:` instead, e.g. `-H 'Last-Event-ID: 6367eb:24'`.

## 4. Watch the log

The simulator logs to the terminal it runs in: one JSON event per line on stdout, counters on stderr. On the Pi (planned):

```bash
ssh <user>@10.12.194.1 journalctl -u serra-base -f
```

That shows the counters, the source going up or down, and errors. The planned service also records every raw packet to `base-station/captures/` on the Pi.

---

## Troubleshooting

| Problem | Try |
|---|---|
| `curl localhost:8080` is refused | Start the simulator (`uv run serra-base --source sim` in `base-station/`) |
| `serra-base` exits with code 2 | Port 8080 is taken: another `serra-base` (or, on the Pi, the service) is already running. Stop it first, or use `--port` |
| No `10.12.194.x` address on the laptop (Pi) | Reconnect the cable, use a powered hub, wait for the boot to finish. On the Pi, `vcgencmd get_throttled` should print `throttled=0x0` |
| Link up, but `curl` to the Pi is refused | The service isn't running: `ssh <user>@10.12.194.1 sudo systemctl status serra-base` |
| `/health` works but no new events | Simulator: check its terminal for errors. Pi (planned): check that a node is powered and in range, and watch `adverts` in `/health` while you trigger it |
| One event, then nothing while the node keeps sending | Expected: the same bytes from the same sender are one packet. A new event needs a new `msg_id` |
| `"source": "sim"` when you expected the Pi | Something is answering on `localhost`. Use `10.12.194.1` for the Pi |

## History

The end-to-end path (nodes → Pi → laptop) was last verified on 2026-11-14 with the Pico 2 W / BLE prototype: three nodes heard directly and over one-hop relays, about 100 dB whistles and screams, decoded on the Pi and read on the laptop over USB. That record is in this page's earlier version (`git show 72233f4:docs/receiving-packets-on-laptop.md`); the software-only base-station reports from the same day are in [`archive/pico-2w/reports/base-station/`](archive/pico-2w/reports/base-station/). Nothing on this page has been verified with LoRa.
