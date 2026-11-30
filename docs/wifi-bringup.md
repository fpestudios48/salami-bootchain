# Wi-Fi bring-up on the OnePlus 11 (2026-11-29)

Goal: WCN7850 (ath12k) over PCIe on the salami. This note records how far it got and where it stops, so the
next attempt starts from the right place.

## What was blocking PCIe

The root port did not initialise and `1c00000.pcie` sat in the deferred list. Cause: the `wifi@0` node has a
`compatible` starting with `pci` and nine `*-supply` properties, so `pci_pwrctrl_is_required()` treats it as a
power-controlled slot; the core then looks for a driver matching `pci17cb,1107`, finds none and returns
`-EPROBE_DEFER` from `qcom_pcie_host_init()`.

Removing those supplies from `wifi@0` (and not adding a `pwrctrl` child) makes the host initialise: the root
port `0000:00:00.0` enumerates and the endpoint appears as `0000:01:00.0` once it is powered.

## What was blocking the chip

The module is powered through the PMU described by `qcom,wcn7850-pmu`. Its LDOs (`vreg_pmu_*`) are not
registered by any driver in 7.3-rc5: `pwrseq-qcom-wcn` only matches consumers to that node, it does not
create regulators. The PMIC rails that feed the PMU (`vreg_s5g_0p8`, `vreg_s2g_0p8`) are disabled at boot.

With a local patch that enables the rails, the XO clock when present and the `wlan-enable` GPIO at pwrseq
probe, the endpoint enumerates and `ath12k_wifi7_pci` binds: `Wi-Fi 7 Hardware name: wcn7850 hw2.0`, link
5.0 GT/s x2, power state D0, BAR0 assigned. The patch was reverted; it is a test hack, not a fix.

## Where it stops

MHI. `mhi0: Requested to power ON` and `Power on setup success` are followed by a 90 second wait and:

```
mhi mhi0: Device link is not accessible
mhi mhi0: MHI did not enter READY state
ath12k_wifi7_pci 0000:01:00.0: failed to set mhi state: POWER_ON(2)
```

Firmware sets tried: `ath12k/WCN7850/hw2.0/{amss,m3,board-2}.bin` from linux-firmware (BHI load fails with
`-5`), the OTA `amss.bin` (7.4 MB) and the OTA `amss20.bin` (5.9 MB) paired with the linux-firmware `m3.bin`
(BHI no longer errors, the device still does not reach READY). `pcie_aspm=off` and `pcie_port_pm=off` change
nothing.

The remaining suspects, in order: the `m3.bin` revision (the OTA ships no m3; Android's `wlanmdsp.mbn` lives
in `/data/vendor/firmware` and has not been extracted), the reset ordering after power, and whether the module
needs the PMU LDOs registered rather than bypassed.

## Hardware state after the tests

All the Wi-Fi work was done from RAM with `fastboot boot`. `boot_a` keeps the installed Alpine system and was
not modified by these tests.
