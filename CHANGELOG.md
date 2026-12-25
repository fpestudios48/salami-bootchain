# Changelog

All notable changes to this project are documented here.
The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).
This repository is historical (2026-12-03): after the 2026-12-09 modem/CDSP follow-up, its last
content addition was the 2026-12-22 benchmark and note update. No further releases are planned.

## [Unreleased]

### Changed

- Licence split: docs, data and measurement scripts are now AGPL-3.0-or-later
  (LICENSE); kernel patches and quoted kernel excerpts stay GPL-2.0-only
  (LICENSE-GPL-2.0, NOTICE). LICENSE-data removed.
- Git history restarted on 2026-12-25 with a fresh root commit; older revisions
  remain MIT for docs/data/scripts and GPL-2.0 for patches.

### Fixed

- README: notes both later follow-ups and marks the status line as of 2026-11-30.
- `docs/experiments.md`: the machine-readable table (`DATA/experiments.csv`) covers r01-r48;
  the 2026-11-30 on-device runs r49-r58 are only in the text table.
- `LICENSE-data` and `NOTICE`: MIT terms name the measurement scripts and no longer say "the
  rest of the repository" (the patches under `patches/` are GPL-2.0).

## [0.2.1] - 2026-12-22

### Added

- Boot and battery benchmark (`docs/benchmark.md`) with protocol, raw CSVs and measurement
  scripts under `DATA/benchmark/` (measured 2026-12-15..18; builds #291 and #297).
- Correction to the reference gadget note in `docs/experiments.md`: the published image's own
  `/init` sets up the gadget inline; the missing-file lines come from the probe init. Recorded
  in the upstream issue comment.

### Changed

- `docs/system-install.md` marked historical (first single-slot ext4 root on `boot_a`,
  2026-11-29), with a pointer to the current `linux_root` A/B layout.
- README contents list the benchmark.

## [0.2.0] - 2026-12-09

### Added

- Modem and CDSP follow-up note (`docs/modem-remoteproc.md`) with its evidence under
  `docs/evidence/`: the modem firmware is not built into the kernel image, the
  `request_firmware -2` comes from the CDSP, the modem is started by userspace and does not
  stay up, and no QMI service is announced.
- `docs/open-questions.md`: the modem/CDSP item now points to the follow-up note.

## [0.1.0] - 2026-12-03

### Added

- Boot-chain measurements: partition layout, boot flow, payload experiment log r01-r58
  (`DATA/experiments.csv`, r01-r48) and the corrections to earlier confounded conclusions.
- Log-channel analysis (USB console, kmsg, serial UART) and the open questions.
- Wi-Fi bring-up: WCN7850 over PCIe, BHI/MHI firmware load, MSI delivery, WPA2 association,
  DHCP and ICMP; validation table in `DATA/validation-2026-11-30.csv`.
- Audio bring-up: ADSP split firmware, AudioReach topology, SoundWire clock-stop and PCM playback.
- Minimal kernel patches (PCIe iommu-map, ath12k rfkill, SoundWire clock-stop, DTS ADSP split
  firmware) under GPL-2.0; docs and data under MIT (see `LICENSE`, `LICENSE-data`, `NOTICE`).

### Changed

- Marked the repository as historical and linked the current work (`salami-shell`,
  `salami-camera-cphy`).
