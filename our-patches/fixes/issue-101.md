# 101: place-break on a finished place writes into another file

Issue #101. Branch `patch/101-place-break-finished`. Files: `racket/src/thread/place.rkt`.

## Problem

To wake up a place, Racket writes a byte to a pipe. After a place ended, its pipe was closed, but the number of the descriptor was still used. By then the number could belong to any file, pipe or socket that the program had opened.
`place-break` on a finished place wrote a `!` into it.

## Patch

When a place ends, its handle is cleared, with the lock held that a break also takes. A place without a handle is not woken up.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-101.rkt` | 1 of 3 checks fail | all 3 pass |
| `place.rktl` in Racket's suite, new cases | fail | pass |

The patch branch was also built by itself, and the first test passes there too.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 15 fixes of the second batch. Median of 7 runs and the range (`fixes/bench-issue-101.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| message to a place and back, us | 51.3 (50.7 to 53.1) | 51.3 (50.9 to 52.9) | -0.1% |
| start a place and wait for its end, ms | 148 (143 to 154) | 146 (141 to 157) | -1.6% |

No measurable cost.

## Alternatives and tradeoffs

- **Return early from `place-break`** when the place has a result. Fixes this case. Clearing the handle also covers other callers, for example a message to a place that is ending.
- **Tradeoff:** none found.

## Not tested

macOS, Windows, and Racket BC. On Windows the handle is an event and not a file, so the test is skipped there.
