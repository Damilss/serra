# Serra classifier: model card

One record per checkpoint that reaches firmware. Fill a new [checkpoint section](#template-one-section-per-checkpoint) from the template whenever `train.py` output is committed to `firmware/classifier/model_data.{h,cc}`. The fields follow the research brief's "model record" (§10) and bench protocol (§12): enough to rebuild the exact checkpoint and to trace a field alert back to the model that raised it.

| Checkpoint | Architecture | Status |
|---|---|---|
| [legacy-v0.5](#legacy-v05) | Legacy depthwise-separable CNN (5 × 5 stem, 48 / 64 / 96 / 96) | In `firmware/classifier/model_data.*` today. Baseline only. Measured on the legacy Pico 2 W, not on the STM32U575 |
| [ds-cnn-32](#ds-cnn-32) | DS-CNN, width 32 | Pending: not trained |
| ds-cnn-48 | DS-CNN, width 48 | Pending: not trained |
| cnn-control | Compact conventional CNN | Pending: not trained |
| bc-resnet-1 | BC-ResNet-1 | Only if "help" misses its target |

---

## Common to every checkpoint

| | |
|---|---|
| Task | Five-way classification of one second of audio: `whistle`, `scream`, `help`, `other_speech`, `background`. The first three raise alerts (`class_id` = index + 1) |
| Intended use | On-node detection of distress sounds on a battery-powered Serra node, alerting a base station over LoRa. A person reviews every alert. Not a safety-certified detector |
| Not for | Speech recognition, speaker identification, recording or transmitting audio off the node |
| Input | int8 `[1, 49, 40, 1]`: 49 frames × 40 filterbank channels from `firmware/classifier/features.c` (TFLM microfrontend, 30 ms windows every 20 ms, 125 Hz to 7.5 kHz). Feature byte b goes in as b − 128 |
| Output | int8 `[1, 5]`, score = (value + 128) / 256 |
| Decision | Alert when an alert class has the top score **and** clears its threshold. Thresholds are chosen on the dev set as the lowest score keeping false alerts at or under 0.5% of non-alert windows, floor 0.5 |
| Quantization | Full-integer post-training quantization, int8 weights, activations, input and output, calibrated on training data. QAT only if int8 costs an operating point |
| Runtime | TensorFlow Lite Micro with CMSIS-NN kernels, on STM32U575 |
| Weights | Trained by Serra. No pretrained weights are used or shipped. Licenses and attributions: [`docs/model/weights-and-sources.md`](../docs/model/weights-and-sources.md) |
| Data | [data/README.md](data/README.md): MSWC, Nonspeech7k and DEMAND (all CC-BY 4.0, credit them wherever the model is published), synthetic whistles, our own consented recordings |

---

## Template: one section per checkpoint

Copy this block, fill every field, write `unknown` rather than leaving one out.

```markdown
## <checkpoint name>

### Identity
- Architecture:            <name, width, parameter count>
- Model file:              <bytes> bytes, sha256 <hash of the .tflite flatbuffer>
- Committed in:            <commit> (<date>), firmware/classifier/model_data.{h,cc}
- Thresholds (0-255):      whistle <n>, scream <n>, help <n>

### Provenance
- Training code:           <commit of model/>, command line (epochs, batch, seed)
- Dataset:                 manifest sha256 <hash>, recordings included (count, sessions)
- Feature code:            <commit of firmware/classifier/features.c>
- Augmentation and labels: <anything changed from the defaults>
- Converter:               TensorFlow <version>, int8 PTQ / QAT
- Flatbuffer ops:          <op list and versions>

### Results (host, int8, reference kernels)
- Test accuracy, single windows:
- Held-out own takes, events alerted per class:
- Stream test, events caught per class:
- Stream test, false alerts (speech / non-speech):
- Int8 vs float on paired events:

### Results (on target)
- Board, clock, compiler, firmware build:
- Flash (linker map) / model bytes:
- TFLM arena used / reserved:
- Inference time:
- Bit parity with host (fixed inputs):

### Known limitations
-
```

---

## legacy-v0.5

**Legacy.** Trained for and measured on the legacy hardware: **Raspberry Pi Pico 2 W (RP2350) with an INMP441 I2S mic**. None of the on-target numbers below apply to the STM32U575. Kept as the baseline the DS-CNN has to beat.

### Identity
- Architecture: depthwise-separable CNN. 5 × 5 stem (stride 2, 24 channels), four depthwise 3 × 3 + pointwise blocks at 48, 64, 96, 96 channels with two 2 × 2 max-pools, average pooling, dropout 0.3, Dense(5). 24,997 parameters. This is `build_model()` in `train.py`
- Model file: 46,616 bytes, sha256 `3dfc79b161dd7e7291a4f345087b39523bb4bae5e3672aa2bbcc8e719180cdfc` (computed from the array in `firmware/classifier/model_data.cc`)
- Committed in: `b634a98` (2026-11-14)
- Thresholds (0-255): whistle 172, scream 184, help 246 (scores 0.67, 0.72, 0.96)

### Provenance
- Training code: `model/train.py` as of the commit above. Command line, epochs and seed: not recorded
- Dataset: MSWC (6 English shards), Nonspeech7k, DEMAND, synthetic whistles, and 43 own takes (about 19 minutes) from two people in a coffee shop and an indoor room, recorded through the INMP441. No manifest
- Converter: TensorFlow 2.20.0 (from `uv.lock`), int8 PTQ, batch size fixed at 1
- Flatbuffer ops: `CONV_2D`, `DEPTHWISE_CONV_2D`, `MAX_POOL_2D`, `AVERAGE_POOL_2D`, `RESHAPE`, `FULLY_CONNECTED`, `SOFTMAX`

### Results (host, int8, reference kernels)
- Test accuracy, single 1-second windows: 93.6%
- Held-out own takes, events that raised an alert: whistle 15 of 15, scream 29 of 29, "help" 11 of 11 (7 as help, 4 as another alert class)
- Simulated live stream, events caught: whistle 86 of 86, "help" 78 of 98 (80%), scream 81 of 93 (87%)
- Simulated live stream, false alerts: ordinary speech 4 of 104 words; coughs, laughs and crying 20 of 97. 39 false alerts in the 30-minute stream (first model: 27)
- Int8 vs float on paired events: not recorded

### Results (legacy Pico 2 W, not STM32U575)
Measured with the first model of this architecture, not this exact checkpoint.
- Inference time: 70.6 ms
- TFLM arena: 42.9 KB used of a 48 KB reservation
- Flash: about 215 KB for the classifier, as reported in the research brief
- Feature code: 0.75 ms per 20 ms frame
- Bit parity with host: scores identical on four fixed inputs (`board_test.py`)

### Known limitations
- Own takes are few, from one session, and only through the INMP441; the real-take numbers are optimistic
- "help" training clips are read, not shouted; threshold 0.96 costs recall
- Crying and laughing set off `scream` about one time in five
- Small scream test set (42 clips)
- The feature input gain was set for the INMP441 and has not been checked for the PDM mic on the ADF

---

## ds-cnn-32

**Pending: not trained.** Lead candidate per the research brief. Fill in from the [template](#template-one-section-per-checkpoint) when the first checkpoint is committed.

- Architecture (planned): 49 × 40 × 1 input, 3 × 3 stem (same padding, stride 2 × 2), four stride-1 blocks of 3 × 3 depthwise + 1 × 1 pointwise at width 32, folded batch norm, ReLU, global average pooling, Dense(5)
- Kernel weights (analytic): 9C + 4(9C + C²) + 5C = 5,696 int8 values
- MACs per window (brief, analytic): 2,768,160
- Target: NUCLEO-U575ZI-Q, TFLM + CMSIS-NN, int8 I/O
- Compared against: legacy-v0.5 and the compact CNN control, on the same features, splits, event logic and threshold procedure
