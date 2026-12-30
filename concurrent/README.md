# concurrent: work side by side, stopped on request, always waited for

    let stop = Stop::new();
    let answer = within(&stop, Duration::from_millis(200), |s|
        both(s, |s| run(s, read_votes()), |s| race(s, from_cache, from_disk)));

| Function | What it gives |
|---|---|
| `run(stop, effect)` | the effect's ending; the request to stop is looked at before each unmasked step |
| `both(stop, a, b)` | both values, or the first side in time that ended without one |
| `race(stop, a, b)` | whichever ends first, by value or by failure; a side that gives up does not win |
| `within(stop, long, task)` | the value, or `None` when the time was up; takes no thread |
| `each(stop, hands, items, task)` | the values in order, on at most `hands` threads |
| `pause(stop, long)` | a wait that sees the request every 2 ms |

A task is a function from `&Stop` to an `Ending`: `Value`, `Failed` or `Cancelled`.

## Why functions and not effects

A step inside an `Effect` cannot see whether its interpreter was asked to stop, so a `both` written as an effect would
let its two sides run on after a cancellation outside. Passing `Stop` down closes that hole at every depth. It also
lets tasks borrow from the caller, which an `Effect` cannot. Effects take part through `run`.

## Which result wins at the deadline

`within` waits for the task. A returned value or typed failure stands even
after expiry. For `Cancelled`, a parent stop observed when handling the result
wins. Otherwise, if the deadline has elapsed, the result is `Value(None)`,
even when the task cancelled independently. Earlier cancellation stays
`Cancelled`. If the deadline overflows the clock, the task runs with the
parent stop alone.

## Limits

- **Threads, not fibers.** A `both` of two empty tasks costs 38 to 92 µs on the shared server, nearly all of it the
  thread. Cats Effect starts fibers far more cheaply and holds many thousands. Use this for tens of tasks that wait or
  work for milliseconds, and never inside a kernel rule.
- **Stopping is a request.** A task that never looks is waited for without end, by `within` too. What must be cut off
  hard needs a process around it, as the bridge to Node is.
- **A blocking read or lock does not see the request.** Give it a limit of its own.
- **A panic in any side ends the program,** without giving anything back (`check panic` shows it). So does a system
  that has no thread left.
- **One failure is reported.** A failure that comes after the deciding one, or after a cancellation, is dropped.
- **Even races are not fair.** The first side runs in the caller's thread and mostly wins (4,774 and 4,983 of 5,000).
- **Unproved.** Behavior checked on Linux x86-64 and macOS arm64 with `check-all.sh`.

## Checks

`./check.sh` (6 s) runs each promise above, then 4 s of chance: three levels deep, stopped from outside at any moment.
In the run of 29 December, 1,578 rounds opened 6,840 doors; all were shut and one thread was left. Five versions broken
on purpose all fail it: no request from the parent, a loser that runs on, values out of order, a late finish thrown
away, and the wrong side's failure reported.
