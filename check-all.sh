#!/bin/bash
# Build each check from source with the same kit and target, without a cache.
set -euo pipefail
root=$(cd "$(dirname "$0")" && pwd)
kit=$(cd "${1:?usage: bash check-all.sh KIT}" && pwd)
case "$(uname -s)-$(uname -m)" in
  Linux-x86_64) target=x86_64-linux; platform= ;;
  Darwin-arm64) target=aarch64-macos; platform=mac ;;
  *) echo "Unsupported host: $(uname -sm)" >&2; exit 2 ;;
esac
work=$(mktemp -d "${TMPDIR:-/tmp}/rattle-effects.XXXXXX")
work=$(cd "$work" && pwd)
trap 'rm -rf -- "$work"' EXIT
export TMPDIR=$work
cd "$kit"
libs=()
deps=
for crate in core os access global alloc heap std; do
  libs+=("$crate=library/$crate/src/lib.rt$deps")
  deps="$deps,$crate"
done
libs+=("effects=$root/src/lib.rt,core,std")
for module in src resource concurrent; do
  echo "Checking $module on $target (--unproved)"
  check="$root/$module/check.rt"
  inputs=("${libs[@]}")
  uses=core,std,effects
  if [[ $module != src ]]; then
    inputs+=("$module=$root/$module/lib.rt,$uses")
    uses="$uses,$module"
  fi
  if [[ $module == concurrent && $target == aarch64-macos ]]; then
    # The Linux thread leak assertion counts /proc/self/task. macOS uses
    # one row per thread from ps -M, counted by the parent shell below.
    sed '/^fn threads() -> usize /d' "$check" > "$work/concurrent.rt"
    cat >> "$work/concurrent.rt" <<'RT'

fn threads() -> usize {
    std::fs::write("request", b"threads").unwrap();
    for _ in 0..500 {
        if let Ok(answer) = std::fs::read_to_string("count") {
            std::fs::remove_file("count").unwrap();
            return answer.trim().parse::<usize>().unwrap();
        }
        std::thread::sleep(ms(10));
    }
    panic!("no thread count from ps");
}
RT
    check="$work/concurrent.rt"
  fi
  ./rattle build --unproved -O3 ${platform:+--target "$target"} --crate-name check \
    --output "$work/$module" --library-crates core,os,access,global,alloc,heap,std \
    "${inputs[@]}" "check=$check,$uses"
  if [[ $module != concurrent ]]; then
    ( ulimit -s 256; "$work/$module" )
  elif [[ $target == aarch64-macos ]]; then
    (
      cd "$work"
      ./concurrent &
      pid=$!
      while kill -0 "$pid" 2>/dev/null; do
        if [[ -f request ]]; then
          rm request
          /bin/ps -M -p "$pid" | awk 'END {print NR-1}' > count.tmp
          mv count.tmp count
        fi
        sleep 0.05
      done
      wait "$pid"
    )
  else
    "$work/$module"
  fi
done
echo "All three behavioral checks passed on $target (--unproved). No implementation proofs were checked."
