# 409: `read-json` takes quadratic time on a number with many digits

Issue #409. Branch `patch/409-json-numbers`. File: `racket/collects/json/main.rkt`.

## Problem

Each digit was added to the number read so far, with `(+ (* n 10) digit)`. For a number of N digits that takes time in proportion to N squared. A sender can make a server spend seconds on a few hundred kilobytes.

## Patch

This is the fix that Racket's own developers made in November 2026, after 9.4, by Sahana. It is taken over unchanged, with its author. Once the number no longer fits a machine word, the rest of the digits is
collected and converted with one call of `string->number`.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/json-long-numbers.rkt`: 40,000 digits, in each place of a number, take at most 8 times as long as `string->number`; 12,000 random numbers are read right | fails: 28 times as long | passes |
| `json.rkt` in Racket's suite, with four numbers of 300,000 digits | all pass, slowly: they check results | all pass |

Racket's own suite on the patched build, Linux x86_64: the core files of `tests/racket` and the other test modules and collections pass, with these exceptions, which fail on plain 9.4 as well: `foreign-test.rktl` (one error message), `old-make-zo.rkt` (outdated, #147) and one file of `tests/net` (it needs a package that is not installed here).

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has the patches of the first three batches. Median of 5 runs and the range (`fixes/bench-json-long-numbers.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| 12, ns | 409 (404 to 442) | 319 (318 to 338) | -22.0% |
| 3.25, ns | 574 (559 to 585) | 485 (467 to 496) | -15.5% |
| 17 digits after the point, ns | 1237 (1234 to 1252) | 1163 (1147 to 1195) | -6.0% |
| 1.5e10, ns | 586 (569 to 635) | 502 (484 to 507) | -14.2% |
| 40 digits, ns | 2661 (2565 to 2828) | 2976 (2941 to 3010) | +11.8% |
| 200,000 digits, ms | 3581 (3566 to 3666) | 83.9 (82.2 to 88.4) | -97.7% |
| 0 and 200,000 digits, ms | 3644 (3627 to 4076) | 114 (112 to 172) | -96.9% |
| 200,000 digits and e5, ms | 3593 (3568 to 3884) | 84.5 (82.3 to 124) | -97.6% |
| 1e and 200,000 digits, ms | 3991 (3795 to 4579) | 83.0 (81.6 to 118) | -97.9% |
| 2,000 small objects with numbers, ms | 4.85 (4.76 to 5.34) | 4.91 (4.83 to 6.66) | +1.1% |



## Alternatives and tradeoffs

- **My own version** was written before I knew of theirs. It was 5% to 10% faster for numbers of 40 or more digits, and used only the first 900 digits when the result is a floating-point number. That is not worth
a difference from Racket's own code.
- **Not part of this:** bad input such as `0.05ex` still raises an error in `substring` instead of a read error. That is issue 33.

## Not tested

macOS, Windows and Racket BC. The patches were built and tested together, not each branch by itself.

Racket's whole suite ran with my own version of this fix. With this one, `json.rkt` and the test above ran.
