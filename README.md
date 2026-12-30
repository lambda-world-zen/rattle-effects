# rattle-effects

One-shot effects, scoped resources and concurrent tasks for Rattle.

| Crate | Source | Use |
| --- | --- | --- |
| `effects` | [src/lib.rt](src/lib.rt) | Build a typed `Effect<A, E>` with `pure`, `fail` or `defer`. Compose with `map`, `flat_map`, `recover`, `traverse` and `sequence`. |
| `resource` | [resource/lib.rt](resource/lib.rt) | `bracket` gives the body a lease and releases acquired resources once, inner first, on success, typed failure or cancellation. |
| `concurrent` | [concurrent/lib.rt](concurrent/lib.rt) | Pass a shared stop request to scoped tasks with `both`, `race`, `within` and bounded `each`. See [examples and limits](concurrent/README.md). |

`run` consumes the effect and returns a `Result`. `run_until` returns
`None` on cancellation. An effect with no step left has finished and
returns its result even if a stop was requested (law 14).
`acquire.acquiring(then)` runs every step of `acquire`, and then `then`,
as one region that cannot be cancelled. A stop requested before
`acquire` starts still stops it, and whatever `then` returns can be
cancelled. `bracket` relies on this, so a stop can't land between
acquiring a resource and owning its release.
Tasks stop cooperatively. A timeout can wait for a blocking task, and a
process abort or panic prevents cleanup.

## Composition and cancellation

Compare the composition laws using pure plan builders and uninterrupted
`run`. A poll can distinguish two plans with the same result. For example,
a deferred success completes after one poll. Appending `flat_map(Task::pure)`
adds a step, so a stop at the second poll can cancel the longer plan.
Each `FnOnce` continuation runs at most once. The `FnMut` generator in
`traverse` runs once per reached item and can retain state between items.

Keep `Lease::with` short. It holds the slot mutex throughout the callback.
Re-entering through any clone can deadlock, and waiting delays release.
The callback receives `&mut R`. If it replaces the value, the finalizer
receives the replacement and the caller must handle the original.
After release, all clones return `None`.

## Stack limits

Prefer appending steps or returning the next plan on demand. On Linux
with a 256 KiB stack, the core check runs a million steps both ways.
It also runs 100,000 callbacks each owning the next prebuilt plan.
Giving up such a chain early, or dropping it unrun, releases the nested
plans one at a time from a per-thread worklist instead of recursively:
every level is dropped once, outermost first, and a bracket's inner
release still comes before its outer one. The check does this at depth
100,000 on 256 KiB, where the earlier recursive release trapped. The only
order that moved is when a nested plan drops relative to the other values
its own callback captured; no law states that order. A callback's own
captures can still recurse if they are deep structures of their own, so
this gives no portable safe depth for those.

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
