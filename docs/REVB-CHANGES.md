# RevB changes

RevA was built and brought up. Every fault found on it is listed in
[KNOWN-ISSUES.md](KNOWN-ISSUES.md). RevB fixes the ones below. **RevB has not
been built yet**, so each change here is fixed in the design but not yet
validated on hardware.

The USB and power board changes with it, from RevA to RevA.2 (also not yet
built): see [Power board RevA.2](#power-board-reva2) at the end.

## 1. RGMII TX/RX crossover (SoC to Ethernet switch)

**RevA problem:** the RK3566 GMAC1 and the RTL8363NB switch (U6) were wired TX
to TX and RX to RX. A MAC to MAC RGMII link needs a crossover, so no data could
pass.

**RevB change:** all 12 signals cross over. Net names follow the SoC.

| Net | SoC (U1) GMAC1 pin | Switch (U6) pin |
|---|---|---|
| RGMII0-TXD0 to TXD3 | TXD0 to TXD3 | RG1_RXD0 to RG1_RXD3 (50, 51, 52, 53) |
| RGMII0-RXD0 to RXD3 | RXD0 to RXD3 | RG1_TXD0 to RG1_TXD3 (45, 44, 43, 42) |
| RGMII0-TXCTL | TXEN | RG1_RXCTL (49) |
| RGMII0-RXCTL | RXDV | RG1_TXCTL (46) |
| RGMII0-TXCK, R10, RGMII0-TXCK_2 | TXCLK | RG1_RXCLK (48) |
| RGMII0-RXCK, R17, RGMII0-RXCK_2 | RXCLK | RG1_TXCLK (47) |

- The two 22 ohm clock series resistors sit at the driving end of each clock:
  R10 near the SoC and R17 near the switch. C259 moved with R10.
- Rerouted at the switch end and length matched. Lengths including vias:
  - Switch to SoC: RXD0 to RXD3 and RXCTL are 21.5 to 22.6 mm, the clock 21.0 mm.
  - SoC to switch: TXD1 to TXD3 are 20.0 mm, TXCTL 20.2 mm, TXD0 21.6 mm, the
    clock 20.4 mm.

**Firmware:** the traces add no clock delay. Set the RGMII TX and RX delays in
the switch or in the GMAC device tree node.

## 2. DDR3 chip select and ODT

**RevA problem:** U19 (the upper 16 bits) was on DDR3_CS1N and DDR3_ODT1,
which made it a second rank. With one 32-bit rank the controller drives only
CS0 and ODT0, so U19 was never selected: the board trained as 16-bit and Linux
saw 512 MB of the fitted 1 GB.

**RevB change:**

- U19 CS# moved to **DDR3_CS0N**, shared with U18.
- U19 ODT moved to **DDR3_ODT0**, shared with U18.
- The SoC's DDR3_CS1N (ball A3) and DDR3_ODT1 (ball B3) are unconnected and
  their old traces removed.
- CS0N and ODT0 branch to both chips (about 39 mm including vias), inside the
  shared command group. The other command lines are 41 to 45 mm and the clock
  43.9 mm.

**Firmware:** none. The Rockchip DDR init detects the rank and width.

## 3. HDMI input detect

**RevA problem:** D12 (SD103AX) fed the board's own 5 V (VCC5V0_SYS) onto
VCC5V_HDMI_RX. That held the HDMI input's 5 V pin at about 4.6 V with no cable,
so the detect transistor Q4 was always on and HDMI_DET always read connected.
It also pushed 5 V back out of the connector into the source.

**RevB change:**

- D12 and the DDC pull-ups (R226, R228, 1.8k) are on their own net, which feeds
  the DDC/EDID pull-ups from the local 5 V.
- R27 (0 ohm, not fitted) can join that net to VCC5V_HDMI_RX if ever needed.
- VCC5V_HDMI_RX now carries only the cable's 5 V: J7, C279, C280, and R102 to
  Q4's base.

**Optional, not in RevB:** a 10k from Q4's base to GND, and R11 changed from
100k to 10k (still on VCC3V3_PMU). Neither is needed to fix the RevA fault.

## 4. RJ45 link and activity LEDs

**RevA problem:** each jack's green LED showed the other port. J2 (left)
carries port 3's pairs but its green LED was driven by port 1, and J9 (right)
the reverse.

**RevB change:** the green LED feeds are swapped:

- R5, Q8, J2 green now come from **P3_LED_G**.
- R110, Q10, J9 green now come from **P1_LED_G**.
- The yellow LEDs were already correct.

## 5. Front and back status LEDs (LED4, LED5, LED6)

The red/blue/yellow LED (TJ-S1615CY6TGLCCYRYB-A5) is replaced with a
red/green/blue LED (A-SP1103R6GHB1W-C01-2C). The drive channels map to new
colours:

| Drive resistor | LED4 | LED5 | LED6 | RevA colour | RevB colour |
|---|---|---|---|---|---|
| Channel 1 | R148 | R157 | R137 | Red | **Green** |
| Channel 2 | R147 | R156 | R140 | Blue | **Red** |
| Channel 3 | R150 | R158 | R138 | Yellow | **Blue** |

**Firmware:** the LED colour mapping in the device tree follows the RevB
colours. The control nets keep their RevA names (`LED_*_R`, `LED_*_B`,
`LED_*_Y`).

## 6. SARADC input capacitors

RevA left the 1 nF capacitors on all four SARADC inputs unfitted. Each input
is driven through about 10 kΩ, so without a local capacitor the ADC's sampling
capacitor drags the pin down on every conversion and readings come out low or
noisy. RevB fits all four (C33, C37, C40, C131), as Rockchip's RK3566 hardware
design guide asks. This is a BOM change only. The 10 µs time constant doesn't
affect the buttons or the recovery check at boot.

## 7. Ethernet switch straps

Two of the RTL8363NB's green LED pins also set its configuration at power-up,
through a 4.7 kΩ pull-up or pull-down (datasheet Table 8):

| Pin | Strap | Setting | Fitted |
|---|---|---|---|
| 66 (P3LED0) | DISAUTOLOAD | Pulled up: EEPROM auto-load off (there's no EEPROM) | R231 |
| 69 (P1LED0) | MID29 | Pulled down: MDIO PHY ID 0, which the device tree expects | R19 |

These are the same settings as RevA and our 4K board. When the green LEDs were
swapped for RevB, the strap resistors moved with the LED nets, so RevB fits
R19 and R231 and leaves R224 and R225 off. The first version of these files we
published had that backwards (both straps inverted), so if you downloaded the
BOM before 2026-12-09, grab it again.

## 8. Layout and labels

- **VDD_GPU spacing:** the parts around the VDD_GPU regulator output (L34, C137,
  C139, C145) moved apart. On the RevA unit a solder bridge there shorted the
  GPU rail to ground.
- **PWR and RST labels:** the silkscreen labels were swapped on RevA. They are
  corrected in RevB.

## Power board RevA.2

**RevA problem:** PoE power did not work. The PoE converter's output (MP8007)
starts above 5 V with no load and tripped the overvoltage protection of the
TPS2121 power switch (U3), even though it settles to 5 V as soon as a load is
across it.

**RevA.2 change:** the TPS2121's input priority is swapped so PoE is the
preferred input, with USB-C power in as the second input.
