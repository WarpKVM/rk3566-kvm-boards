# Known issues

Everything found while bringing up the RevA board, and where each one stands
in RevB. RevA was built and tested. **RevB has not been built**: its fixes are
in the design but not yet validated on hardware.

## Fixed in RevB (not yet validated)

| Issue on RevA | RevB |
|---|---|
| RGMII TX and RX not crossed between the SoC and the switch, so wired Ethernet could not pass data | Crossed over ([REVB-CHANGES.md](REVB-CHANGES.md), section 1) |
| DDR3L chip selects split across two ranks, so only 512 MB of the 1 GB was usable | Both DRAMs on CS0 and ODT0 (section 2) |
| HDMI input 5 V back-driven by the board, so HDMI_DET always read connected | Pull-ups moved to their own net (section 3) |
| Green RJ45 LEDs crossed between the jacks | Swapped (section 4) |
| VDD_GPU output parts too close together; a solder bridge shorted the GPU rail on one unit | Spaced apart (section 6) |
| PWR and RST silkscreen labels swapped: the button marked RST is the PMIC power key (S2), the one marked PWR is the SoC reset (S4) | Corrected (section 6) |

## Kept, with a software workaround

These are in RevB as they were in RevA. The device tree and image in this
repository already handle them.

| Issue | Workaround |
|---|---|
| C29 (100 nF) on the SPI flash's D3/HOLD# line corrupts quad reads (bits 3 and 7 read high), so U-Boot cannot load from the flash in x4 mode | Read the flash in x1 mode: `spi-rx-bus-width = <1>` in the kernel and U-Boot device trees. Writes and x1 reads are bit exact. Removing C29 enables quad reads. |
| The PMIC's 32 kHz output (through R30) reaches the WiFi module's HOST_WAKE_WL pad, which is not a clock input | The clock is never enabled. Fitting R30 as not-placed removes the path. |
| The SD card detect pin is claimed by both the `sdmmc0_det` pin group and `cd-gpios` | A harmless pinctrl warning at boot. Dropping `&sdmmc0_det` from the sdmmc0 pinctrl list removes it. |
| The RJ45 LED drivers are active high, but the switch's LED outputs start active low, so the LEDs read inverted until software sets the polarity. Two LED pins double as switch straps (MID29, DISAUTOLOAD) and can flash during reset | On RevA the image writes the switch's LED registers at boot (`rtl8363-leds.service`). On RevB the switch driver owns the switch and this is not yet done. |

## Not design faults

- On RevA the 120R 1.3A ferrites (FB4 to FB8, FB11, FB12) were missing from
  assembly because of a stock shortage. They are in the BOM; check they are
  fitted. Without them the USB PHY, MIPI and switch analog rails are unpowered.
- The magjacks (LINK-PP LPJG0926HENL) have the Bob Smith termination inside, so
  the board does not add one. VC1 to VC4 are only PoE centre taps: J2 takes them
  to the PoE module header J3, and J9 leaves them open.
- The AIC8800D40 WiFi module's SDIO data pads (18, 19) had a solder bridge on
  one unit; a reflow fixed it. Worth checking after assembly.

## Still open

These were noted on RevA and not changed in RevB. None stops the board working.

- **Switch reset RC (C81):** the reset timing at power up is marginal against
  the RTL8363NB datasheet.
- **Switch thermal path:** the RTL8363NB runs warm (up to about 0.9 W);
  thermal vias or copper under it would help.
- **WiFi power switch:** Q1, Q2, R1, R2 and R9 are not fitted and R21 (0 ohm)
  feeds the module directly, so the WIFI_3V3_PWR_EN GPIO does nothing.
- **WiFi PWR_KEY level:** the module datasheet (Dec 2023) puts PWR_KEY in the
  3.3 V domain, and the board drives it from a 1.8 V GPIO. It works (the
  threshold is 1.1 V).
- **HW_ID and BOM_ID dividers:** the SARADC divider resistors are too high in
  value, so the readings are skewed. Keep each divider at or under 10k total.
- **BT pairing and recovery on one button:** the BT pairing button also
  pulls the recovery key input, so one press reports both `KEY_BLUETOOTH` and
  `KEY_RESTART`. The intent was for this button to be the maskrom (USB
  download) button. Confirmed on RevA (2026-12-08).
- **USB host port hot-plug resets the board:** on RevA, hot-plugging a webcam
  or a phone into the host port reset the board on a USB-C supply. A device
  plugged in before power-up works. The host port has its own current-limited
  switch (SY6280AAC) on the power board, but all 5 V passes the TPS2121 power
  mux first, so the likely cause is that mux's current limit or the supply
  tripping. Not confirmed yet.
- **NPOR pull-up:** the SoC reset has no discrete pull-up. R65 (0 ohm) ties it
  to TSADC_SHUT_M0 (GPIO0_A1), which Linux drives high. A 10k pull-up to
  VCC3V3_PMU with R65 removed would be cleaner.

## Kernel notes

- Rockchip's develop-6.1 kernel needs the patches in [`bsp/patches/`](../bsp/patches/):
  the RK809 clock child never binds without the first one.
- The AIC8800 vendor driver forces the SDIO clock to 150 MHz behind the MMC
  core; the WiFi patch handles it.
- The video codec blocks need their `*_mmu` nodes enabled or the decoder oopses.
- HDMI-in audio is only picked up if the source is already sending audio
  when the cable is plugged in. If the source starts audio later (for
  example, a PC switching its sound output to this board), the RK628 never
  decodes the audio clock packets and `arecord` fails with "No such device".
  Re-plugging the HDMI input cable fixes it. Seen on RevA 2026-12-08.
- The capture input uses the RK628 driver's default EDID ("T749-fHD720",
  ID RKS628D), which other RK628 devices also use. A PC that has seen
  another RK628 product on the same port can show that product's name.
- The switch's second copper PHY answers as logical port 2, so the DSA user
  ports are `port@1` and `port@2`.
