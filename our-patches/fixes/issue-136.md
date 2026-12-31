# 136: a short sleep left Windows' timer at a high rate

Issue #136. Patch: branch `patch/136-timer-rate` (`racket/src/rktio/rktio_poll_set.c`).

## Problem

Windows normally wakes programs every 15.6 ms. For a sleep under 32 ms Racket asks for a faster timer, and withdraws that afterwards. Windows wants the same number in both calls. Racket computed it in two ways, a quarter of the time and half of it, so for 8 to 31 ms the numbers differed and the request stayed. The timer then ran at up to 1,000 times a second for as long as Racket did, which costs power.

## Patch

One function computes the number for both calls.

## Tests, before and after

`our-patches/tests/issue-136.rkt` counts the requests that are still open after 20 sleeps. Windows Server 2022, plain 9.4 and patched built on the same machine, Racket CS and BC:

| Length of the sleep | Without the patch | With it |
|---|---|---|
| 1, 4 and 40 ms | 0 | 0 |
| 8, 12, 16, 20 and 28 ms | 20 | 0 |

The branch has a test in Racket's own suite, `thread.rktl`.

## Performance, before and after

| Medians, Racket CS | Without | With |
|---|---|---|
| `(sleep 0.001)` | 1.02 ms | 1.02 ms |
| `(sleep 0.01)` | 10.7 ms | 10.2 ms |

## Alternatives and tradeoffs

- **A timer of high resolution** (`CREATE_WAITABLE_TIMER_HIGH_RESOLUTION`, since Windows 10 1803), which needs no request at all. Better, but it changes how Racket waits.
- **What changes for programs:** some may have had exact longer sleeps by accident, because an earlier short one left the timer fast. A sleep of 32 ms or more can now be up to 15.6 ms late again, as intended.

## Not tested

The effect on a battery.
