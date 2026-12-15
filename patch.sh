#!/bin/sh
# Apply the ANTSDR patches on top of the plutosdr-fw v0.40 submodule trees.
# Usage: sh patch.sh <ant|e200|e310v2>
#
# patch/antsdr/   patches shared by all three boards (one per tree: linux,
#                 br2-external, top-level Makefile + scripts). They add every
#                 board at once, so they are applied whatever the target.
# patch/<target>/ optional patches for this board only (e.g. hdl, u-boot).
#                 The tree is taken from the file name: NNNN-<tree>-*.patch,
#                 <tree> = linux | br2-external | hdl | u-boot (or uboot) | plutosdr-fw.
# A patch that is already applied is skipped, so the script can be run for
# another target on the same checkout.
set -e
target=${1:-}
case "$target" in
ant|e200|e310v2) ;;
*) echo "usage: sh patch.sh <ant|e200|e310v2>"; exit 1 ;;
esac
top="$(cd "$(dirname "$0")" && pwd)"

apply() { # <tree, relative to $top> <patch>
	if git -C "$top/$1" apply --check -R "$2" 2>/dev/null; then
		echo "== $1: $(basename "$2") (already applied)"
		return
	fi
	echo "== $1: $(basename "$2")"
	git -C "$top/$1" apply --check "$2"
	git -C "$top/$1" apply "$2"
}

tree_of() { # <patch file> -> tree, relative to $top
	case "$(basename "$1")" in
	[0-9][0-9][0-9][0-9]-linux-*)        echo plutosdr-fw/linux ;;
	[0-9][0-9][0-9][0-9]-br2-external-*) echo plutosdr-fw/br2-external ;;
	[0-9][0-9][0-9][0-9]-hdl-*)          echo plutosdr-fw/hdl ;;
	[0-9][0-9][0-9][0-9]-u-boot-*|[0-9][0-9][0-9][0-9]-uboot-*)
	                                     echo plutosdr-fw/u-boot ;;
	[0-9][0-9][0-9][0-9]-plutosdr-fw-*)  echo plutosdr-fw ;;
	*) echo "cannot tell the tree of $(basename "$1")" >&2; return 1 ;;
	esac
}

for p in "$top"/patch/antsdr/*.patch "$top/patch/$target"/*.patch; do
	[ -f "$p" ] || continue
	tree=$(tree_of "$p")
	apply "$tree" "$p"
done
echo "Patched. Build: cd plutosdr-fw && make TARGET=${target} XSA_FILE=/path/to/${target}/system_top.xsa"
