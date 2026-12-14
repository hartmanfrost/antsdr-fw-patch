#!/bin/sh
# Apply the board patches on top of the plutosdr-fw v0.40 submodule tree.
# Usage: sh patch.sh ant
set -e
target=${1:-ant}
dir="$(cd "$(dirname "$0")" && pwd)/patch/${target}"
[ -d "$dir" ] || { echo "no patches for target '${target}' on this branch (only: ant)"; exit 1; }

apply() { # <tree> <patch>
	echo "== $1: $(basename "$2")"
	git -C "$1" apply --check "$2"
	git -C "$1" apply "$2"
}

apply plutosdr-fw/linux        "$dir/0001-linux-add-ant-support.patch"
apply plutosdr-fw/br2-external "$dir/0001-br2-external-add-ant-board.patch"
apply plutosdr-fw              "$dir/0001-plutosdr-fw-add-ant-target.patch"
echo "Patched. Build: cd plutosdr-fw && make TARGET=${target} XSA_FILE=/path/to/system_top.xsa"
