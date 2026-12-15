# antsdr-fw-patch — ANTSDR E310 / E200 / E310v2 on plutosdr-fw v0.40

Fork of [MicroPhase/antsdr-fw-patch](https://github.com/MicroPhase/antsdr-fw-patch).
This branch ports the three MicroPhase targets to **plutosdr-fw v0.40**:
`ant` (ANTSDR E310 and its clones, Zynq 7020 + AD9361, Marvell 88E1512 Ethernet),
`e200` and `e310v2`.

| component | this branch | state |
|---|---|---|
| plutosdr-fw | v0.40 | |
| Linux | 6.12.77 | `ant` runs on hardware; `e200`, `e310v2` build only |
| rootfs | buildroot + br2-external, as in plutosdr-fw v0.40 | same |
| U-Boot | 2025.01 (the v0.40 tree), `zynq_{ant,e200,e310v2}_defconfig` | **builds; not yet run on any board** |
| HDL | `hdl_2026_r1`: `library/axi_vcxo_ctrl`, `projects/{ant,e200,e310v2}` | **rebased, never synthesized** |
| bitstream | reused from the MicroPhase v0.39 release | works with the 6.12 drivers on `ant` |

All three targets build from a clean clone with the steps below (firmware image, U-Boot
and its default environment). Only `ant` was run on hardware: two Hamgeek E310 boards (sold
as ANTSDR E310 clones, model string `Analog Devices ANTSDR Rev.C (Z7020-AD9361)`) with their
factory U-Boot (`v0.20-PlutoSDR`): boot from QSPI, Ethernet 1 Gbit/s with DHCP, AD9361 probe,
RX streaming, TX/RX over the air between the two boards (433.92 MHz and 2.45 GHz, both
antenna ports), the VCXO DAC attribute, firmware update over ssh from the running system,
warm reboot with the image extending past the 16 MiB flash boundary.

## What is and is not verified

- **Linux, rootfs, top-level build: verified on `ant` hardware.** Device trees, defconfigs,
  the `ad5660_mp` and `mpiio` drivers, Winbond QSPI extended-address handling, board files.
  No `e200` or `e310v2` board was available: those two are compile-tested only.
- **U-Boot: builds for all three targets, not run on hardware.** The port keeps the per-board
  variables when the environment version changes (`CONFIG_ADI_ENV_PRESERVE`), takes
  `modeboot` from the boot-mode pins as v0.39 did, and leaves the Pluto factory-reset button
  (MIO14) disabled. `make` without Vivado produces `u-boot.elf` and `uboot-env.dfu` only;
  `boot.frm` / `boot.dfu` need the FSBL, i.e. Vivado/Vitis. **The boards tested here still run
  their factory bootloader. Do not write `boot.frm` to a board unless you can recover it over
  JTAG or by booting from SD.**
- **HDL: rebased onto `hdl_2026_r1`, never built.** The block designs were compared
  statement by statement with MicroPhase's originals and with the v0.39 hardware handoff
  (same address map, interrupts, PS7 parameters), but no Vivado 2025.1 run was made: synthesis,
  timing and the resulting bitstream are untested. One deliberate difference from the v0.39
  bitstream: the TDD / DMA-sync wiring follows the current upstream `pluto` project. Until
  someone builds it, use the `system_top.xsa` of the MicroPhase **v0.39** release
  (`<target>.zip`, `build/system_top.xsa`); the 6.12 drivers work with that bitstream on `ant`
  (`axi_ad9361` 10.03, `axi_dds` 9.02).

## Fixes over the upstream patch

- **No Ethernet link with kernel >= 6.1 (affects the upstream v0.39 image on some boards).**
  The PHY node has `reset-gpios` without delays. Since 6.1 `m88e1510_config_init()` starts
  with the 88E1510 EEE errata sequence on hidden page 0xFF. Right after the hardware reset the
  page-select write is lost, the errata value `0x2159` lands in page 0 register 16 (Copper
  Specific Control 1) and sets *copper transmitter disable*; with the driver's own bits the
  register reads `0x2979` instead of `0x2860`, and the link never comes up. Fixed with
  `reset-assert-us = <10000>` / `reset-deassert-us = <100000>` in the PHY node.
- **Random MAC address.** The top-level Makefile renames the `axi` bus node to `amba` in the
  built device tree but left `/axi/...` in `aliases`, so an old U-Boot could not find
  `ethernet0` to set `local-mac-address`. The path strings are rewritten too.
- **DHCP on the Ethernet port.** `ipaddr_eth = dhcp` (u-boot env or `config.txt`) selects DHCP.
  Unset keeps the upstream static default `192.168.1.10`; `eth_gateway` is honoured when set.
- **Serial number.** The upstream v0.39 patch dropped the flash unique-ID read, so `hw_serial`
  (iiod context, USB serial string) was empty. The Winbond 64-bit unique id is read again and
  logged as `SPI-NOR-UniqueID`, where the init scripts pick it up.
- `platform_driver.remove` of `ad5660_mp` returns void (6.11+); `CONFIG_NOP_USB_XCEIV` is
  enabled because `USB_PHY` is select-only in 6.12 and `USB_ULPI` needs it.

## Known issues / not tested

- **A watchdog reset can leave the board dead until it is power-cycled.** Seen once on `ant`
  with this image and the factory bootloader: the watchdog daemon was killed, the SWDT reset
  the SoC and the board did not boot again (a normal `reboot` works). Cause not established;
  the suspicion is the QSPI flash staying in the upper 16 MiB bank or 4-byte mode, which only
  a power-on reset clears. Not checked whether the v0.39 image behaves the same.
- `e200` and `e310v2`: nothing was run on hardware (Ethernet through the gmii-to-rgmii
  bridge, USB, GPS UART, EEPROM, `mpiio`).
- The external band-control GPIOs were not exercised.
- No device tree describes the `axi_tdd` core of the bitstream (as in the MicroPhase patch).
- `update_from_github.sh` on the board is inherited from Pluto and would fetch ADI's Pluto
  firmware: do not use it on these boards.
- USB: the ULPI PHY and the gadget come up, but no host was connected. The mass-storage
  update path and USB networking are untested.
- The image is close to 16 MB. It works with the factory U-Boot of the tested boards, which
  reads the whole 32 MiB flash; check yours before flashing if it is different.
- `spi-nor: found w25q256, expected n25q256a` in dmesg is harmless (device tree inherited from Pluto).

## Build

No Vivado is needed as long as a prebuilt `system_top.xsa` is given.

```sh
sudo apt-get install git build-essential wget cpio unzip zip rsync bc file python3 \
  libssl-dev libncurses-dev device-tree-compiler u-boot-tools dfu-util flex bison mtools \
  libgnutls28-dev uuid-dev swig python3-dev python3-setuptools

git clone -b v0.40-hamgeek https://github.com/hartmanfrost/antsdr-fw-patch.git
cd antsdr-fw-patch
git submodule update --init --depth 1
git -C plutosdr-fw submodule update --init --depth 1   # not --recursive: u-boot's nested submodule has no URL
sh patch.sh ant        # or e200, e310v2; the patch set adds all three boards

cd plutosdr-fw
# as root add: export FORCE_UNSAFE_CONFIGURE=1
make TARGET=ant XSA_FILE=/path/to/v0.39/ant/build/system_top.xsa SKIP_LEGAL=1 \
  build/ant.frm build/ant.dfu build/uboot-env.dfu build/u-boot.elf
```

Result: `build/ant.frm` (about 16 MB; `e310v2.frm` about 17.7 MB).

With Vivado 2025.1 installed (`VIVADO_SETTINGS`), leaving out `XSA_FILE` builds the HDL
project of the target as well, and the default goal also produces `boot.frm` / `boot.dfu`.
That path is untested.

## Install

`ant.frm` only rewrites the firmware partition (`qspi-linux`); bootloader, environment and
jffs2 are untouched.

```sh
cat build/ant.frm | ssh root@<board> 'cat > /tmp/ant.frm && /sbin/update_frm.sh /tmp/ant.frm && reboot'
```

or copy `ant.frm` to the mass-storage drive and eject, as with a Pluto.

Keep a way back before you try it: dump the old firmware first
(`dd if=/dev/mtdblock3 bs=64k`), and have the UART console (the board's second USB-C,
115200 8N1) at hand. A board that boots but has no network can be restored over the console.
