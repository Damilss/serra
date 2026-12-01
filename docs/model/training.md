# Training

How to reproduce the Serra classifier end to end, what the features are, how the model gets into firmware, and what has to be checked again on the STM32U575 and its PDM capture chain. Page numbers ("p. 13") refer to the research brief, [`docs/research/serra-classifier-and-mcu-selection.pdf`](../research/serra-classifier-and-mcu-selection.pdf).

**Status.** The pipeline (download, dataset build, training, int8 export, thresholds, stream test) works and is unchanged from v0.5. It trains the **legacy v0.5 architecture**. The DS-CNN candidates in [model-selection.md](model-selection.md) are not implemented. The on-board tools (`model/board_test.py`, `model/record.py`, `model/dev_ui.py`, `firmware/tools/classifier_bench`, `firmware/tools/mic_capture`) still target the legacy Pico 2 W and are **to port**. Nothing has run on the STM32U575 yet.

The command-level reference is [`model/README.md`](../../model/README.md). This page is the end-to-end view.

## Contents

1. [Reproduce a model](#reproduce-a-model)
2. [Features](#features)
3. [Training settings](#training-settings)
4. [Export to firmware](#export-to-firmware)
5. [On-board validation](#on-board-validation)
6. [Re-verifying features on the PDM / ADF chain](#re-verifying-features-on-the-pdm--adf-chain)
7. [Recalibration](#recalibration)
8. [Record what you did](#record-what-you-did)

---

## Reproduce a model

Needs [uv](https://docs.astral.sh/uv/), a host C compiler (`cc`, `c++`: Xcode command line tools or `build-essential`) and about 5 GB of downloads. Python 3.11 and TensorFlow (`>=2.18,<2.21`, locked to 2.20.0 in `model/uv.lock`) are installed by `uv sync`.

```sh
cd model
uv sync                    # Python 3.11 + TensorFlow
uv run fetch_mswc.py       # "help" and other speech   (~1.7 GB download)
uv run fetch_sounds.py     # screams and background    (~3.3 GB download)
uv run dataset.py          # audio -> features, data/features/*.npz   (~2 min)
uv run train.py            # train, quantize, test, export             (~13 min)
uv run stream_test.py      # test on a simulated live stream           (~1 min)
```

Then inspect a recording:

```sh
uv run predict.py take.wav         # windows that would raise an alert
uv run predict.py take.wav --all   # every window with its top class and score
```

| Step | Reads | Writes |
|---|---|---|
| `fetch_mswc.py`, `fetch_sounds.py` | Publisher downloads | `model/data/mswc/`, `nonspeech7k/`, `demand/` (git-ignored) |
| `dataset.py` | `model/data/*`, `model/data/recordings/<class>/*.wav` | `model/data/features/{train,dev,test}.npz` |
| `train.py` | The `.npz` files | `model/out/serra.keras`, `serra.tflite`, `report.md`, `thresholds.json`, and `firmware/classifier/model_data.{h,cc}` |
| `stream_test.py` | Test-set sounds, `out/serra.tflite` | `model/out/stream_report.md` |

`model/out/` and `model/data/` are git-ignored. Only `firmware/classifier/model_data.{h,cc}` is committed, so the firmware builds without Python.

Our own recordings go in `model/data/recordings/<class>/` as 16 kHz mono WAV; see [`model/data/README.md`](../../model/data/README.md#our-own-recordings). Until `record.py` is ported, record with any other recorder as 16-bit WAV.

Data sources and their licenses: [weights-and-sources.md](weights-and-sources.md#datasets).

### Reproducibility gaps

- `train.py --seed` seeds Keras and the calibration sample, but GPU and threading non-determinism are not controlled. Two runs can differ by a few points ("help" stream recall moves several points between runs, `model/README.md`).
- There is no dataset manifest yet, so a checkpoint cannot be tied to exact clips. The format is in `model/data/README.md#dataset-manifest` (p. 11).
- The command line, epochs and seed of the legacy v0.5 checkpoint were not recorded (`model/MODEL_CARD.md`).

---

## Features

The model never sees audio. It sees a 49 × 40 image of one second of sound, computed by TFLM's audio microfrontend with the `micro_speech` settings, wrapped in [`firmware/classifier/features.c`](../../firmware/classifier/features.c). `model/features.py` compiles that same C file (plus the vendored microfrontend and KISS FFT) into a host shared library, so training uses the exact code the node runs. There is no second implementation that could drift. **Change anything in `features.c` or `features.h` and the model must be retrained.**

| Parameter | Value | Where |
|---|---|---|
| Sample rate | 16 kHz mono | `FEATURES_SAMPLE_RATE` |
| Window | 30 ms (480 samples) | `FEATURES_WINDOW_MS` |
| Hop | 20 ms (320 samples) | `FEATURES_STEP_MS` |
| Filterbank | 40 channels, 125 Hz to 7,500 Hz | `FEATURES_CHANNELS`, `features_init()` |
| Frames per model input | 49 (one second) | `FEATURES_FRAMES` |
| Noise reduction | `smoothing_bits` 10, `even_smoothing` 0.025, `odd_smoothing` 0.06, `min_signal_remaining` 0.05 | `features_init()` |
| PCAN gain control | on; `strength` 0.95, `offset` 80.0, `gain_bits` 21 | `features_init()` |
| Log scale | on; `scale_shift` 6 | `features_init()` |
| Output scaling | frontend value v (about 0 to 670) → byte `(v × 256 + 333) / 666`, clamped to 255 | `features_process()` |
| Model input | int8: feature byte b goes in as b − 128 | `model_data.h` |

### Mic conversion (before the frontend)

`features_pcm24_to_16()` converts signed 24-bit mic samples to the 16-bit samples the frontend takes:

| Step | Value | Set for |
|---|---|---|
| DC blocker | One-pole high-pass, `DC_SHIFT` 7, corner about 20 Hz at 16 kHz | Any mic |
| Fixed gain | Drop `FEATURES_PCM24_SHIFT` = 6 low bits instead of 8: +12 dB. 16-bit full scale then sits near 108 dB SPL | **The legacy INMP441** (clips at 120 dB SPL). Must be re-checked for the PDM mic |
| Saturation | To `int16` | Any mic |

In training, **24-bit WAV files are treated as raw node-mic audio** and go through this same conversion; 16-bit files are used as they are. That rule assumes the node's samples are signed 24-bit. Re-check it once the ADF output format is known (see [below](#re-verifying-features-on-the-pdm--adf-chain)).

### Why every example has a lead-in

The frontend adapts (noise estimate, per-band gain), and a node is always listening. So `dataset.py` builds each example as 2 s of background lead-in plus 1 s of sound over more background, runs all 3 s through the feature code, and keeps the last second. Some examples put the sound in the lead-in or leave only a sliver in the window and are labelled `background`, so the model sees what a sliding window sees.

### Brief notes on the frontend

- The brief says to keep the frontend fixed during the first model comparison, and to change one frontend or model setting at a time (p. 3).
- BC-ResNet's published results use 40 log-mel bins with a 10 ms frame shift (p. 4); ST's YAMNet-256 uses 64 × 96 log-mel patches (p. 8). Neither matches these features. Trying either means a matched-frontend retrain, or metering the cost of a second frontend (p. 8).

---

## Training settings

What `train.py` does today (legacy v0.5 architecture):

| Setting | Value |
|---|---|
| Architecture | `build_model()`: legacy depthwise-separable CNN, 24,997 parameters. DS-CNN-32 / -48 and the CNN control are planned in [model-selection.md](model-selection.md), not implemented |
| Input scaling for training | Feature bytes / 255 (0 to 1) |
| Optimizer | Adam, cosine-decayed learning rate from 2e-3 |
| Epochs, batch, seed | 40, 128, 0 (`--epochs`, `--batch`, `--seed`) |
| Loss | Sparse categorical cross-entropy, class-balanced weights |
| Augmentation | SpecAugment-style masks: one band of up to 5 channels and one stretch of up to 6 frames per example; plus the mixing, level and offset randomisation in `dataset.py`. Own recordings get 12 augmented copies each in training |
| Quantization | Full-integer PTQ, `TFLITE_BUILTINS_INT8`, int8 input and output, batch size fixed at 1, calibrated on 500 random training examples |
| Scoring | TFLite reference kernels (`BUILTIN_REF`), which matched CMSIS-NN bit for bit on the legacy board |
| Thresholds | Per alert class, the lowest score that keeps dev-set false alerts at or under 0.5% of non-alert windows (`MAX_FALSE_ALERT_RATE`), floor 0.5 |

Gaps against the brief:

- The calibration slice is random, not deliberately weighted to weak events, hard negatives and varied gain (p. 13).
- No QAT path. Needed only if int8 costs an operating point against float on paired events (p. 13); `report.md` does not yet compare int8 and float.
- Splits are grouped only partly. MSWC uses the corpus's own splits; Nonspeech7k is re-split by source recording (a stable 80 / 10 / 10 hash of its "File ID"); DEMAND files are cut by time (70 / 15 / 15); our own recordings are split by file in time order within each class. Nothing groups by speaker, session, site / day and device across sources, as the brief asks (p. 10).

---

## Export to firmware

`train.py` ends with `export_c()`, which writes:

| File | Contents |
|---|---|
| `firmware/classifier/model_data.h` | `SERRA_MODEL_INPUT_FRAMES` (49), `SERRA_MODEL_INPUT_CHANNELS` (40), `SERRA_MODEL_CLASSES` (5), one `SERRA_MODEL_<CLASS>` index per class, `SERRA_MODEL_ALERT_CLASSES` (3), `SERRA_MODEL_THRESHOLDS` (per alert class, 0 to 255) |
| `firmware/classifier/model_data.cc` | `serra_model_data[]`, the `.tflite` flatbuffer as a 16-byte-aligned C array, read in place from flash by TFLM, and `serra_model_data_len` |

Both are generated: do not edit them, retrain instead. Both carry Serra's SPDX header. Commit them together with a new section in [`model/MODEL_CARD.md`](../../model/MODEL_CARD.md).

Before committing a new architecture, check:

1. **The op list.** `firmware/classifier/classifier.cc` registers exactly seven ops in a `MicroMutableOpResolver<7>`: `CONV_2D`, `DEPTHWISE_CONV_2D`, `MAX_POOL_2D`, `AVERAGE_POOL_2D`, `FULLY_CONNECTED`, `SOFTMAX`, `RESHAPE`. A model that needs any other op (for example `MEAN` from `GlobalAveragePooling2D`) fails `classifier_init()` until the resolver changes. Inspect the flatbuffer's ops and versions against the pinned runtime (p. 13).
2. **The arena.** `kArenaBytes` is 48 KB, sized from the legacy model on the Pico 2 W. Re-measure on the STM32U575 (see below).
3. **Input and output quantization.** `model_data.h` documents the scale and zero point. Firmware assumes b − 128 in and (value + 128) / 256 out.

`classifier.cc` itself is carried over from the Pico build and still has a Pico timer call; it is to port.

---

## On-board validation

**To port.** The legacy flow used `firmware/tools/classifier_bench` on the board and `model/board_test.py` on the PC. Both exist but target the Pico 2 W (USB CDC, `picotool`, Raspberry Pi USB VID). What needs to change is listed in [`model/README.md`](../../model/README.md#tools-to-port) and [`firmware/README.md`](../../firmware/README.md). The serial report format stays the same.

What the flow checks (unchanged by the port):

1. Train, then rebuild and flash `classifier_bench` so the board holds the same model as `model/out/serra.tflite`.
2. `uv run board_test.py`. The board reports `init`, `arena <used> <reserved>`, `heap`, four `pattern <n> <5 scores>` lines for fixed test inputs, `infer_us <min> <mean> <max>` and `features_us`. `board_test.py` runs the same four inputs through `out/serra.tflite` with the reference kernels and **expects identical scores**.
3. `uv run board_test.py --listen 30` then prints what the board hears for 30 s.

What the brief adds for the STM32U575 bench (p. 13):

- Feed **fixed raw PCM vectors**, not just fixed feature images, through host and MCU. Compare feature values, quantized inputs, scores, threshold crossings and timestamps.
- Run int8 replay with the shipping frontend and compare local alert IDs against annotations.
- Report model bytes, linker-map flash, peak TFLM arena, static and dynamic SRAM by bank (stacks, PCM / DMA, scratch, radio queues, reserve), clock, compiler and enabled kernels.
- Try 200 ms and 400 ms inference hops in replay; check worst bursts and DMA overrun counters under radio load. The legacy hop is 240 ms (`HOP_FRAMES = 12`, `model/predict.py`).

Bit parity with the host has only been shown on the legacy Pico 2 W (scores identical on four fixed inputs). It must be shown again on the NUCLEO-U575ZI-Q with the TFLM and CMSIS-NN build the STM32 firmware pins.

---

## Re-verifying features on the PDM / ADF chain

The feature code does not change, but its input does: from an I2S INMP441 to a PDM mic (Infineon IM69D128S candidate) decimated in hardware by ADF1, delivered by LPDMA1 into SRAM4. The capture plan is in [`firmware/audio/README.md`](../../firmware/audio/README.md). Before trusting any model on the new chain:

1. **Sample format.** Find what the ADF writes and how it is scaled to the signed 24-bit range `features_pcm24_to_16()` expects. If it is not signed 24-bit in `int32_t`, `FEATURES_PCM24_SHIFT`, the DC blocker and the "24-bit WAV = raw node mic" rule in `dataset.py` change with it, and the model retrains.
2. **Gain.** The +12 dB of `FEATURES_PCM24_SHIFT` was set for the INMP441's full scale. Check it against real calls at a distance through the IM69D128S: quiet calls should not sit a few counts above zero, and close whistles should not saturate.
3. **Frequency response.** The ADF's CIC and decimation filters shape the 125 Hz to 7.5 kHz band the filterbank sees. Record the same reference sounds through both chains and compare the 40-channel frames from `features.c` (`firmware/audio/README.md`).
4. **Continuity.** Log clipping, noise, response and dropped samples with the same mic and fixture (p. 6). Mark sample discontinuities across wakes and radio activity, and validate sample continuity through wake and radio transmission (p. 6).
5. **Host vs MCU.** Feed fixed PCM through host and MCU and compare features, quantized inputs and scores (p. 13).

Then retrain with audio captured through the new mic and enclosure. That data is the single most useful improvement available (p. 10, `model/README.md`).

---

## Recalibration

"Calibration" means three different things here. Each has to be redone at a different time.

| What | When to redo it | How |
|---|---|---|
| **int8 quantization calibration** | Every training run (automatic) | `train.py` passes a representative dataset to the converter. Make it representative of weak events, hard negatives and varied gain (p. 13), and include takes through the new chain once they exist |
| **Alert thresholds** | Every training run; again after the frontend, the data or the event logic changes | `train.py` picks them on the dev set (`out/thresholds.json`, `SERRA_MODEL_THRESHOLDS`). For a production operating point, sweep thresholds and grouping on validation streams and freeze them before scoring the held-out test (p. 12) |
| **Per-node level calibration** (`peak_level` dB offset) | Each new node, and after any change to the mic, gain or enclosure | Method kept from the legacy `listen.c`: a sound level meter reading as target, one offset per node passed to `classifier_init()`. See [`firmware/audio/README.md`](../../firmware/audio/README.md#calibration-method-kept-from-listenc). Node IDs on the STM32U575 differ from the Pico ones, so the table starts empty |

---

## Record what you did

Every checkpoint that reaches `firmware/classifier/model_data.*` gets a section in [`model/MODEL_CARD.md`](../../model/MODEL_CARD.md), from its template: identity and hash, provenance (code, dataset manifest, feature code, converter, ops), host results, on-target results and known limitations. That is the model record the brief asks for (p. 11). Write `unknown` rather than leaving a field out.
