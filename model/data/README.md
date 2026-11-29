# Training data

Nothing in this folder is committed except this file. Everything can be re-created:

```sh
cd model
uv run fetch_mswc.py      # "help" + other speech, ~1.7 GB download, ~0.5 GB kept
uv run fetch_sounds.py    # screams + background noise, ~3.3 GB download, ~2.7 GB kept
```

## Sources and licenses

| Folder | Dataset | Used for | License |
|---|---|---|---|
| `mswc/` | [Multilingual Spoken Words Corpus](https://mlcommons.org/datasets/multilingual-spoken-words/) (MLCommons), English, via its [Hugging Face mirror](https://huggingface.co/datasets/MLCommons/ml_spoken_words). Six of the 112 shards: the three that contain "help", plus three more for variety | `help`, `other_speech` | CC-BY 4.0 |
| `nonspeech7k/` | [Nonspeech7k](https://zenodo.org/records/6967442) (Rashid, Li, Du) | "screaming" → `scream`; breath, cough, crying, laugh, sneeze, yawn → `background` | CC-BY 4.0 |
| `demand/` | [DEMAND](https://zenodo.org/records/1227121) (Thiemann, Ito, Vincent): park, field, river, traffic, town square, living room, office, meeting room, hallway, cafeteria. Channel 1 of the 16 kHz version | background noise mixed under every example, and `background` on its own | CC-BY 4.0 |
| (none) | Synthetic whistles, chirps and coloured noise from `synth.py` | `whistle`, `background` | ours |

All three are CC-BY: credit them wherever the model is published.

## Dataset manifest

**Status: format defined, not generated yet.** Every clip that goes into a shipped model needs a row, so the build can be reproduced and its rights checked (brief §10). Clips with unclear or incompatible terms stay out of the production manifest.

One row per source clip (before cutting, mixing or augmenting), as CSV with a header row. It is planned to live at `model/manifest.csv`, outside this git-ignored folder, so it is committed with the model it describes. Examples below are illustrative:

| Field | What | Example |
|---|---|---|
| `clip_id` | Stable ID, unique across sources: `<source>/<path inside the source>` | `nonspeech7k/train/scream_0042.wav` |
| `source_url` | Where the original file came from (dataset record or file URL; for our own takes, the session ID) | `https://zenodo.org/records/6967442` |
| `author` | Author or contributor as the dataset gives it; for our takes, the session's speaker or whistle ID (not a name) | `Rashid, Li, Du` |
| `license` | SPDX ID, or the dataset's own terms | `CC-BY-4.0` |
| `sha256` | SHA-256 of the original file's bytes, 64 hex digits | `9f86d081...` |
| `class` | Serra class the clip feeds | `scream` |
| `split` | `train`, `dev` or `test` | `test` |
| `consent` | For our own recordings: the consent or collection terms it was recorded under; empty for public datasets | `field-2026-11` |

Rules:

- `sha256` is of the file as downloaded or recorded, so a changed upstream file shows up as a mismatch.
- Group by speaker, session, site / day and original recording before splitting, so one voice or session never lands on both sides.
- The model card records which manifest (by its own SHA-256) a checkpoint was trained on.

## Our own recordings

`record.py` saves takes here, but it still targets the legacy board and is waiting to be ported (see [the model README](../README.md#recording-through-the-mic)). Files from any other recorder work: put takes in `recordings/<class>/`, where `<class>` is `whistle`, `scream`, `help`, `other_speech` or `background`:

```
data/recordings/
├── whistle/2026-11-14-fox40-5m.wav
├── help/sam-across-room.wav
└── background/demo-room.wav
```

- **Format:** WAV, mono, 16 kHz. A file can be any length and hold many takes; `dataset.py` cuts it up (one window per burst of sound for whistle / scream / help, the whole file for background).
- **24-bit files are treated as raw node-mic audio** (signed 24-bit samples, as the legacy INMP441 node read them, `word >> 8`) and go through the same DC-removal and gain code the firmware runs. That rule and the gain must be re-checked once the STM32U575 PDM / ADF capture exists. **16-bit files** (a laptop or phone mic) are used as they are.
- Leave a second or two of quiet between takes, and a few seconds of room tone at the start.
- Files, not seconds, are assigned to train / dev / test: within each class, in time order, every third-of-five take is test and every fifth is dev. So record several files per class; a class needs at least three before it has a test take. One file per person or per session is a good unit: it keeps one voice from landing on both sides.
- Get consent before recording anyone ([CONTRIBUTING](../../CONTRIBUTING.md#data-and-recordings)).

Then rebuild: `uv run dataset.py && uv run train.py`.
