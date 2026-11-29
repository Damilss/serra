# Weights and sources

Where Serra's model weights come from, which outside implementations, papers and datasets they draw on, and under what terms. Page numbers ("p. 11") refer to the research brief, [`docs/research/serra-classifier-and-mcu-selection.pdf`](../research/serra-classifier-and-mcu-selection.pdf).

> **Not legal advice.** The license notes below summarise what each publisher states, as checked on 2026-11-28. Before any model or firmware leaves the team, review the exact files used against [`docs/legal/LICENSING.md`](../legal/LICENSING.md) and [`THIRD_PARTY_NOTICES.md`](../../THIRD_PARTY_NOTICES.md).

## Contents

1. [The rule: Serra trains its own weights](#the-rule-serra-trains-its-own-weights)
2. [Reference implementations and published weights](#reference-implementations-and-published-weights)
3. [Papers](#papers)
4. [Runtime and frontend code](#runtime-and-frontend-code)
5. [Datasets](#datasets)
6. [Manifest and model record](#manifest-and-model-record)
7. [Where artifacts live](#where-artifacts-live)
8. [URL check](#url-check)

---

## The rule: Serra trains its own weights

- Every checkpoint that reaches firmware is **trained by Serra** with `model/train.py`, from the data listed in [`model/data/README.md`](../../model/data/README.md).
- **No pretrained weights are shipped, fine-tuned or distilled into a shipped model.** Nothing pretrained is in the repository.
- Outside implementations are **design references only**: architecture ideas, training recipes, benchmark setup. If code is ever copied, it becomes a vendored component with its notices kept (`THIRD_PARTY_NOTICES.md` section 1).
- This is the lowest-friction path the brief recommends: a Serra-trained checkpoint, a documented dataset, a pinned toolchain and an explicit firmware distribution decision (p. 11).

Serra's repository is proprietary (`LicenseRef-Serra-Proprietary`, see `docs/legal/LICENSING.md`). Trained weights, `.tflite` files and the generated `firmware/classifier/model_data.*` are Model Assets under `LICENSE`. That is why only datasets whose terms allow training a model we keep proprietary may be used (`LICENSING.md`, "Datasets and attribution").

---

## Reference implementations and published weights

"May we ship derived weights" answers: if Serra started from this project's published weights (fine-tuning, transfer learning, distillation), could the result ship in Serra firmware? Under the rule above we do not do this, so the column is there to show why, and what a future exception would need.

| Source | URL | License (verified) | What Serra uses it for | May we ship derived weights? |
|---|---|---|---|---|
| ARM ML-KWS-for-MCU (Hello Edge DS-CNN) | <https://github.com/ARM-software/ML-KWS-for-MCU> | Apache-2.0 (GitHub license metadata) | DS-CNN architecture reference (p. 11) | Apache-2.0 would allow it with notices kept. Not needed: its models are trained on Speech Commands keywords, not Serra's classes, and on a different (MFCC) frontend. We train our own |
| MLCommons Tiny, keyword-spotting reference (DS-CNN) | <https://github.com/mlcommons/tiny/tree/master/benchmark/training/keyword_spotting> | Apache-2.0 (repo license) | DS-CNN reference, benchmark and energy measurement method (p. 4) | Same as above: allowed with notices, not needed |
| MLCommons Tiny, streaming wake-word | <https://github.com/mlcommons/tiny/tree/master/benchmark/training/streaming_wakeword> | Apache-2.0 (repo license) | Method for continuous-stream replay and scoring (p. 4) | Not applicable: method only |
| Eclipse Aidge DS-CNN export (Hugging Face) | <https://huggingface.co/EclipseAidge/ds_cnn> | **No license stated on the model card** (no license tag in Hugging Face metadata). It says it is an ONNX export of the MLCommons DS-CNN | Identifies the MLPerf Tiny benchmark graph for a reference reproduction (p. 4). Input is `[1, 49, 10, 1]` MFCC, not our 49 × 40 | **No.** No stated terms on the export itself; do not ship or start from it |
| Qualcomm BC-ResNet | <https://github.com/Qualcomm-AI-research/bcresnet> | **BSD-3-Clause-Clear**. The `LICENSE` file says: "NO EXPRESS OR IMPLIED LICENSES TO ANY PARTY'S PATENT RIGHTS ARE GRANTED BY THIS LICENSE" | Challenger architecture only, if "help" misses its target (p. 5, p. 11) | **No.** Reimplement the architecture from the paper and train our own weights on Serra's classes. Implementing it may still need patent review before any commercial release (`THIRD_PARTY_NOTICES.md` section 8) |
| ST model zoo, YAMNet-256 (audio event detection) | <https://github.com/STMicroelectronics/stm32ai-modelzoo/tree/main/audio_event_detection/yamnet> | Apache-2.0 for `yamnet/ST_pretrainedmodel_public_dataset` (per `audio_event_detection/LICENSE.md` and that folder's `LICENSE.md`). The repo's top-level license is a per-use-case bill of materials, not one license | Possible transfer-learning fallback for non-speech events (p. 5, p. 8) | **Not without review.** The weight file is Apache-2.0, but (1) the backbone is derived from Google's YAMNet trained on AudioSet, whose audio is YouTube content with no clear rights; (2) ST's heads are trained on ESC-10 (the ESC-10 subset is CC BY; the rest of ESC-50 is CC BY-NC 3.0) or FSD50K (per-clip terms); (3) code generated by ST's tools for the runtime has its own terms, **not verified here**. Check all three before shipping or distilling (p. 11) |
| ST YAMNet card (Hugging Face) | <https://huggingface.co/STMicroelectronics/yamnet> | Card metadata: `apache-2.0`. Its `license_link` points to an ST-internal host (`github.st.com`), **not reachable to verify**. The Hugging Face repo holds only the card, no weight files | Published MCU measurements (p. 8) | As above |
| ST model zoo services (training and deployment scripts) | <https://github.com/STMicroelectronics/stm32ai-modelzoo-services> | Apache-2.0 for `api`, `common`, `tutorials` and `audio_event_detection/tf/*` (per its `LICENSE.md`) | Would be used to train a YAMNet-256 head, if that experiment runs | Not applicable to weights. If scripts are copied, vendor them with notices |
| Google YAMNet (TensorFlow Models) | <https://github.com/tensorflow/models/tree/master/research/audioset/yamnet> | Apache-2.0 (repo `LICENSE` covers `/research`) | Offline only: flag clips for human review, teacher experiments (p. 5) | **No.** Never on the node (too large), and AudioSet training audio has unclear rights. Any lift must show up in Serra's own int8 results |
| Arm ML-Zoo, MicroNet KWS models | <https://github.com/ARM-software/ML-zoo/tree/master/models/keyword_spotting> | Apache-2.0 "unless otherwise explicitly stated" (repo README). Per-model terms not checked | MicroNet-KWS-S reference, only if the lead families fail (p. 5) | Not planned. Check the specific model's terms and training data first |

---

## Papers

Linked, not committed. Cite them; do not copy figures or text into the repository.

| Paper | Link | Used for |
|---|---|---|
| Y. Zhang, N. Suda, L. Lai, V. Chandra. *Hello Edge: Keyword Spotting on Microcontrollers*. arXiv:1711.07128, 2017 | <https://arxiv.org/abs/1711.07128> | DS-CNN design, DS-CNN-S result (Table 5) (p. 4, p. 15) |
| B. Kim, S. Chang, J. Lee, D. Sung. *Broadcasted Residual Learning for Efficient Keyword Spotting*. Interspeech 2021 | <https://www.isca-archive.org/interspeech_2021/kim21l_interspeech.html> (preprint <https://arxiv.org/abs/2106.04140>) | BC-ResNet-1 challenger (Tables 2 and 3) (p. 4, p. 15) |
| C. Banbury et al. *MicroNets: Neural Network Architectures for Deploying TinyML Applications on Commodity Microcontrollers*. MLSys 2021 | <https://proceedings.mlsys.org/paper_files/paper/2021/hash/c4d41d9619462c534b7b61d1f772385e-Abstract.html> (preprint <https://arxiv.org/abs/2010.11267>) | MicroNet-KWS-S reference (Appendix B, Table 4) (p. 4, p. 15) |
| P. Warden. *Speech Commands: A Dataset for Limited-Vocabulary Speech Recognition*. arXiv:1804.03209, 2018 | <https://arxiv.org/abs/1804.03209> | Dataset reference (p. 15) |

The brief's full reference list is on pp. 15 to 17.

---

## Runtime and frontend code

Not weights, but shipped next to them in firmware, so listed for completeness. The inventory of record is `THIRD_PARTY_NOTICES.md`.

| Component | URL | License | State |
|---|---|---|---|
| TFLM audio microfrontend | Vendored in `firmware/classifier/third_party/microfrontend/` (see its README) | Apache-2.0 | Vendored, unchanged |
| KISS FFT | Vendored in `firmware/classifier/third_party/kissfft/` | BSD-3-Clause | Vendored, unchanged |
| TensorFlow Lite Micro | <https://github.com/tensorflow/tflite-micro> | Apache-2.0 | Not vendored. Interim: the pico-tflmicro tree at `dfea53b`; follow-up: a pinned upstream `cortex_m_generic` build ([ADR 0004](../decisions/0004-firmware-toolchain.md)). The STM32U575 build is not written yet |
| CMSIS-NN | <https://github.com/ARM-software/CMSIS-NN> | Apache-2.0 | Not vendored; comes with the TFLM tree. To port |
| ST Edge AI / X-CUBE-AI generated code | not linked (st.com did not respond to the URL check) | **Not verified** | Not used. Only relevant if the YAMNet-256 or an accelerator path is tried; audit separately (p. 11) |

---

## Datasets

Datasets are never committed. They are fetched by `model/fetch_mswc.py` and `model/fetch_sounds.py`. Attribution text for the ones in use is in `THIRD_PARTY_NOTICES.md` section 7, and must go with any published or delivered model, evaluation or firmware that embeds it.

| Dataset | URL | License (verified) | Status in Serra | Obligations and notes |
|---|---|---|---|---|
| Multilingual Spoken Words Corpus (MSWC), English | <https://mlcommons.org/datasets/multilingual-spoken-words/>, mirror <https://huggingface.co/datasets/MLCommons/ml_spoken_words> | CC BY 4.0 ("for academic research and commercial applications", MLCommons page; HF tag `cc-by-4.0`) | **In use**: `help`, `other_speech` | Attribute; link the license; say the audio was changed. Clips are read words, not shouted calls (p. 10) |
| Nonspeech7k | <https://zenodo.org/records/6967442> | CC BY 4.0 (Zenodo record metadata) | **In use**: `scream`, `background` | Attribute (Rashid, Li, Du) |
| DEMAND | <https://zenodo.org/records/1227121> | CC BY 4.0 (Zenodo record metadata) | **In use**: background noise | Attribute (Thiemann, Ito, Vincent) |
| Google Speech Commands v2 | <https://huggingface.co/datasets/google/speech_commands> (paper <https://arxiv.org/abs/1804.03209>) | CC BY 4.0 (HF tag `cc-by-4.0`) | Not used. 35 words, no "help" label. Candidate for architecture checks or negative speech (p. 10) | Attribute if used |
| FSD50K | <https://zenodo.org/records/4060432> | Per clip. The brief: curation is CC BY, with clip-specific CC0, CC BY and restricted terms in the metadata (p. 11). The Zenodo record's dataset-level field reads "other (attribution)" | Not used. Candidate for "Screaming", "Shout" and nearby labels, for events or negative mining (p. 10) | **Prefer CC0 and CC BY clips.** Exclude NC or unclear clips from the production manifest (p. 11). Check every clip against its definition |
| AudioSet | <https://research.google.com/audioset/download.html> | Annotations and features CC BY 4.0; ontology CC BY-SA 4.0 (download page). The audio itself is YouTube content, not covered | Not used | Labels only. Check the actual audio's rights separately, clip by clip, before any use (p. 11) |
| ESC-50 / ESC-10 | <https://github.com/karolpiczak/ESC-50> | ESC-50 CC BY-NC 3.0; the ESC-10 subset CC BY (repo README) | Not used. Relevant only because ST's YAMNet-256 heads are trained on ESC-10 | NC terms are not allowed for a proprietary model without review (`LICENSING.md`) |

Licenses: CC BY 4.0 <https://creativecommons.org/licenses/by/4.0/>, CC0 1.0 <https://creativecommons.org/publicdomain/zero/1.0/>, Apache-2.0 <https://www.apache.org/licenses/LICENSE-2.0>, BSD-3-Clause-Clear <https://spdx.org/licenses/BSD-3-Clause-Clear.html>.

The most valuable data is Serra's own: consented recordings through the field mic and enclosure (p. 10). Those are Serra's data, and need consent records kept outside the repository (`LICENSING.md`).

---

## Manifest and model record

Required before a model ships (p. 11). Neither exists yet.

**Dataset manifest.** One row per source clip with clip ID, original URL, author, license, consent or collection terms, split and content hash (p. 11). The format is defined in [`model/data/README.md`](../../model/data/README.md#dataset-manifest) and planned at `model/manifest.csv`. **Status: format defined, not generated.**

**Model record.** For each checkpoint (p. 11):

- training code revision and dataset (manifest) revision;
- augmentation, feature and label configuration;
- checkpoint provenance (trained from scratch by Serra);
- int8 conversion revision (TensorFlow version, PTQ or QAT);
- threshold policy;
- model hash (SHA-256 of the `.tflite`);
- the exact firmware build and toolchain versions it was linked into;
- license texts and notices that apply.

The record lives in [`model/MODEL_CARD.md`](../../model/MODEL_CARD.md), one section per checkpoint, using its template. **Status: template in place; only the legacy v0.5 section is filled.**

---

## Where artifacts live

| Artifact | Location | Committed? |
|---|---|---|
| Datasets and recordings | `model/data/` | No (git-ignored except `README.md` and `.gitkeep`) |
| Features | `model/data/features/{train,dev,test}.npz` | No |
| Float model, int8 model, reports, thresholds | `model/out/` (`serra.keras`, `serra.tflite`, `report.md`, `stream_report.md`, `thresholds.json`) | No (`model/out/` is git-ignored) |
| Deployed model as C | `firmware/classifier/model_data.{h,cc}`, generated by `train.py` | **Yes.** Firmware builds without running Python |
| Model record | `model/MODEL_CARD.md` | Yes |
| Dataset manifest | `model/manifest.csv` (planned) | Planned: yes |
| Release artifacts (signed `.tflite`, notices bundle, model registry) | To be decided | Not started |

---

## URL check

Every URL above was checked on 2026-11-28 with `curl -sI -L` and returned HTTP 200, except:

- `https://github.st.com/...` (the `license_link` in ST's Hugging Face card): ST-internal host, not checked.
- ST Edge AI pages on `st.com`: no response from that host during the check, so none is linked.

License fields marked "verified" were read from the GitHub license API, the repository's own `LICENSE` file, Hugging Face metadata or the Zenodo record API on the same date.
