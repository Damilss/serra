# Model selection

Which classifier Serra trains, in what order the candidates are benched, and how a winner is picked. The source for every decision here is the research brief, [`docs/research/serra-classifier-and-mcu-selection.pdf`](../research/serra-classifier-and-mcu-selection.pdf). Page numbers below ("p. 3") are the brief's own page numbers.

**Status: not implemented yet.** No candidate in this document has been trained. `model/train.py` still builds the **legacy v0.5 architecture** (5 × 5 stem, 48 / 64 / 96 / 96 channels), and that model is what `firmware/classifier/model_data.*` holds today. It was only ever measured on the legacy Pico 2 W. It is the baseline the candidates below have to beat. See [`model/README.md`](../../model/README.md) and [`model/MODEL_CARD.md`](../../model/MODEL_CARD.md).

Related: [weights-and-sources.md](weights-and-sources.md) covers where weights and data come from and their licenses. [training.md](training.md) covers how to reproduce a model and get it onto the board.

## Contents

1. [Task and constraints](#task-and-constraints)
2. [Lead: DS-CNN-32 and DS-CNN-48](#lead-ds-cnn-32-and-ds-cnn-48)
3. [Control: compact conventional CNN](#control-compact-conventional-cnn)
4. [Challenger: BC-ResNet-1 (conditional)](#challenger-bc-resnet-1-conditional)
5. [Other candidates](#other-candidates)
6. ["Byte weights": what int8 means here](#byte-weights-what-int8-means-here)
7. [Bench order](#bench-order)
8. [Evaluation](#evaluation)
9. [Memory reporting](#memory-reporting)
10. [Choosing after testing](#choosing-after-testing)

---

## Task and constraints

| | |
|---|---|
| Classes | Five outputs, fixed order (`model/config.py`): `whistle`, `scream`, `help`, `other_speech`, `background`. The first three raise alerts (p. 3, p. 10) |
| Input | One second of 16 kHz audio as a 49 × 40 feature image: 49 frames, 40 filterbank channels from the TFLM microfrontend. 30 ms windows every 20 ms. Unchanged from v0.5 (see [training.md](training.md#features)) |
| Target | STM32U575 (Cortex-M33, 160 MHz, up to 2 MB flash, 786 KB SRAM), brought up on NUCLEO-U575ZI-Q (p. 6) |
| Runtime | TensorFlow Lite Micro with CMSIS-NN kernels, full int8 (p. 11, p. 13) |
| Capture | PDM mic (Infineon IM69D128S candidate) on ADF1 + LPDMA1 into SRAM4. SRAM4 is 16 KiB, which holds about 0.51 s of 16-bit PCM, so the model and its arena live in main SRAM, not SRAM4 (p. 6) |
| Working hypothesis | One shared int8 model for all three alert classes, unless a class-specific model closes a measured gap within the same node budget (p. 2) |

Detection quality and power are joint top priorities (p. 2). A model is judged by per-class **event recall at a fixed false-alert rate** and by measured whole-node energy, not by clip accuracy on a public benchmark (p. 1, p. 4).

---

## Lead: DS-CNN-32 and DS-CNN-48

A depthwise-separable CNN (DS-CNN) trained by Serra at two widths (p. 3). A depthwise-separable block runs a small filter on each channel separately, then mixes channels with a 1 × 1 convolution. That makes it cheap to scale width while staying on well-optimized embedded kernels (p. 3). Time and frequency stay separate axes, so one model can learn the narrow spectral line of a whistle, the broad shape of a scream and the changing spectrum of "help" (p. 3).

This is an independent Serra design inspired by the DS-CNN literature (Hello Edge, MLPerf Tiny), not a copy of either (p. 3).

### Architecture

| Layer | Shape and settings |
|---|---|
| Input | 49 × 40 × 1, int8 |
| Stem | 3 × 3 convolution, same padding, stride 2 × 2, width C. Output 25 × 20 × C |
| Body | Four stride-1 blocks. Each is a 3 × 3 depthwise convolution then a 1 × 1 pointwise convolution, width C. Constant C within a trial |
| Normalization and activation | Batch norm folded into the convolutions, ReLU |
| Head | Global average pooling, then Dense(5) |
| Width | C = 32 (DS-CNN-32) and C = 48 (DS-CNN-48) |

(p. 3)

### Size and compute (analytic)

Kernel weights for width C:

```
weights = 9C            (stem: 3 x 3 x 1 x C)
        + 4 (9C + C^2)  (four blocks: 3 x 3 depthwise + 1 x 1 pointwise C x C)
        + 5C            (dense: C x 5)
```

All convolutions run at 25 × 20 = 500 spatial positions (p. 3).

| | DS-CNN-32 | DS-CNN-48 |
|---|---:|---:|
| Stem weights (9C) | 288 | 432 |
| Block weights (4 × (9C + C²)) | 5,248 | 10,944 |
| Dense weights (5C) | 160 | 240 |
| **Kernel weights, int8 values (bytes)** | **5,696** | **11,616** |
| Stem MACs (500 × 9C) | 144,000 | 216,000 |
| Block MACs (4 × 500 × (9C + C²)) | 2,624,000 | 5,472,000 |
| Dense MACs (5C) | 160 | 240 |
| **Conv + dense MACs per window** | **2,768,160** | **5,688,240** |
| **Largest single int8 activation (25 × 20 × C)** | **16,000 bytes** | **24,000 bytes** |

The bold rows match the brief's table (p. 3). The breakdown rows are the same formula split by layer.

What these numbers leave out (p. 3): biases, pooling, the feature frontend, quantization metadata and runtime buffers. One large activation is not the arena size: a block's input and output activations are live at the same time, so by our own arithmetic the arena needs at least about twice the largest activation, plus scratch. The real number comes from TFLM on the board (see [Memory reporting](#memory-reporting)).

For comparison, the legacy v0.5 model has 24,997 parameters, a 46,616-byte `.tflite` and used 42.9 KB of a 48 KB arena on the legacy Pico 2 W (`model/MODEL_CARD.md`).

### Operator set

Built the way `train.py` builds the legacy model (global average pooling as a full-size `AveragePooling2D` plus `Reshape`, batch size fixed at 1), the DS-CNN needs `CONV_2D`, `DEPTHWISE_CONV_2D`, `AVERAGE_POOL_2D`, `RESHAPE`, `FULLY_CONNECTED` and `SOFTMAX`. That is a subset of the seven ops `firmware/classifier/classifier.cc` registers today. Keras's `GlobalAveragePooling2D` would convert to `MEAN` instead, which the current op resolver does not register. Check the converted flatbuffer's op list either way (p. 13).

### First tuning decision

Keep the frontend fixed for the first comparison. If "help" suffers, check whether time resolution or context length is the cause before making the model wider. Change one frontend or model setting at a time (p. 3).

---

## Control: compact conventional CNN

A small plain-convolution CNN trained on the **same** audio, features, splits, event logic and threshold procedure as the DS-CNN (p. 3). It answers one question: does the depthwise-separable design help on Serra's data, or would a conventional CNN of similar cost do as well?

- Architecture: not specified yet. It should stay inside the same int8 operator set as the DS-CNN, so the comparison is about architecture and not about runtime support.
- The legacy v0.5 checkpoint is kept as a second reference. The brief suggests recovering the old checkpoint and frontend for host replay where provenance allows, and retraining a compact control on the current split for a fair comparison (p. 3).
- Status: not started.

---

## Challenger: BC-ResNet-1 (conditional)

Broadcasted residual learning (Kim et al., Interspeech 2021). Reported 96.6% (Speech Commands v1) and 96.9% (v2) mean top-1 over five seeds, with 9.2k parameters and 3.1M multiplies (p. 4).

**Adopt only if "help" misses its target** on the validation streams with the DS-CNN. Keep it as a separate keyword head only if the combined design improves event recall at the same false-alert limit and the energy still fits (p. 5, p. 8). Try it on the leading board before changing hardware (p. 8).

Risks to check before trusting a result:

| Risk | Detail |
|---|---|
| Frontend mismatch | The paper uses 40 log-mel bins with a **10 ms** frame shift (p. 4). Serra's frontend is the TFLM microfrontend with a **20 ms** hop, 49 frames per second, with noise reduction and PCAN gain control. Published BC-ResNet numbers do not transfer to our features. Test a matched-frontend model first (p. 5). If it needs a 10 ms hop or more context, that doubles feature work and changes the input shape, and those costs must be metered too (p. 8) |
| Frequency pooling and whistles | Inside each block, BC-ResNet averages over frequency to run its temporal convolution, then broadcasts the result back. Frequency pooling can weaken the narrowband cue a whistle depends on (p. 5) |
| int8 operator coverage | BC-ResNet can add broadcast, pooling, normalization and dilation paths (p. 13). Each must convert to full int8 and dispatch to a supported TFLM kernel on the pinned runtime. Check the flatbuffer ops and versions and the actual kernel dispatch, and whether each op has a CMSIS-NN kernel or falls back to a reference kernel |
| No published MCU numbers | The paper does not establish an int8 Cortex-M arena or power (p. 4). One independent RP2350 study measured BC-ResNet at 92.73%, 101.97 KB and 501.9 ms, against DS-CNN at 93.13%, 46.15 KB and 311.3 ms on the same 25-keyword task. That is evidence about deployment behaviour, not a ranking for Serra (p. 4) |
| Rights | The Qualcomm reference implementation is BSD-3-Clause-Clear, which grants no patent rights. Reimplement from the paper and train our own weights. Review rights before anything based on it ships (p. 11, [weights-and-sources.md](weights-and-sources.md)) |

Status: not started.

---

## Other candidates

Each extra experiment should answer a specific failure seen on Serra's validation streams (p. 5).

| Candidate | Role | When to try it | Notes |
|---|---|---|---|
| **YAMNet-256** (ST model zoo) | Transfer-learning option for non-speech events | If scream or whistle recall is still poor after field data improves (p. 5, p. 8) | Distinct small model: about 130k parameters, 64 × 96 log-mel patches. ST reports 94.9% clip accuracy on ESC-10; 279.99 ms on CPU on its U585 board at 160 MHz; 131.53 ms with HSP and 471.67 ms on CPU on the U3C5, with HSP report totals of 101.62 kB RAM and 153.68 kB flash (STEdgeAI Core 4.0). These exclude Serra's capture and workload, and the public heads do not target Serra's classes (p. 8). It needs a different frontend (64 log-mel bins, 10 ms hop) from ours. Train a Serra head and compare against the shared DS-CNN. Recheck checkpoint and tool rights first (p. 8, p. 11) |
| **1D temporal DS-CNN** | Streaming challenger | If meeting the inference cadence with overlapping windows costs too much energy (p. 5) | Causal updates reuse state, so overlapping windows repeat less work. Measure state RAM, sample-gap resets, warm-up and peak workload (p. 5) |
| **MicroNet-KWS-S** | Reference design | If the lead families still miss quality under the memory ceiling and a suitably licensed, reproducible implementation exists (p. 5) | 95.3% top-1; 102 KB model flash, 53.2 KB model SRAM, 109 ms on STM32F746ZG; compiled benchmark binary 191 KB (p. 4). Search setup and system differ from continuous listening |
| **Tone detector** | Whistle-only control | Run on the same whistle trials and bird-heavy negatives (p. 5) | Spectral peak prominence, harmonic structure, duration and blast spacing. A cheap comparison for whistles. Define policies for single blasts and repeated patterns. Keeps no claim on scream or speech (p. 5) |
| Full YAMNet, AST | Offline only, never on the node | For reviewing and enriching training data, or teacher experiments (p. 5) | Full YAMNet: 521 AudioSet labels, a 4.05 MB community int8 export, above the 2 MB flash. AST: 86.6M parameters. Any lift must show up in the same held-out Serra int8 results. Neither has a lexical "help" label (p. 5) |

The brief's other hardware pairings (STM32U3C5, Apollo510, Alif E1C) are MCU questions, not model questions (p. 6 to p. 8). This migration targets the STM32U575 only.

---

## "Byte weights": what int8 means here

"Byte weights" means every value the node stores or computes for the model is one byte:

- **Full-integer post-training quantization (PTQ).** int8 weights and int8 activations, with int8 bias scales handled by the converter (int32 biases, as TFLite full-integer models use).
- **int8 input and output.** Feature byte b goes in as b − 128. Score = (value + 128) / 256 (`model/MODEL_CARD.md`).
- **Calibrated** on a representative slice of training data that includes weak events, hard negatives and varied gain (p. 13). Today `train.py` calibrates on 500 random training examples; making that slice deliberately representative is still to do.
- **QAT only if needed.** If int8 conversion costs an operating point compared with float on paired events, try quantization-aware training or simplify the graph (p. 13).
- **Only ops TFLM runs with CMSIS-NN kernels**, checked in the flatbuffer against the pinned runtime before flashing (p. 13).

`train.py` already exports this way (`TFLITE_BUILTINS_INT8`, int8 input and output types, batch size fixed at 1).

---

## Bench order

Vary one thing at a time (model, backend, capture policy) so a measured difference has an explanation (p. 8).

| Step | What | Decision it enables | Status |
|---|---|---|---|
| 1 | Freeze the replay splits (p. 14) | A fair comparison | Not started |
| 2 | Train DS-CNN-32, DS-CNN-48 and the compact CNN control on the same data (p. 14) | Host results at a fixed false-alert rate | Not started |
| 3 | STM32U575 + DS-CNN-32 on NUCLEO-U575ZI-Q, TFLM + CMSIS-NN. Same mic and detector through all variants (p. 8) | Quality, active energy, continuous-listen current | Not started (firmware build and `classifier_bench` to port) |
| 4 | Same board, CNN control and DS-CNN-48 (p. 8) | Whether the wider model improves a weak class enough to justify its cost | Not started |
| 5 | BC-ResNet-1, if "help" sets the quality limit (p. 8) | Whether a speech head is worth its extra cost | Conditional |
| 6 | YAMNet-256 head, if scream or whistle is still weak (p. 8) | Whether better non-speech recall pays for the frontend, memory and inference cost | Conditional |

The brief also recommends running the same DS-CNN-32 on STM32U3C5 as a second bench (p. 8, p. 14). That is an MCU decision outside this migration.

With identical digital inputs, verify score and decision parity across runtimes before looking at live audio (p. 8).

---

## Evaluation

The primary endpoint is continuous-stream evaluation: run labelled streams as the node hears them, with thresholds, aggregation and matching rules frozen before scoring the held-out test (p. 12).

### Matching

- Match alerts one-to-one to events, per node and per class, within a predeclared window around the event's onset and end. Use the full pattern window for repeated blasts (p. 12).
- Group repeated windows and retries with a fixed rule. A wrong class counts as a miss **and** an unmatched alert in the predicted class. Report repeated raw triggers (p. 12).

### Metrics

| Metric | Definition (p. 12) |
|---|---|
| Recall by class | Correctly matched events ÷ annotated events. Report counts, intervals, and slices by distance, noise, site, speaker or whistle group |
| False alerts per node-hour | Unmatched distinct alerts during negative exposure ÷ valid listening node-hours. Also report false alarms and class confusion on positive streams |
| Gate and coverage | Events admitted to inference ÷ annotated events. Events missed during a capture gap count against the whole system |
| Alert delivery and timing | Local alerts that arrive and display correctly ÷ eligible local alerts. Median and upper-tail latency |

Sweep thresholds and one common grouping policy on validation data. Keep the full recall-versus-false-alert curves and the chosen operating point. Compare int8 and float on paired events. Estimate uncertainty by resampling original recording groups or site-days (p. 12).

### Sample size

- **Recall: Wilson intervals.** 57 detections in 60 independent events is 95% observed recall with a 95% Wilson interval of about 86.3% to 98.3% (p. 12). Small event counts give wide intervals; report them.
- **False alerts: zero-event Poisson bound.** With zero false alerts in T node-hours, the one-sided 95% upper bound is −ln(0.05) / T ≈ 3 / T. Showing a rate below **0.01 false alerts per node-hour** therefore needs about **300 clean node-hours** even with no alerts (p. 12). Spread that exposure across sites and days.
- For scale: at 0.01 per node-hour, 20 continuously listening nodes produce about 4.8 local false alerts per day before grouping. The acceptable network rate is an operator decision (p. 12).

### What exists today

`model/stream_test.py` lays held-out test sounds over background noise in a simulated stream (30 minutes by default) and reports events caught and false alerts per hour. That is a start, but it is synthetic, far short of 300 node-hours, and reports no intervals. A real labelled-stream harness is not started.

---

## Memory reporting

Report, per checkpoint and per firmware build (p. 13):

- model bytes (the `.tflite` flatbuffer);
- linker-map flash;
- peak TFLM arena used, and the reservation;
- static and dynamic SRAM, including stacks, PCM / DMA buffers, scratch, radio queues and firmware reserve;
- memory by bank (SRAM1 to SRAM4), clock, compiler and enabled kernels.

Also try 200 ms and 400 ms inference hops in replay, then check the worst bursts and DMA overrun counters under radio load (p. 13). The legacy pipeline infers every 240 ms (`HOP_FRAMES = 12` in `model/predict.py`).

These fields go into the checkpoint's section of [`model/MODEL_CARD.md`](../../model/MODEL_CARD.md).

---

## Choosing after testing

1. Drop any pairing that misses an agreed quality floor, runtime limit, memory margin or rights gate (p. 14).
2. Among the rest, find the Pareto frontier: no other option improves per-class recall or battery-side energy without making another measure worse, at the same false-alert rate (p. 14).
3. Decide the acceptable quality trade-off before choosing among those. Break ties on firmware simplicity and supply (p. 14).
4. Fix capture-gate losses before changing model size (p. 14).

Open: the per-class recall floor, the allowable false-alert rate, the confirmation window and the whistle pattern policy have not been agreed yet (p. 2, p. 14).
