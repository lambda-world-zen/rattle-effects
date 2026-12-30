#!/bin/bash
# bash check.sh KIT WORK
set -euo pipefail
src=$(cd "$(dirname "$0")" && pwd)
kit=$(cd "$1" && pwd)
mkdir -p "$2"
work=$(cd "$2" && pwd)
cd "$kit"
libs=()
deps=
for crate in core os access global alloc heap std; do
    libs+=("$crate=library/$crate/src/lib.rt$deps")
    deps="$deps,$crate"
done
TMPDIR="$work" ./rattle build --unproved -O3 --crate-name check \
    --output "$work/check" --library-crates core,os,access,global,alloc,heap,std \
    "${libs[@]}" "effects=$src/lib.rt,core,std" "check=$src/check.rt,core,std,effects"
ulimit -s 256
"$work/check"
