# Classifier interface

The contract between the model side (`model/`) and the node firmware: the C API firmware calls, the shape of the model's input and output, and the feature settings both sides must share. The Pico-era version of this page, with the INMP441 wiring and the RP2350 measurements, is archived at [`../archive/pico-2w/classifier-interface.md`](../archive/pico-2w/classifier-interface.md).

> **Status.** The C API below exists in [`firmware/classifier/classifier.h`](../../firmware/classifier/classifier.h) and is unchanged from the Pico build. The implementation (`classifier.cc`) is "to port": only its timer call changes (`time_us_32()` → `platform_time_us()`). It hasn't been built for the STM32U575 yet. The model in the tree is the **legacy v0.5 model**; see [Model status](#model-status).

---

## C API

The firmware sees a plain C header. TFLM and the model's tensors stay inside `classifier.cc` (C++). Call everything from the superloop; nothing blocks, and `classifier_poll()` runs at most one inference per call.

```c
typedef struct {
	uint8_t class_id;    /* alert_class_t: CLASS_WHISTLE = 1, CLASS_SCREAM = 2, CLASS_HELP = 3 */
	uint8_t confidence;  /* 0-255: the model's best score for that class during the event */
	int16_t peak_level;  /* tenths of a dB: loudest moment in dBFS + calibration offset */
	uint8_t blast_count; /* whistles: blasts heard in the event (3 = distress); otherwise 0 */
} classifier_result_t;

bool classifier_init(int16_t calib_offset_db_x10);         /* once at boot; false = model failed to load */
void classifier_push(const int32_t *samples24, size_t n);  /* feed 16 kHz signed 24-bit samples */
bool classifier_poll(classifier_result_t *out);            /* call often; true once per detected event */
```

| Function | Contract |
|---|---|
| `classifier_init(calib_offset_db_x10)` | Loads the model and resets all state. The offset (tenths of a dB) is this node's calibration, added to every `peak_level`. Returns false if the model can't load (wrong format, arena too small, no heap for the feature tables). **The node then carries on as a relay only.** |
| `classifier_push(samples24, n)` | 16 kHz mono, signed 24-bit samples in `int32_t` (full scale ±2^23). Computes features as it goes; doesn't run the model. On the STM32U575 the samples come from `audio_in_read()` ([`firmware/audio/README.md`](../../firmware/audio/README.md)). |
| `classifier_poll(out)` | Runs the model when ~240 ms of new audio has arrived **and** the audio is loud enough (the wake trigger). Returns true once per event, when the event ends (about 1.5 s after the sound stops), so `peak_level` and `blast_count` cover all of it. A sound that keeps going is reported every ~3 s (whistles: ~8 s). |

Measurement and test hooks, not needed by the node firmware:

| Function | Use |
|---|---|
| `classifier_get_stats(classifier_stats_t *out)` | Arena size and use, inference and window counts, last inference time (µs), latest 5 scores, latest 240 ms level |
| `classifier_infer_features(const uint8_t *features, uint8_t scores[5])` | Runs the model on a given 49 × 40 feature window, to check the board's scores against the PC bit for bit |

**What the firmware fills in.** `classifier_result_t` maps field for field onto `alert_payload_t` ([`packet-format.md`](packet-format.md)). The firmware adds `timestamp` (node uptime in ms) and the mesh header. The classifier knows nothing about the mesh, and `other_speech` and `background` never come out of `classifier_poll()`.

### Event logic inside the module

Constants in `classifier.cc`, kept as they are for the port:

| Behavior | Value |
|---|---|
| Inference step | every 12 feature frames (240 ms) of new audio |
| Wake trigger | the newest 240 ms peaked above −60 dBFS (`kWakePeak`), measured after a ~160 Hz high-pass so room rumble doesn't count; the model keeps running for 4 steps (~1 s) after the last loud step |
| Warm-up | no detections for the first 150 frames (3 s) while the feature code learns the noise floor |
| Event end | 2 quiet steps after the last positive step |
| Longest event | 12 steps (~3 s), whistles 32 steps (~8 s) |
| Blast counting (whistles) | on the loudest filterbank channel of each frame (0–255): a blast starts above 170 and ends after 4 frames under 130; blasts shorter than 5 frames are clicks. Tuned on synthetic whistles only |
| TFLM arena | 48 KiB (`kArenaBytes`) |
| Thresholds | per alert class, from `SERRA_MODEL_THRESHOLDS` in `model_data.h` (written by `model/train.py`; legacy model: `{172, 184, 246}`) |

The wake level and event grouping were tuned on synthetic audio and the Pico demo room. They need re-checking on the new mic chain.

---

## Model I/O contract

Any model that replaces `model_data.*` must keep this shape, or the change must update `classifier.cc`, `features.*` and `model/` together.

| | Contract |
|---|---|
| Format | TFLite flatbuffer, fully **int8** (inputs, weights, activations, outputs), compiled into `model_data.cc` as a byte array |
| Input | `49 × 40 × 1` int8: 49 feature frames (1 s of audio), 40 filterbank channels, oldest frame first (`SERRA_MODEL_INPUT_FRAMES`, `SERRA_MODEL_INPUT_CHANNELS`) |
| Output | 5 scores, read as 0–255, in this order: `whistle`, `scream`, `help`, `other_speech`, `background`. The first three are the alert classes (`SERRA_MODEL_ALERT_CLASSES`) and map to `CLASS_WHISTLE`, `CLASS_SCREAM`, `CLASS_HELP` |
| Operators | The op resolver in `classifier.cc` registers seven: `Conv2D`, `DepthwiseConv2D`, `MaxPool2D`, `AveragePool2D`, `FullyConnected`, `Softmax`, `Reshape`. The planned DS-CNN fits inside that set. A model that needs another op means a change there, and the op must have an int8 kernel for Cortex-M |
| Arena | Must fit the 48 KiB arena, or the arena size changes with it |
| Generated by | `model/train.py`, which writes `firmware/classifier/model_data.h` / `.cc` |

The first-pass DS-CNN-32 design (from the research brief, §2): a same-padded 3 × 3 stem with stride 2 × 2, four stride-1 blocks of 3 × 3 depthwise + 1 × 1 pointwise convolution, global average pooling and a 5-output dense layer. About 5.7 KB of int8 kernel weights and 2.77 M MACs per window (analytic). See [`../model/model-selection.md`](../model/model-selection.md).

---

## Feature parameters

`firmware/classifier/features.c` wraps TFLM's audio microfrontend with the micro_speech settings. The **same source file** is compiled into the firmware and, as a shared library, into the training pipeline (`model/features.py`), so the board sees exactly the features the model was trained on. Changing any of these means retraining.

| Parameter | Value | Name in `features.h` |
|---|---|---|
| Sample rate | 16,000 Hz | `FEATURES_SAMPLE_RATE` |
| Window | 30 ms | `FEATURES_WINDOW_MS` |
| Step | 20 ms | `FEATURES_STEP_MS` |
| Channels | 40 | `FEATURES_CHANNELS` |
| Frames per model input | 49 (1 s) | `FEATURES_FRAMES` |
| 24-bit → 16-bit conversion | drop 6 low bits (a fixed +12 dB gain), after DC removal, saturating | `FEATURES_PCM24_SHIFT` |

The +12 dB shift was chosen for the INMP441 (which clips at 120 dB SPL). The new PDM mic has a different sensitivity and full scale, so this shift and the ADF output scaling have to be re-checked together ([`firmware/audio/README.md`](../../firmware/audio/README.md#the-feature-chain-has-to-be-checked-again)).

**Layout constraint.** `model/features.py` compiles `features.c` and `third_party/` by path, and `model/train.py` writes `model_data.*` by path. **The `firmware/classifier/` layout must not change.**

---

## Model status

| Model | State | Notes |
|---|---|---|
| **Legacy v0.5** (in the tree now) | Interim baseline only | int8, 46,616 bytes, 5 outputs. Trained on audio from the INMP441 through the Pico I2S chain. On the Pico 2 W: 70.6 ms per inference, 42.9 KB of a 48 KB arena. Kept to bring up TFLM on the M33 and to check scores bit for bit against the Pico. Accuracy on the PDM chain is unknown |
| **DS-CNN-32** | Lead, not trained yet | Trained on audio from the new PDM chain. Replaces the legacy model |
| DS-CNN-48 | Wider variant, not trained yet | Adopted only if it improves a weak class enough to justify the cost |
| BC-ResNet-1 | Challenger only | Tried if "help" misses its target ([ADR 0002](../decisions/0002-model-ds-cnn.md)) |

Where the weights come from and under what terms: [`../model/weights-and-sources.md`](../model/weights-and-sources.md). Training: [`../model/training.md`](../model/training.md).

## Checking the board against the PC

`firmware/tools/classifier_bench` (to port) runs fixed test patterns through `classifier_infer_features()` and prints the scores; `model/board_test.py` builds the same patterns and compares. Scores must match bit for bit before live-audio tests mean anything. The bench's serial output format is fixed ([`firmware/README.md`](../../firmware/README.md#tool-serial-protocols-keep-them)).
