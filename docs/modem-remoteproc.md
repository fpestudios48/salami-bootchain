# SM8550 modem and CDSP: which processor the `request_firmware -2` came from

2026-12-08. OnePlus 11 (`salami`, SM8550), mainline Linux 7.3-rc5 from slot B.

Summary: the `request_firmware failed: -2` line in dmesg did not come from the
modem. It came from CDSP, which is probed before the root filesystem is
mounted and whose firmware was not built into the kernel image. The modem was
not started at boot. Starting it through sysfs works, it announces QRTR
services on node 0, and then it crashes in a loop (open issue).

## Symptom and first attribution

At boot the three remote processors probe in this order (`#259` boot
`5d48763e-c2f6-465e-bafd-34c34c6b07d8`; times in seconds):

    0.272769  remoteproc0: modem is available
    0.274309  remoteproc1: adsp is available
    0.274391  remoteproc1: Booting fw image .../adsp.mdt, size 8524
    0.279588  remoteproc2: cdsp is available
    0.279642  remoteproc2: Direct firmware load for .../cdsp.mdt failed with error -2
    0.279669  remoteproc2: request_firmware failed: -2
    0.699199  remoteproc1: remote processor adsp is now up
    2.907891  EXT4-fs (sda14): mounted filesystem ...

The `-2` was first read as a missing modem firmware and, since the firmware
had been captured and partly built into the kernel, the project log concluded
that the modem firmware was embedded and that `request_firmware` worked
without the root filesystem. The measurements below show that this was wrong.

## What is measured

1. The failing device is CDSP, not the modem. The error lines name
   `remoteproc2`, and `remoteproc2` is `cdsp`; the modem is `remoteproc0` and
   only reports `modem is available` at that time.
2. The request happens before the installed filesystem is mounted: firmware
   load at 0.279 s, root mounted at 2.907 s.
3. The files exist on the installed filesystem: 21 `cdsp*` files and 36
   `modem*` files under `/lib/firmware/qcom/sm8550/oneplus/salami/`,
   including `cdsp.mdt` and `modem.mdt`.
4. The kernel's built-in firmware list (`CONFIG_EXTRA_FIRMWARE`, 68 entries)
   contains the ADSP split firmware (`adsp.mdt`, the `adsp.b*` segments,
   `adsp_dtb.*`), the audio topology, GPU, Wi-Fi and zap blobs, but no
   `modem.*` entry and no `cdsp.*` entry.
5. Image strings agree. `modem.mdt` and `cdsp.mdt` appear once in the kernel
   Image and once in the device tree: that is the `firmware-name` property,
   not embedded firmware. `adsp.b00` and `adsp_dtb.b00` appear once in the
   Image and do not appear in the device tree: those are embedded segments.
   Counting a plain firmware name in the Image is therefore not proof that
   the firmware is built in; counting the segment names is.

So, on this image, only ADSP firmware is built in. CDSP fails because it is
probed before root and its firmware was not added to the list. The modem is
not affected by that error: it is not started at boot, and its firmware is
loaded at runtime from the mounted filesystem (inferred: it is not in the
kernel image, it is present on disk, and it works once the filesystem is up).

## Starting the modem

The modem does not boot by itself. On a fresh boot of the same tree (`#261`,
109 s of uptime) `remoteproc0` is `offline`, and dmesg has no `powering up
modem` and no modem `Booting fw image` line. It boots when userspace writes:

    echo start > /sys/class/remoteproc/remoteproc0/state

Observed after the start on 2026-12-08 (the start itself was issued from the
project's RE session and its raw console capture was not kept; the lines below
are from later restarts in the same boot):

    remoteproc0: Booting fw image qcom/sm8550/oneplus/salami/modem.mdt, size 6364
    remoteproc0: remote processor modem is now up

and node 0 then appears on the QRTR bus: `0-1`, `0-4` at first, and later
`0-23`, `0-25` ... `0-41`. Node 0 is the modem; the 11 `5-*` devices are ADSP
services.

## It does not stay up

While it is up, the modem does not stay up: it dies and the remoteproc layer
recovers it. The interval and the failure message depend on the configuration.
rmtfs is part of the modem stack (it serves the EFS/NV store): without it the
modem announces only `0-1` and `0-4` and dies about every 41 s with
`dog_hal_common.c:178:DOG detects stalled initialization`; with rmtfs started
it announces up to 15 services (`0-1`, `0-4`, `0-23` ... `0-41`; the set
changes between restarts) and dies about every 11 s with
`rf_nr5g_instance.c:510:Assertion instance_data_p failed`. The service lists
are in `evidence/modem-03-remoteproc-qrtr.txt`; the two intervals and the
configuration split come from the project log of the session that owns the
modem line and are not a distribution. Examples from the boot used here,
which spans both configurations:

    qcom_q6v5_pas 4080000.remoteproc: fatal error received:
        rf_nr5g_instance.c:510:Assertion instance_data_p failed
    remoteproc remoteproc0: crash detected in modem: type fatal error
    remoteproc remoteproc0: handling crash #283 in modem
    ... superseded, then: remote processor modem is now up  (about 1.4 s later)

A kernel trace `BUG: sleeping function called from invalid context ...
qrtr_endpoint_post` / `qcom_smd_qrtr_callback` was also seen in the same
loop. None of that is diagnosed here: the modem firmware is a closed vendor
blob and no source-level diagnosis was attempted.

QMI is still missing: none of the node 0 services carries QRTR service id
`0x0` (QMI), including the boot in which a userspace sequence started rmtfs
and then the modem without manual intervention. Without that service there is
no modem manager and no QMI tooling, which is consistent with the crash loop.
What is established: a sysfs `start` does bring the modem up and it does
announce services; it does not reach a stable state on this image.

## Follow-up: CDSP with its firmware built in

A later image of the same tree (`#261`, boot
`9dc1c0a7-0dbd-40b6-83df-66ebffeb78aa`, 2026-12-08 22:31 UTC) has 89 built-in
firmware entries, including the 21 CDSP firmware files (`cdsp.mdt`, its
segments, `cdsp_dtb.*` and `cdspr.jsn`). In that boot CDSP loads its firmware at
0.221 s and is up at 0.346 s, still before root is mounted (2.789 s), and the
`-2` is gone. That matches the proposed fix below. It is one observation on an
image built by another session of the same project; it is not rebuilt or
re-measured for this note, and the modem was not started in that
boot. See `evidence/modem-04-cdsp-followup.txt`.

## Not verified / proposed

- The CDSP fix (add `cdsp.*` to `CONFIG_EXTRA_FIRMWARE`) was executed by
  another session and observed once, as described above. A reproducible recipe
  with the build inputs is outside this note.
- Whether the modem can stay up with a different start sequence or a different
  IPA configuration was not tested; rmtfs changes the failure point but not
  the outcome.
- The crash interval is not constant; the range quoted is from the same boot,
  not a distribution.

## Limits

- Single device, single image family. The excerpts were taken while the phone
  was already in the restart loop, which is why crash numbers are high.
- Raw captures of the first manual start and of the 22:07 kernel trace are not
  retained here; they are recorded in the project log.

## Reproduce

On a booted device with the same kernel, all read-only except the `start`:

    for r in /sys/class/remoteproc/remoteproc*; do
        echo "$r $(cat $r/name) $(cat $r/state) $(cat $r/firmware)"; done
    dmesg | grep -E 'remoteproc|request_firmware|mounted filesystem'
    zcat /proc/config.gz | grep ^CONFIG_EXTRA_FIRMWARE=
    echo start > /sys/class/remoteproc/remoteproc0/state
    ls /sys/bus/qrtr/devices/

No partition is written. Only the modem's remoteproc state is changed.
The longer service list needs rmtfs running (it serves the EFS/NV store)
before `start` is written.

## Files

`evidence/modem-01` to `04` and `evidence/device-state.txt`. Logs are from
the device and are AGPL-3.0-or-later (this repository, see [`../LICENSE`](../LICENSE)); the
kernel excerpts quoted inside them follow the kernel's GPL-2.0-only, see
[`../NOTICE`](../NOTICE).
