# rattle-effects

One-shot effects, scoped resources and concurrent tasks for Rattle.

| Crate | Source | Use |
| --- | --- | --- |
| `effects` | [src/lib.rt](src/lib.rt) | Build a typed `Effect<A, E>` with `pure`, `fail` or `defer`. Compose with `map`, `flat_map`, `recover`, `traverse` and `sequence`. |
| `resource` | [resource/lib.rt](resource/lib.rt) | `bracket` gives the body a lease and releases acquired resources once, inner first, on success, typed failure or cancellation. |
| `concurrent` | [concurrent/lib.rt](concurrent/lib.rt) | Pass a shared stop request to scoped tasks with `both`, `race`, `within` and bounded `each`. See [examples and limits](concurrent/README.md). |

`run` consumes the effect and returns a `Result`. `run_until` returns
`None` on cancellation. It polls before inspecting the queue, so a stop
requested during the final step can still supersede a completed result.
Tasks stop cooperatively. A timeout can wait for a blocking task, and a
process abort or panic prevents cleanup.

## Run all three checks

Pass the directory containing the compiler executable `rattle` and its
`library/` sources. No prebuilt standard library is required.

```sh
bash check-all.sh /path/to/kit
```

The same command runs on x86-64 Linux (official kit) and Apple Silicon
macOS (unofficial kit, explicit `aarch64-macos` target). Both use
`--unproved -O3`. The checks provide runtime evidence only.

The script builds in temporary storage and stops on the first failure.
Core and resource checks run with a 256 KiB stack. Concurrent checks use
the default stack and verify that every resource closes and only the
calling thread remains. On macOS the script substitutes a thread counter
in a temporary copy of the check, using `ps -M` in place of Linux
`/proc/self/task`. The library sources and assertions stay the same.
