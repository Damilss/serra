# firmware/board/nucleo_u575zi_q/cubemx

**Status: empty slot.** No `.ioc` yet. STM32CubeMX isn't installed, and the board files in the folder above are planned by hand from the pin plan.

When a CubeMX project is made:

- Save the `.ioc` in this folder, for an **STM32U575ZITxQ** (or start from the NUCLEO-U575ZI-Q board selector).
- Set the pins and clocks to match [`../README.md`](../README.md) and `docs/hardware/nucleo-u575zi-q-wiring.md`. If the two disagree, fix one in the same change.
- **Project Manager → Toolchain / IDE: CMake.** Generate the code **into this folder**.
- Don't hand-edit generated files except inside `USER CODE BEGIN` / `END` blocks. Otherwise the next regeneration overwrites the edits.
- The firmware build only picks up generated sources when told to (a planned `cubemx.cmake` option). Until then the hand-written board files stay authoritative.
- Record the CubeMX version and the STM32CubeU5 firmware package version (pinned v1.9.0) in this README.
