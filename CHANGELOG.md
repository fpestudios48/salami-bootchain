# Changelog

All notable changes to this project are documented here.
The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).
This repository is historical (2026-12-03); the 2026-12-09 modem/CDSP follow-up below is its
last addition, and no further releases are planned.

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
  (`DATA/experiments.csv`) and the corrections to earlier confounded conclusions.
- Log-channel analysis (USB console, kmsg, serial UART) and the open questions.
- Wi-Fi bring-up: WCN7850 over PCIe, BHI/MHI firmware load, MSI delivery, WPA2 association,
  DHCP and ICMP; validation table in `DATA/validation-2026-11-30.csv`.
- Audio bring-up: ADSP split firmware, AudioReach topology, SoundWire clock-stop and PCM playback.
- Minimal kernel patches (PCIe iommu-map, ath12k rfkill, SoundWire clock-stop, DTS ADSP split
  firmware) under GPL-2.0; docs and data under MIT (see `LICENSE`, `LICENSE-data`, `NOTICE`).

### Changed

- Marked the repository as historical and linked the current work (`salami-shell`,
  `salami-camera-cphy`).
