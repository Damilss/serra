# 0002. Classifier: Serra-trained int8 DS-CNN

- **Status:** Accepted
- **Date:** 2026-11-28

## Context

A node has to tell a whistle, a scream and a spoken "help" apart from ordinary speech and background noise, continuously, inside a battery budget, on a Cortex-M33 with TFLM + CMSIS-NN ([ADR 0001](0001-mcu-stm32u575.md)). The prototype's model (int8, 46,616 bytes, 5 outputs) was a compact conventional CNN trained on audio from the INMP441 through the Pico I2S chain; its accuracy on the new PDM chain is unknown.

The research brief ([`docs/research/serra-classifier-and-mcu-selection.pdf`](../research/serra-classifier-and-mcu-selection.pdf), §2–§4, §9–§10) reviewed DS-CNN (Hello Edge, MLPerf Tiny), BC-ResNet, MicroNet-KWS, 1D temporal DS-CNNs, a tone detector for whistles, and larger models (YAMNet, AST) for offline use. Published scores come from different vocabularies, frontends and boards, so they cannot rank models for Serra; only Serra's own streams can.

## Decision

- The lead model is an **int8 depthwise-separable CNN (DS-CNN) trained by Serra**, at two widths: **DS-CNN-32** first, then **DS-CNN-48**.
- Input stays `49 × 40 × 1` (1 s of 40-channel microfrontend features, 30 ms window, 20 ms step); output stays 5 classes. The C API in [`docs/architecture/classifier-interface.md`](../architecture/classifier-interface.md) doesn't change.
- A **compact conventional CNN** trained on the same data is the control.
- **BC-ResNet-1 is a challenger only**: tried if "help" misses its target, and kept only if it improves event recall at the same false-alert rate within the energy budget.
- **We train our own weights and ship no pretrained weights.** Reference implementations are used for architecture only ([`docs/model/weights-and-sources.md`](../model/weights-and-sources.md)).
- The v0.5 model stays in `firmware/classifier/model_data.*` as a **labelled legacy baseline** until DS-CNN-32 is trained on audio from the new chain.
- Models are compared by **per-class event recall at an agreed false-alert rate per node-hour**, on continuous streams, together with measured energy.

## Consequences

- DS-CNN-32 is small (about 5.7 KB of int8 kernel weights, about 2.77 M MACs per window, analytic), so flash and SRAM are not the limit; inference energy and training data are.
- The feature code (`features.c`) is shared between firmware and training, so the `firmware/classifier/` layout must stay as it is ([`docs/model/training.md`](../model/training.md)).
- A data plan is needed: recordings through the new mic and enclosure, a dataset manifest with source, license and hash per clip, and consent for recordings of people.
- BC-ResNet's reference implementation (Qualcomm) is BSD-3-Clause-Clear with **no patent grant**. Using it needs a rights review first.

## Alternatives considered

| Option | Why not (now) |
|---|---|
| Keep the legacy v0.5 model | Trained on a different mic chain; kept only as a bring-up baseline |
| BC-ResNet-1 as the lead | Strong on speech keywords, but frequency pooling may hurt narrowband whistle cues, and the reference code has no patent grant. Challenger |
| 1D temporal (streaming) DS-CNN | Tried if overlapping-window inference costs too much energy |
| MicroNet-KWS | Reference design; revisit if the lead families miss quality under the memory ceiling |
| Tone detector for whistles | Cheap control for the whistle class; doesn't cover scream or "help" |
| YAMNet-256 (ST model zoo) | Transfer-learning fallback if scream or whistle recall stays weak |
| Full YAMNet, AST | Far too large for the MCU; offline labelling and teacher use only |
