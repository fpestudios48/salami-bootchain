# Reading the MHI error registers

When ath12k fails to start the WCN7850, the kernel already prints enough to tell a rejected image from a device
that does not boot, but the lines are easy to miss because they come from the MHI device, not from ath12k.

With a firmware image rejected during the BHI transfer the sequence is:

```
mhi mhi0: Image transfer failed
mhi mhi0: Reg: ERROR_CODE value: 0x...
mhi mhi0: Reg: ERROR_DBG1 value: 0x...
mhi mhi0: Reg: ERROR_DBG2 value: 0x...
mhi mhi0: Reg: ERROR_DBG3 value: 0x...
ath12k_wifi7_pci 0000:01:00.0: failed to set mhi state: POWER_ON(2)
```

Capture the full `dmesg`, not a filtered grep, or the register values are lost. With the image that passes the
BHI transfer and then fails to reach READY, the registers are not printed: there the useful data is the MHI
state, the execution environment and the BHI status, which needs an instrumented kernel.

Meaning of the two failure points (`drivers/bus/mhi/host/boot.c`):

- `BHI_STATUS_ERROR` after the SBL transfer is a device-side rejection, not a timeout. The host wrote the image
  and the device raised an error; with a signed firmware image the usual cause is the signature not matching
  the OTP, or a format the device does not accept.
- `MHI did not enter READY state` means the SBL was accepted and the host waited for the device to signal
  readiness; the rest of the image is only transferred after that, so a timeout here stops everything.

The timeout is 90 seconds because ath12k sets it (`ath12k/mhi.c`), which explains the constant delay before
the driver gives up.
