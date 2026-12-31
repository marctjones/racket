# 226: parallel threads that use the same input port can freeze Racket

Issue #226. Branch `patch/226-port-lock-freeze`. File: `racket/src/io/port/lock.rkt`.

## Problem

When parallel threads (`#:pool`) use one input port, and one of them waits with an event such as `read-bytes-line-evt`, or asks for `port-closed-evt`, the whole of Racket
can stop for good with one processor fully busy. It is rare in ordinary use. Racket's own `portlib.rktl` has the same pattern, and froze once here.

The state of a port's lock is `#t` when it is taken and nobody waits for it. `port-lock-require-atomic!`, which the holder of the lock calls, changes
`#t` to `'to-atomic` in a loop that tries until it succeeds. A thread that starts to wait at that moment replaces `#t` with a record. It is
never `#t` again while the lock is held, and so the loop never ends. A debugger showed frozen processes in exactly this loop.

## Patch

When the change fails, the state is read again and the function starts over. The record is then handled by the case that is there for it.
The two other loops in the function are written the same way now. No way to freeze in those was found.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/port-lock-freeze.rkt`: one thread asks for `port-closed-evt` while another reads, 2,000 fresh ports in each of 100 batches | froze in the first batch, 6 runs of 6 | finished, 4 runs of 4 |
| Six threads that wait for `read-bytes-line-evt`, up to 40,000 rounds in each of three processes | six of six processes froze, after 6,100 to 24,200 rounds | none froze; stopped after 25,000 rounds each |
| `portlib.rktl` in Racket's suite, with a new case: one batch of the first test | freezes | passes |

The first test brings both threads to the port at the same moment, which makes a rare fault a sure one on this machine. It needs two processors.
Racket's `port`, `portlib` and `sync` tests pass with the patch.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. Median of 11 runs and the range (`fixes/bench-port-lock.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| A progress event for a port, ns | 44.8 (40.8 to 57.4) | 49.3 (40.7 to 52.1) | +10.0% |
| 6 threads read lines from one port, us | 129 (112 to 144) | 130 (113 to 162) | +1.0% |
| 6 parallel threads read lines from one port, us | 4122 (3519 to 5013) | 4188 (3527 to 5069) | +1.6% |

No measurable cost. The 5 ns in the first row are within the spread of both builds, and when the change succeeds at once, which is nearly
always, the patched code does the same steps.

## Alternatives and tradeoffs

- **Always use the record, and never the quick states.** Simpler to reason about, but every use of a port would pay for a mutex.
- **Retry in the loop, but read the state each time.** The same thing in more lines.
- **Tradeoff:** none known. It could only matter to a program that would have frozen.

## Not tested

macOS and Windows. Racket BC doesn't have this code.
