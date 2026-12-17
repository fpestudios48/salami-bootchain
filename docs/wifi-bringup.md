# Wi-Fi bring-up on the OnePlus 11 (2026-11-29)

Goal: WCN7850 (ath12k) over PCIe on the salami. This note records how far it got and where it stops, so the
next attempt starts from the right place.

## Status (2026-11-30): resolved

This note stops at the MHI wall; the wall is now explained and removed. The MSIs of the endpoint were
delivered with the root port ITS DeviceID, so the ITS dropped them and MHI never saw the BHI/READY/EE
events. The cause is the BDF-to-SID table: only BDFs 0x0 and 0x1 were programmed because
`qcom_pcie_config_sid_1_9_0()` parses `iommu-map` as four-cell entries while 7.3-rc5 `sm8550.dtsi` uses
five-cell entries. The endpoint at BDF 0x100 fell back to the default SID 0x1400; root-port MSIs also
use 0x1400 and kept working, which is why the fault looked endpoint-specific. Details and the rest of
the blockers are at the end of this file.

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

The remaining suspects, in order: the pre-MHI power and clock sequencing that the vendor's `cnss2` performs
(rail voltages, PCIe link speed, XO clock, interconnect votes) and that ath12k does not, and the register dump
from `mhi_fw_load_error_dump()` (see `mhi-error-codes.md`) which has not been captured yet.

## Hardware state after the tests

All the Wi-Fi work was done from RAM with `fastboot boot`. `boot_a` keeps the installed Alpine system and was
not modified by these tests.

## How the firmware is loaded (measured in the source)

`ath12k_mhi_register()` sets `mhi_ctrl->fbc_download = true` and `sbl_size = SZ_512K`
(`drivers/net/wireless/ath/ath12k/mhi.c:254`), so the host sends the first 512 KiB of the image as the SBL and
the rest over BHIe. With `-5` from BHI (`boot.c:289`) the device rejected the image during the transfer.

`m3.bin` is not part of this: ath12k loads it through QMI after the MHI link is ready (`qmi.c:3180`), so chasing
that file was a dead end. The variant (with or without `amss_dualmac`) depends on the OTP board id register,
and WCN7850 has no `otp_board_id_register` in this kernel, so that branch never runs here.

What the two candidate images do:

| Image | Result |
|---|---|
| linux-firmware `WCN7850/hw2.0/amss.bin` | BHI refuses it with `-5` |
| OTA `amss20.bin` (5.9 MB, ELF32) | BHI accepts it, then `MHI did not enter READY state` after 90 s |
| OTA `amss.bin` (7.4 MB) | same as above |
| linux-firmware `ncm865/amss.bin` | BHI refuses it with `-5` |

So the SBL check is what separates them, and the image that passes it still does not start the firmware under
mainline's MHI flow. Closing this needs either the signed mainline-compatible image for this module or the
vendor's post-SBL sequence; guessing further by swapping files is not productive.

## Instrumented attempts (29 Nov, evening)

Two RAM boots with a kernel that dumps the BHI registers on failure produced no register data, because the
failure does not happen where the dump lives:

1. With the linux-firmware image the driver reaches `MHI power on setup success`, then after 90 s reports
   `MHI did not load image over BHI, ret: -5`. The EIO comes from the MHI power-management error state, not
   from the BHI transfer status branch, so `mhi_fw_load_error_dump()` never runs.
2. A second boot failed earlier with `failed to set mhi state: POWER_ON(2)` and no BHI message at all: a
   different error path in the MHI state machine.
3. A third boot did not enumerate the PCIe endpoint at all. The WiFi module power-up is not deterministic with
   the current forced power sequence, so identical boots give different failures.

The next instrumentation has to cover `drivers/bus/mhi/host/pm.c` as well as `boot.c`, and the power sequence
has to be made deterministic before comparing runs. Dumping registers from the error path is not enough when the
driver never reaches that path.

## The rails are below what the vendor asks for (superseded: not the cause)

> Retracted on 2026-11-30; see Resolution details. The vendor voltages are not required.


The factory device tree sets the module's rails explicitly (`qcom,vdd-wlan-*-config`):

| rail | vendor | our DT before |
|---|---|---|
| vdd-wlan (s5g) | 1.000 V | 0.940 V |
| vdd-wlan-aon (s2g) | 1.012 V | 0.800 V |
| vdd-wlan-dig (s4e) | 0.966 V | 0.900 V |
| vdd-wlan-rfa2 (s4g) | 1.350 V | 1.300 V |
| vdd-wlan-rfa1 (s6g) | 1.900 V | 1.800 V |

Our tree had these at their default (lower) values, and the module is only forced on by the test patch. Running
the chip at 0.94 V instead of 1.0 V is a plausible reason for the enumeration being intermittent and for the
firmware not starting.

A test image with the vendor voltages is built (`boot-wifiv.img`, DTB `dtb-wifiv.dtb`) but not yet booted:
the only missing piece is a way into fastboot that works every time. That is the next thing to fix.

## Entering fastboot reliably: sync the helper

The `reboot-bootloader` helper writes nothing itself: it calls `reboot("bootloader")` and the kernel's PON
driver writes the reason into the PMIC. Two separate problems made it look unreliable:

1. Copies of the helper moved over the USB link were sometimes left at 0 bytes, and copies written without
   `sync` were rolled back by the ext4 journal after the abrupt reboots that the tests themselves cause.
   With the binary installed, `sync` run, and the size checked, entering fastboot took 2 seconds.
2. After `fastboot boot` the USB link of this phone sometimes dies completely and nothing enumerates until the
   cable is replugged. That is a hardware/cable behaviour, not the helper.

So the procedure is: install the helper, `sync`, verify it is 392 bytes and executable, run it, and if the phone
does not appear in fastboot within a few seconds, replug the cable before concluding anything.


## Resolution details (2026-11-30)

### The BDF-to-SID table

`qcom_pcie_config_sid_1_9_0()` (drivers/pci/controller/dwc/pcie-qcom.c) reads `iommu-map` into a fixed
four-cell structure (RID, phandle, SID, length). The 7.3-rc5 `sm8550.dtsi` describes those entries with
five cells (`<rid &apps_smmu sid-base sid-mask length>`), so the generated table only contains BDFs
0x0000 and 0x0001; the WCN7850 at BDF 0x100 is not there and uses the default SID 0x1400. Endpoint MSIs
are then tagged with the root port ITS DeviceID and the ITS has the endpoint event on another device, so
they are dropped silently. Endpoint DMA still works because both functions are in the same IOMMU group,
which is why BHI and READY progressed once the host polled the events instead of waiting for MSIs.

Fix: override the `iommu-map` of `pcie0` with the four-cell form the driver understands
(`patches/0001-pcie-iommu-map-4cell.patch`); this is the shape stable trees restored after reverting the
five-cell DT change.

### Firmware set

With the SID fixed the firmware loads end to end:

| stage | measurement |
|---|---|
| BHI | 55-57 ms |
| READY | reached by the driver poll |
| AMSS over BHIe | 318 ms |
| EE events | SBL, then mission mode |
| QMI | up; firmware version printed |
| interfaces | `wlan0`, `phy0` |

Two more blockers appeared afterwards:

- The OTA `amss20.bin` paired with linux-firmware `m3`/`board-2` reaches QMI but the vendor firmware does
  not answer the mainline `WMI_PDEV_SET_PARAM` (16387) call, so mac start aborts. The full linux-firmware
  set for WCN7850 (`amss`, `m3`, `board-2`; build `WLAN.HMT.1.1.c7-00108`) makes WMI work.
- The WCN7850 hw params declare `rfkill_pin = 48` and the firmware reports the radio as off; the board
  has no such line, so ath12k marked the wiphy hard-blocked and `ip link set wlan0 up` failed. Setting
  `rfkill_pin = 0` for the chip and not reporting a hard block when no pin is configured fixes it
  (`patches/0002-ath12k-wcn7850-rfkill.patch`).

Then `ip link set wlan0 up` succeeds and `iw dev wlan0 scan` returns 30 BSS on 2.4 and 5 GHz. Association
was verified against a 5 GHz WPA2-PSK access point: WPA2-CCMP, HE-MCS7 80 MHz, DHCP lease and 0% loss
pings to the gateway and to a public address. Network name, addresses and MACs are omitted from this note.

### Corrections

- Rails: the vendor rail voltages are not required. With the boost disabled and the diagnostics removed,
  the firmware still boots over the normal MSI path and the radio works. The earlier rails section
  described a plausible cause, not the cause; it is retracted above. The pwrseq support remains as an
  optional, disabled-by-default experiment.
- `m3.bin`: it is still true that ath12k loads `m3` over QMI after MHI is ready, so swapping `m3` cannot
  fix the BHI wall. It is not true that the firmware files do not matter: the AMSS and the rest of the
  set must come from the same build for WMI to answer.
