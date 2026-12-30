#!/bin/bash
# check.sh [OUT]     Builds the core, this module and check.rt with the official compiler, unproved, and runs them.
# KIT holds rattle and library/. STD contains prebuilt standard library interfaces.
# LIB another lib.rt to put to the same checks.
set -euo pipefail
kit=$(realpath "${KIT:?set KIT}") std=$(realpath "${STD:?set STD}")
here=$(realpath "$(dirname "$0")"); work=$(mktemp -d); trap 'rm -r "$work"' EXIT; out=$(realpath -m "${1:-$work/check}")
crates=(); for c in core os access global alloc heap std; do crates+=("$c=$std/$c.rti"); done
TMPDIR=$work "$kit/rattle" build --unproved -O3 --crate-name check --output "$out" --library-crates core,os,access,global,alloc,heap,std \
  "${crates[@]}" "effects=$here/../src/lib.rt,core,std" "concurrent=${LIB:-$here/lib.rt},core,std,effects" "check=$here/check.rt,core,std,effects,concurrent"
"$out"
