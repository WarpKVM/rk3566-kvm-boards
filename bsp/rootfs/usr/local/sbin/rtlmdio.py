#!/usr/bin/env python3
"""Bit-banged MDIO (clause 22) on GPIO4_B6 (MDC) / GPIO4_B7 (MDIO) plus the
Realtek RTL836x indirect register protocol, for poking the RTL8363NB while
gmac1 is disabled.  Usage:
  rtlmdio.py read  <reg-hex> [<reg-hex> ...]
  rtlmdio.py write <reg-hex> <val-hex>
  rtlmdio.py phy   <phyaddr> <reg>          # raw clause-22 read
"""
import sys, time, gpiod

CHIP, MDC, MDIO_L = "gpiochip4", 14, 15   # GPIO4_B6, GPIO4_B7
PHYAD = 0                                 # MID29 strapped low -> MDIO id 0
# Realtek indirect access (drivers/net/dsa/realtek/realtek-mdio.c)
CTRL0_REG, START_REG, CTRL1_REG = 31, 29, 21
ADDRESS_REG, DATA_WRITE_REG, DATA_READ_REG = 23, 24, 25
START_OP, ADDR_OP, READ_OP, WRITE_OP = 0xFFFF, 0x000E, 0x0001, 0x0003

chip = gpiod.Chip(CHIP)
mdc = chip.get_line(MDC)
mdio = chip.get_line(MDIO_L)
mdc.request(consumer="rtlmdio", type=gpiod.LINE_REQ_DIR_OUT, default_vals=[0])
mdio.request(consumer="rtlmdio", type=gpiod.LINE_REQ_DIR_OUT, default_vals=[1])
mdio_is_out = True

def d(): pass  # gpiod syscalls are slow enough; no extra delay needed

def clk():
    mdc.set_value(1); d(); mdc.set_value(0); d()

def out_bits(val, n):
    global mdio_is_out
    if not mdio_is_out:
        mdio.release(); mdio.request(consumer="rtlmdio", type=gpiod.LINE_REQ_DIR_OUT, default_vals=[1]); mdio_is_out = True
    for i in range(n - 1, -1, -1):
        mdio.set_value((val >> i) & 1); clk()

def in_bits(n):
    global mdio_is_out
    if mdio_is_out:
        mdio.release(); mdio.request(consumer="rtlmdio", type=gpiod.LINE_REQ_DIR_IN); mdio_is_out = False
    v = 0
    for _ in range(n):
        mdc.set_value(1); d(); v = (v << 1) | mdio.get_value(); mdc.set_value(0); d()
    return v

def c22_write(phy, reg, val):
    out_bits(0xFFFFFFFF, 32); out_bits(0b0101, 4); out_bits(phy, 5); out_bits(reg, 5); out_bits(0b10, 2); out_bits(val & 0xFFFF, 16)
    in_bits(1)  # release the bus (one idle clock)

def c22_read(phy, reg):
    out_bits(0xFFFFFFFF, 32); out_bits(0b0110, 4); out_bits(phy, 5); out_bits(reg, 5)
    in_bits(1)              # turnaround: PHY drives 0
    v = in_bits(16); in_bits(1)
    return v

def rtl_read(addr):
    c22_write(PHYAD, START_REG, START_OP); c22_write(PHYAD, CTRL0_REG, ADDR_OP)
    c22_write(PHYAD, ADDRESS_REG, addr); c22_write(PHYAD, CTRL1_REG, READ_OP)
    return c22_read(PHYAD, DATA_READ_REG)

def rtl_write(addr, val):
    c22_write(PHYAD, START_REG, START_OP); c22_write(PHYAD, CTRL0_REG, ADDR_OP)
    c22_write(PHYAD, ADDRESS_REG, addr); c22_write(PHYAD, DATA_WRITE_REG, val); c22_write(PHYAD, CTRL1_REG, WRITE_OP)

if __name__ == "__main__":
    a = sys.argv[1:]
    if not a: print(__doc__); sys.exit(1)
    if a[0] == "phy":
        print(f"phy{int(a[1])} reg{int(a[2])} = 0x{c22_read(int(a[1]), int(a[2])):04x}")
    elif a[0] == "read":
        for r in a[1:]:
            print(f"0x{int(r,16):04x} = 0x{rtl_read(int(r,16)):04x}")
    elif a[0] == "write":
        r, v = int(a[1], 16), int(a[2], 16)
        rtl_write(r, v); print(f"0x{r:04x} <= 0x{v:04x}, readback 0x{rtl_read(r):04x}")
