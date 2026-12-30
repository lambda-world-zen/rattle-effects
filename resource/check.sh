#!/bin/bash
# bash check.sh KIT WORK — builds the core, this crate and its checks in one build, runs them on a 256 KiB stack.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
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
TMPDIR="$work" ./rattle build --unproved -O3 --crate-name check ${RATTLE_TARGET:+--target "$RATTLE_TARGET"} \
    --output "$work/check" --library-crates core,os,access,global,alloc,heap,std \
    "${libs[@]}" "effects=$here/../src/lib.rt,core,std" "resource=$here/lib.rt,core,std,effects" \
    "check=$here/check.rt,core,std,effects,resource"
ulimit -s 256
"$work/check"
