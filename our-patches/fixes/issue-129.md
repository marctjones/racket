# 129: a few characters make read use up all memory

Issue #129. Branch `patch/129-read-vector-length`. Files: `racket/src/expander/read/vector.rkt`, `config.rkt`.

## Problem

`#5(a b)` is a vector of 5 elements, where the last one is repeated. `read` allocated any size that was declared, so 15 characters such as `#99999999999(0)` ended
the process. A program that reads data from outside can't protect itself.

## Patch

`read` counts the elements that it fills in to reach declared lengths, over everything that one call reads. More than 2^24 (128 MB) is a read error,
"vector length declaration adds too many elements". Elements that are really in the input don't count. The limit holds for vectors, flvectors and fxvectors.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-129.rkt` | 4 of 7 checks fail | all 7 pass |
| `read.rktl` in Racket's suite, 5 new cases | 4 fail | pass |

The patch branch was also built by itself, and the first test passes there too.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 14 fixes of this batch. Median of 7 runs and the range (`fixes/bench-issue-129.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| read, vector of 1,000, us | 737 (655 to 1,148) | 695 (664 to 1,234) | -5.7% |
| read, vector of 1,000 with its length, us | 679 (639 to 778) | 677 (664 to 867) | -0.2% |
| read, 500 vectors with filled-in elements, us | 969 (896 to 1,899) | 964 (922 to 1,136) | -0.5% |
| read, a million filled-in elements, ms | 5.12 (4.55 to 7.19) | 4.97 (4.76 to 6.67) | -2.9% |
| read, 2,000 lists without vectors, ms | 7.46 (6.74 to 13.4) | 7.18 (6.43 to 7.57) | -3.8% |

No measurable cost.

## Alternatives and tradeoffs

- **A parameter for the limit.** Flexible, but one more public name, and code that calls `read` would have to know about it.
- **No declared lengths in `read`.** They are documented, and the printer makes them when `print-vector-length` is on.
- **Catch the failure to allocate.** Linux often grants the memory and ends the process later.
- **Tradeoff:** with `print-vector-length` on (it is off by default), a vector that ends in more than 2^24 equal elements is written in a form that `read` now refuses. Such a vector can be written with the parameter off.
- 128 MB from 12 characters is still a lot. A lower limit protects better and refuses more real data.

## Not tested

macOS, Windows, and Racket BC. Racket BC uses the generated file `startup.inc`, which is not regenerated here. It was already older than its source in 9.4.
