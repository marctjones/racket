# 25: RFC 2822 dates have the wrong minutes for some negative time zone offsets

Issue #25. Branch `patch/25-rfc2822-minutes`. File: `racket/collects/racket/date.rkt`.

## Problem

An offset of -17100 seconds is 4 hours and 45 minutes west of UTC. `date->string` prints it as `-0415`.

```racket
(parameterize ([date-display-format 'rfc2822])
  (date->string (make-date 0 0 12 1 1 2020 3 0 #f -17100) #t)) ; "... -0415", should be "... -0445"
```

The minutes came from `(modulo (quotient delta 60) 60)`. For -285 minutes, `modulo` gives a result with the sign of 60: 15, because -285 = -5 * 60 + 15.
The hours came from `quotient`, which rounds toward zero and gives -4. The two together no longer describe the same number.
Whole and half hours come out right by luck, since 0 and 30 are the same counted from either side.

Few people meet this: as far as I know, no time zone today has a negative offset other than whole and half hours. Dates made by hand and historical
offsets can.

## Patch

`(quotient (remainder (abs delta) 3600) 60)`: the sign is printed separately, so the minutes are taken from the size of the offset alone.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-25.rkt`, with every whole minute up to a day | 3 of 3 checks fail | all 3 pass |
| `date.rktl` in Racket's suite, with 5 new cases | 2 of the 5 fail | all pass |

## Performance, before and after

Linux x86_64, 4 shared cores, the official 9.4 build with and without this patch. Median of 7 runs and the range (`fixes/bench-issue-25.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| `date->string`, rfc2822, east, ns | 871 (843 to 1221) | 852 (823 to 862) | -2.1% |
| `date->string`, rfc2822, west, ns | 864 (853 to 1002) | 848 (825 to 873) | -1.9% |

No measurable difference.

## Alternatives and tradeoffs

- **`(modulo (quotient (abs delta) 60) 60)`.** The smallest change, and just as right. The version here says "what is left after the hours, in minutes".
- **`remainder` in place of `modulo`, then `abs`.** Also right, but the reader has to think about signs again.
- **Tradeoff:** none found.

## Not tested

macOS, Windows, Racket BC, a full `raco setup`, and Racket's current development source. The patch was put on the official Racket 9.4 build
for Linux x86_64; Racket was not built from source.
