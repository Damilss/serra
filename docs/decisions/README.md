# Decision records

Architecture decision records (ADRs) for Serra: one file per decision that changes how the system is built, numbered in order. They replace the "Design decisions" list in the old root README, which described the Pico 2 W prototype (that list is still readable at commit `72233f4`).

| ADR | Decision | Status |
|---|---|---|
| [0001](0001-mcu-stm32u575.md) | Node MCU: STM32U575, bring-up on NUCLEO-U575ZI-Q | Accepted |
| [0002](0002-model-ds-cnn.md) | Classifier: Serra-trained int8 DS-CNN, BC-ResNet-1 as challenger | Accepted |
| [0003](0003-radio-lora.md) | Radio: LoRa between nodes and to the base station; module open | Accepted (module open) |
| [0004](0004-firmware-toolchain.md) | Firmware build: CMake + Ninja + arm-none-eabi-gcc 15.3 + pinned STM32CubeU5 HAL/CMSIS | Accepted |
| [0005](0005-bare-metal.md) | Firmware runtime: bare-metal superloop, ISR event flags, Stop 2 | Accepted |
| [0006](0006-proprietary-license.md) | License: proprietary (Serra Proprietary Source License v1.0) | Accepted |

## Writing one

- **When:** the change adds a dependency, picks a part, changes a contract (packet format, radio parameters, event JSON, classifier API), changes the power design, or reverses an earlier ADR.
- **File:** `NNNN-short-name.md`, the next free number. Never renumber or delete an ADR. To reverse one, write a new ADR and set the old one's status to `Superseded by NNNN`.
- **Same PR:** the ADR goes in the PR that makes the change, or before it.
- **Sections**, in this order:

```markdown
# NNNN. Title in a few words

- **Status:** Proposed | Accepted | Superseded by NNNN | Rejected
- **Date:** YYYY-MM-DD

## Context
What forces the decision: requirements, constraints, evidence.

## Decision
What we chose, stated so someone can check the code against it.

## Consequences
What gets easier, what gets harder, what is now open.

## Alternatives considered
Each option and why it lost.
```
