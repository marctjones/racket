# 108: subprocess: a failed start leaks file descriptors

Issue #108. Branch `patch/108-subprocess-close-pipes`. Files: `racket/src/rktio/rktio_process.c`.

## Problem

`subprocess` makes up to three pipes. When the second or third can't be made, because no descriptors are left, the ones already made stayed open. So the failure made the shortage worse, and the program didn't recover: with 5 descriptors free, one failed call took 4 of them for good.

## Patch

Each early return closes the pipes that this call made. Ports that the program passed in stay open.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-108.rkt` | 4 of 5 checks fail | all 5 pass |
| `racket/subprocess.rktl` in Racket's suite, new cases | fail | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 13 fixes of the sixth batch. Median of 7 runs and the range (`fixes/bench-issue-108.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| start and wait, ms | 3.34 (3.11 to 3.74) | 3.53 (3.4 to 3.61) | +5.8% |

The median is 6% higher, about 0.2 ms, and the ranges overlap. The patch changes only what happens after a failure.

## Alternatives and tradeoffs

- **One cleanup block at the end with `goto`.** Easier to keep right when a fourth case is added, but it moves more code, and two other patches (138 and 230) change the same function.
- **Tradeoff:** none found.

## Not tested

macOS, Windows, and Racket BC. The Windows code takes the same path, but it was not compiled or run there.
