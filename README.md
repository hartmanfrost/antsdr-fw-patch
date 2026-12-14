# antsdr-fw-patch — `ant` (ANTSDR E310) on plutosdr-fw v0.40

Fork of [MicroPhase/antsdr-fw-patch](https://github.com/MicroPhase/antsdr-fw-patch).
This branch ports the **`ant`** target (ANTSDR E310 and its clones, Zynq 7020 + AD9361,
Marvell 88E1512 Ethernet) to **plutosdr-fw v0.40**:

| component | this branch |
|---|---|
| plutosdr-fw | v0.40 |
| Linux | 6.12.77 |
| rootfs | buildroot + br2-external, as in plutosdr-fw v0.40 |
| bitstream | **reused from the MicroPhase v0.39 release** (see below) |
| bootloader | **not ported**, boards keep the one they have |

Tested on two Hamgeek E310 boards (sold as ANTSDR E310 clones, model string
`Analog Devices ANTSDR Rev.C (Z7020/AD9363)`) with their factory U-Boot (`v0.20-PlutoSDR`):
boot from QSPI, Ethernet 1 Gbit/s with DHCP, AD9361 probe, RX streaming and a DDS tone through
the AD9361 digital loopback, firmware update over ssh from the running system, warm reboot
with the image extending past the 16 MiB flash boundary.

## What is and is not ported

- **Ported and tested:** Linux (device tree, defconfig, `ad5660_mp` driver, Winbond QSPI
  extended-address handling), the root filesystem board files, the top-level build target.
- **Not ported: HDL.** v0.40 moves to `hdl_2026_r1` / Vivado 2025.1. The MicroPhase HDL patch
  is written for the v0.39 tree and was not rebased (no Vivado here to verify it). Build with
  the `system_top.xsa` from the MicroPhase **v0.39** release (`ant.zip`, `build/system_top.xsa`).
  The 6.12 drivers work with that bitstream (`axi_ad9361` 10.03, `axi_dds` 9.02).
- **Not ported: U-Boot.** v0.40 replaces `u-boot-xlnx` with u-boot 2025.01. Only `mkimage`
  is built from that tree; `boot.frm` / `uboot-env` are not produced for `ant`
  (`FIRMWARE_ONLY` in `scripts/ant.mk`). Do not flash a Pluto bootloader to these boards.
- **Other targets** (`e200`, `e310v2`) are not on this branch; use upstream for them.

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

- RF was only checked through the AD9361 digital loopback, not over the air; the external
  band-control GPIOs were not exercised.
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
sh patch.sh ant

cd plutosdr-fw
# as root add: export FORCE_UNSAFE_CONFIGURE=1
make TARGET=ant XSA_FILE=/path/to/v0.39/ant/build/system_top.xsa SKIP_LEGAL=1 build/ant.frm build/ant.dfu
```

Result: `build/ant.frm` (about 16 MB).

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
