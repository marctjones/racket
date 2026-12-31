# 266: udp-send of an empty message never returns

Issue #266. Branch `patch/266-udp-send-empty`. Files: `racket/src/io/network/udp-send.rkt`.

## Problem

Sending an empty message sent it again and again, and the call never returned. The receiver got as many copies as its buffer holds. `udp-send*` sent the message and returned `#f`, which means that nothing was sent.

The code took "0 bytes sent" to mean that the message could not be sent yet. For an empty message 0 bytes is success.

## Patch

0 means "not yet" only when there is something to send.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-266.rkt` | 6 of 6 checks fail, then it stops with an error | all 13 pass |
| `udp.rktl` in Racket's suite, new cases | fail | pass |

The patch branch was also built by itself, and the first test passes there too.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 15 fixes of the second batch. Median of 7 runs and the range (`fixes/bench-issue-266.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| udp-send-to, us | 67.8 (66.7 to 71.1) | 67.9 (67.4 to 69.3) | +0.1% |
| udp-send*, us | 2.31 (2.25 to 2.44) | 2.27 (2.23 to 2.35) | -1.4% |
| udp-send-evt, us | 2.80 (2.75 to 3.08) | 2.82 (2.69 to 2.95) | +0.6% |
| udp-send-to-evt, us | 71.4 (68.7 to 73.3) | 71.5 (69.0 to 75.4) | +0.1% |

No measurable cost.

## Alternatives and tradeoffs

- **Tell the two cases apart in C.** Exact, but it changes the meaning of a function that other code uses.
- **Tradeoff:** if the system can't take an empty message at that moment, it counts as sent and is lost. UDP doesn't promise delivery, so programs have to cope with that anyway.

## Not tested

macOS, Windows, and Racket BC.
