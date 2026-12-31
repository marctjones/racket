# 15: an error in a UDP send event ends the process

Issue #15. Branch `patch/15-udp-send-lock`. Files: `racket/src/io/network/udp-send.rkt`.

## Problem

An error in `udp-send-evt` or `udp-send-to-evt`, such as a closed socket, raised an exception as it should, and then the process ended at the next thread switch. `udp-send*` did the same when the system could not take the message yet.
Both left without releasing a lock.

A send event that has to wait also waited for a message to arrive, not for room to send. And the error for a message that was sent only in part would have failed itself, because it joined a number to a string.

## Patch

Both ways out release the lock. The event waits for room to send, and the message of the error is built from a string.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-15.rkt` | 4 of 5 checks fail | all 5 pass |
| `udp.rktl` in Racket's suite, new cases | the process ends | pass |
| `udp-send*` with a system call that says "try again", made with a preloaded C library on Linux | the process ends | returns `#f` |

The patch branch was also built by itself, and the first test passes there too.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 15 fixes of the second batch. Median of 7 runs and the range (`fixes/bench-issue-15.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| udp-send-to, us | 66.9 (65.8 to 69.8) | 67.9 (67.0 to 70.4) | +1.6% |
| udp-send*, us | 2.26 (2.22 to 2.39) | 2.27 (2.20 to 2.33) | +0.3% |
| udp-send-evt, us | 2.76 (2.69 to 2.88) | 2.77 (2.72 to 2.87) | +0.4% |
| udp-send-to-evt, us | 69.9 (67.6 to 71.7) | 70.2 (69.0 to 71.2) | +0.5% |

No measurable cost.

## Alternatives and tradeoffs

- **Release the lock in one place** around the whole function. The function also waits and tries again, so it would need more restructuring.
- **Tradeoff:** none found.

## Not tested

macOS, Windows, and Racket BC. The change from waiting for input to waiting for output was not tested by itself, because a local socket hardly ever has to wait.
