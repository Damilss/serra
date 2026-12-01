# model

Training pipeline for the Serra classifier: the on-device model that tells a **whistle**, a **scream** and a shouted **"help"** apart from ordinary speech and background noise. See the [project README](../README.md#audio-classifier-pipeline) for why these classes, and [docs/architecture/classifier-interface.md](../docs/architecture/classifier-interface.md) for the handoff to firmware.

**Target:** STM32U575 (bring-up on NUCLEO-U575ZI-Q), running the model with TensorFlow Lite Micro and CMSIS-NN kernels, fully int8. The design source for the model choice is the research brief, [docs/research/serra-classifier-and-mcu-selection.pdf](../docs/research/serra-classifier-and-mcu-selection.pdf) (§2, §4, §9, §10, §12).

| Part | Status |
|---|---|
| Features, dataset build, training, int8 export, thresholds, stream test | Works. Unchanged from v0.5 |
| Model that `train.py` builds today | **Legacy v0.5 architecture** (below). Kept as the baseline until DS-CNN-32 is trained |
| DS-CNN-32 / DS-CNN-48, compact CNN control | Not started |
| BC-ResNet-1 challenger | Not started; only if "help" misses its target |
| Recording and on-board test tools (`record.py`, `board_test.py`, `dev_ui.py`) | To port: they still speak the legacy Pico 2 W workflow. See [Tools to port](#tools-to-port) |
| Dataset manifest | Format defined in [data/README.md](data/README.md#dataset-manifest); not generated yet |
| Model card | [MODEL_CARD.md](MODEL_CARD.md) |

---

## Model plan

The plan follows the brief: train our own int8 depthwise-separable CNN at two small widths, with a compact conventional CNN trained on the same data as the control, and let the deployed int8 results decide.

### Lead: DS-CNN-32 and DS-CNN-48

| | |
|---|---|
| Input | 49 × 40 × 1 (49 time steps × 40 frequency bands, one second). Same features as today |
| Stem | 3 × 3 convolution, same padding, stride 2 × 2 (to 25 × 20) |
| Body | Four stride-1 blocks, each a 3 × 3 depthwise convolution then a 1 × 1 pointwise convolution. Width C constant within a trial. Folded batch norm and ReLU |
| Head | Global average pooling, then Dense(5) |
| Kernel weights | 9C + 4(9C + C²) + 5C. That is **5,696** int8 values for C = 32 and **11,616** for C = 48 (biases, pooling and quantization metadata not counted) |
| MACs per window (brief, analytic) | 2,768,160 for C = 32, 5,688,240 for C = 48 |
| Classes | Same five, same order (`config.py`) |

Keep time and frequency as separate axes, so one model can learn the narrow spectral line of a whistle, the broad shape of a scream and the changing spectrum of "help". Keep the frontend fixed for the first comparison. If "help" suffers, check time resolution and context length before making the model wider. Change one setting at a time.

### Control: compact conventional CNN

A small plain-convolution CNN trained on the same features, splits, event logic and threshold procedure. It shows whether the depthwise-separable design actually helps on our data.

### Challenger: BC-ResNet-1 (conditional)

Only if "help" misses its target on the validation streams with DS-CNN. Keep it as a separate head only if the combined design raises event recall at the same false-alert limit and still fits the node's energy budget. The Qualcomm reference implementation is BSD-3-Clause-Clear, which grants no patent license: review rights before anything based on it ships.

### "Byte weights": int8 everywhere

- Full-integer post-training quantization: int8 weights, int8 activations, **int8 input and output**, calibrated on a representative slice of training data (weak events, hard negatives, varied gain). `train.py` already exports this way.
- If int8 conversion costs an operating point compared with float, try quantization-aware training (QAT) or simplify the graph.
- Only layers TFLM runs with CMSIS-NN kernels. Check the flatbuffer's op list and versions against the pinned runtime before flashing.

### Weights: trained by Serra

Every checkpoint is trained here from the data in [data/README.md](data/README.md). No pretrained weights are shipped or fine-tuned. Reference implementations (ARM ML-KWS-for-MCU, MLPerf Tiny, Qualcomm BC-ResNet, ST model zoo) are design references only. Their licenses and the dataset attributions are in [docs/model/weights-and-sources.md](../docs/model/weights-and-sources.md).

---

## Legacy v0.5 model (what `train.py` builds today)

A depthwise-separable CNN: one 5 × 5 convolution (stride 2, 24 channels), four depthwise + pointwise blocks (48, 64, 96, 96 channels, with two max-pools), average pooling, dropout, one dense layer. It uses only `CONV_2D`, `DEPTHWISE_CONV_2D`, `MAX_POOL_2D`, `AVERAGE_POOL_2D`, `RESHAPE`, `FULLY_CONNECTED` and `SOFTMAX`, and is exported with the batch size fixed at 1 (left open, the converter adds three more op types the firmware would have to carry).

It is the model in `firmware/classifier/model_data.{h,cc}` and the baseline DS-CNN-32 has to beat.

**Legacy results.** Third model, trained 2026-11-14 on public datasets, synthetic whistles and our first recordings: 43 takes (about 19 minutes) from two people, in a coffee shop and an indoor room. These were measured on the **legacy hardware (Pico 2 W, INMP441 I2S mic)**. They are not STM32U575 numbers. On-board timing comes from the first model, which has the same architecture.

| | |
|---|---|
| Size | 24,997 parameters, **47 KB** (46,616 bytes) as an int8 `.tflite` |
| On the legacy Pico 2 W | 70.6 ms per inference, 42.9 KB TFLM arena, 0.75 ms of feature code per 20 ms frame |
| Test accuracy (int8, single 1-second windows) | 93.6% |
| Our own held-out takes, events that raised an alert | whistle 15 of 15, scream 29 of 29, "help" 11 of 11 (7 as help, 4 as another alert class). The first model: 15, 14 and 6 |
| Simulated live stream, events caught | whistle 86 of 86, "help" 78 of 98 (80%), scream 81 of 93 (87%) |
| Simulated live stream, false alerts | ordinary speech: 4 of 104 words. Coughs, laughs and crying: 20 of 97 |

Full numbers: `out/report.md` and `out/stream_report.md` after a training run. Read [Known gaps](#known-gaps) before trusting them.

---

## Quick start

```sh
cd model
uv sync                    # Python 3.11 + TensorFlow
uv run fetch_mswc.py       # "help" and other speech   (~1.7 GB download)
uv run fetch_sounds.py     # screams and background    (~3.3 GB download)
uv run dataset.py          # audio -> features, data/features/*.npz   (~2 min)
uv run train.py            # train, quantize, test, export             (~13 min)
uv run stream_test.py      # test on a simulated live stream           (~1 min)
```

`train.py` writes:

| File | What |
|---|---|
| `out/serra.tflite` | The int8 model that ships |
| `out/report.md` | Test-set results for that int8 model: confusion matrix, alerts caught and missed, false alerts |
| `out/thresholds.json` | Minimum score for each alert class |
| `../firmware/classifier/model_data.{h,cc}` | The same model as a C array, with the thresholds and input / output layout as `#define`s. These two are committed, so firmware builds without running any Python |

A host C compiler (`cc`, `c++`) is needed: the pipeline compiles the firmware's feature code for your machine (see below). Xcode command line tools or `build-essential` is enough.

Try the model on any recording:

```sh
uv run predict.py take.wav         # prints the windows that would raise an alert
uv run predict.py take.wav --all   # every window with its top class and score
```

---

## How it works

```
16 kHz audio ──> features (C, shared with firmware) ──> 49 x 40 image ──> small CNN ──> 5 scores
                 30 ms windows every 20 ms,              1 second          int8
                 40 filterbank channels
```

### One feature implementation, used twice

The model doesn't see audio; it sees a 49 × 40 picture of one second of sound (49 time steps, 40 frequency bands from 125 Hz to 7.5 kHz). That picture is computed by TFLM's audio "microfrontend", the `micro_speech` recipe, wrapped in [`firmware/classifier/features.c`](../firmware/classifier/features.c).

`features.py` compiles that same C file into a shared library and calls it from Python. So the features used in training are computed by the code that runs on the node, bit for bit. There is no second, Python implementation that could drift.

`features.c` also holds the mic conversion: signed 24-bit samples lose their DC offset, get a fixed +12 dB of gain and are saturated to 16 bits. That gain was set for the legacy INMP441 and must be re-checked for the PDM mic on the ADF (see [Known gaps](#known-gaps)). 24-bit recordings go through this conversion in training too.

### What a training example is

The feature code adapts to what it has just heard (it tracks the noise floor and evens out loudness per band), and a node is always listening. So every example is built as three seconds: two seconds of background noise as lead-in, then one second of the sound mixed over more of that noise. Features come from the last second. Levels are randomised to cover a call from far away up to a whistle right next to the node, over anything from near silence to a noisy room.

A node also slides its window along a live stream, so it sees more than neatly centred sounds: the moment just after a word ends, or a window that catches only the last sliver of one. A share of examples are built that way and labelled `background`. Without them the first model raised false whistle alerts right after speech stopped.

### Scoring

Scores are computed with TFLite's reference kernels, because those matched the CMSIS-NN kernels on the legacy board bit for bit; the default XNNPACK delegate and the optimized built-in kernels each round slightly differently on some inputs. Bit parity on the STM32U575 has not been checked yet.

Output order is fixed in `config.py`: `whistle, scream, help, other_speech, background`. The first three are alerts; firmware's `class_id` is the index + 1.

### Thresholds

A window raises an alert when an alert class has the top score **and** that score clears the class's threshold. `train.py` picks each threshold on the dev set as the lowest value that keeps false alerts at or under 0.5% of non-alert windows (`MAX_FALSE_ALERT_RATE`), with a floor of 0.5. Lower thresholds catch more calls and raise more false alarms; that constant is the knob.

---

## Data

Sources, licenses, the manifest format and how to add recordings are in [`data/README.md`](data/README.md). In short:

| Class | Comes from |
|---|---|
| `whistle` | **Synthetic** blasts from `synth.py`, until we have real takes |
| `scream` | Nonspeech7k "screaming" |
| `help` | Spoken Words Corpus "help" |
| `other_speech` | Spoken Words Corpus, ~4,000 other words |
| `background` | DEMAND noise; Nonspeech7k coughs, laughs, breathing, crying; synthetic noise and chirps |

**Adding our own recordings** is the single biggest improvement available: drop WAV files into `data/recordings/<class>/` and re-run `dataset.py` and `train.py`. They are weighted up (12 augmented copies each in training) and reported separately in `out/report.md`. The most useful recordings are made with the mic and enclosure the field node will use.

---

## Recording through the mic

Recording through a node is **not available on the STM32U575 yet**: the firmware side (`firmware/tools/mic_capture`) and the PC side (`record.py`, `dev_ui.py`) still target the legacy board. Until they are ported, record with any other recorder as 16-bit, 16 kHz mono WAV (see [data/README.md](data/README.md#our-own-recordings)).

The legacy wiring, build and flash steps are in the v0.5.2 tag: `git show v0.5.2:model/README.md`.

Reading the level meter (still true for any mic): the level depends a lot on the room, because mics pick up low rumble (below ~100 Hz) that the classifier ignores. What matters is that the level moves: a clap or whistle should make the bar jump. A flat 0 or a stuck value means wiring. `CLIPPING` means the sound overloaded the mic itself: move back.

Tips: several short files beat one long one (files, not seconds, are split into train / dev / test). Leave a second of quiet between takes. Vary distance, direction and who is calling.

---

## Files

| File | What | Status |
|---|---|---|
| `config.py` | Class list and paths | Kept |
| `fetch_mswc.py`, `fetch_sounds.py` | Download the datasets | Kept |
| `features.py`, `features_host.c` | Python binding for the firmware's feature code | Kept |
| `synth.py` | Synthetic whistles, chirps and noise | Kept |
| `dataset.py` | Builds `data/features/{train,dev,test}.npz` | Kept |
| `train.py` | Trains, quantizes, tests and exports. Builds the legacy v0.5 architecture | Kept; DS-CNN not started |
| `predict.py` | Runs the int8 model over a recording | Kept |
| `stream_test.py` | Tests the int8 model on a simulated live stream: events caught, false alerts per hour | Kept |
| `record.py` | Records through the mic from a board running `mic_capture` | To port |
| `dev_ui.py` | Browser page: one start/stop button for recording, plus a live test of the classifier on the board. Flashes the firmware it needs | To port |
| `board_test.py` | Reads arena size and timing from a board running `firmware/tools/classifier_bench`, checks its scores against the PC, and prints what it hears live | To port |

`pdm_filter.py` is gone: it designed software decimation filters for a one-bit mic stream on the legacy board. On the STM32U575 the ADF decimates in hardware.

---

## Tools to port

`record.py`, `board_test.py` and `dev_ui.py` are unchanged from v0.5 and only work with the legacy Pico 2 W tools. The serial protocols themselves (`SRA1` audio packets, the `classifier_bench` text report) can stay. What has to change:

| What | Legacy (today) | STM32U575 / NUCLEO-U575ZI-Q |
|---|---|---|
| Finding the port (`record.find_port`, used by all three) | USB VID `0x2E8A` (Raspberry Pi), "No Pico found" messages | ST-LINK virtual COM port, USB VID `0x0483` (STMicroelectronics). Messages say "board" |
| Opening the port | USB CDC: baud rate ignored | UART behind the ST-LINK VCP: set the baud rate the firmware uses (planned 921,600). 16 kHz × 3-byte samples plus headers is about 49 KB/s, which fits |
| Knowing the firmware is running | The port only appears once the firmware has started USB | The VCP exists whenever the ST-LINK is plugged in, whatever runs on the MCU. Detect the firmware from the stream instead (`SRA1` magic for `mic_capture`, the `init` / `arena` banner for `classifier_bench`; `dev_ui.py` already sniffs these) and time out with a clear message |
| Flashing (`dev_ui.py` `_flash`) | `picotool load -x <tool>.uf2 -f`, then wait 3 s for USB to come back | `STM32_Programmer_CLI -c port=SWD -w <tool>.elf -v -rst` (or `.bin` at `0x08000000`). The port does not disappear, so no re-enumeration wait; reopen and resync on the magic |
| Firmware image paths (`dev_ui.py` `FIRMWARE`) | `firmware/tools/<tool>/build/<tool>.uf2` | Wherever the STM32 build puts `mic_capture` and `classifier_bench` (firmware build presets) |
| Sample format (`record.py`) | 24-bit INMP441 samples (`word >> 8`) | Whatever the ADF writes. If it is not signed 24-bit, `features.c`'s conversion and the "24-bit = raw mic" rule in `dataset.py` change with it |
| Names in the UI (`dev_ui.py`) | "Pico" source button | "Board" |

---

## Known gaps

- **The deployed architecture is not built yet.** `train.py` trains the legacy v0.5 model. DS-CNN-32 / -48 and the CNN control are planned (above), not implemented.
- **Every on-board number is from the legacy Pico 2 W with the INMP441.** Nothing has run on the STM32U575 yet: inference time, arena size, flash use and CMSIS-NN bit parity all have to be measured again on the NUCLEO-U575ZI-Q.
- **Features must be re-verified on the PDM / ADF capture chain.** The feature code is unchanged, but its input changes from an I2S INMP441 to a PDM mic (Infineon IM69D128S candidate) decimated by the ADF. The DC removal, the +12 dB gain and `FEATURES_PCM24_SHIFT` in `features.c` were set for the INMP441 and must be checked against real calls at a distance on the new chain: feed fixed PCM through host and MCU and compare features, quantized inputs and scores.
- **Our own takes are few, from one session, and through the legacy mic.** Two voices, one whistle, mostly one distance; the held-out takes share all of that with the training takes, so the real-take numbers above are optimistic. Whistles are the thinnest: 4 takes, the rest synthetic. Takes through the new mic and enclosure are needed.
- **Screams and shouted "help" blur into each other** in both directions (some takes contain both). Either way an alert is raised; only the class label is affected.
- **False alerts rose with the third model**: 39 in the 30-minute stream test against 27 for the first. It leans toward calling loud voices a scream (threshold 0.72, was 0.84).
- **"help" is read, not shouted.** The corpus clips are people reading the word. Its threshold had to go to 0.96 to keep ordinary speech quiet, which costs recall on those clips: 80% of events in the stream test (the first model got 86%; this number moves several points between training runs). Our own shouted takes do much better.
- **Crying and laughing set off `scream`.** About one in five such sounds raised an alert in the stream test. There are only ~590 scream clips, and loud crying is close to screaming. More scream data, and a decision on whether crying *should* alert, are open.
- **The logic around the model is tuned on synthetic audio only** (wake trigger level, grouping windows into one event, blast counting). On the legacy board in a noisy coffee shop the wake trigger was open 86% of the time and the first model raised false `scream` alerts on the chatter.
- **No dataset manifest yet.** The format is in [data/README.md](data/README.md#dataset-manifest); nothing generates `model/manifest.csv` yet.
- **Small scream test set** (42 clips), so the scream numbers move a few points between runs.
