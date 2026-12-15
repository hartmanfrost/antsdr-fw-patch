#!/bin/sh
# Drop the applied patches again (reset the submodule trees).
set -e
cd plutosdr-fw
for d in linux br2-external u-boot hdl .; do
	git -C "$d" reset --hard -q
	git -C "$d" clean -fdq -e buildroot/output -e buildroot/dl -e build
done
