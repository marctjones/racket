# 73: `string->number` is slow for ordinary integers

Issue #73. Branch `patch/73-string-to-number`. File: `racket/src/expander/read/number.rkt`.

## Problem

The number parser handles every kind of Racket number in one pass, and an integer goes through all of it.

## Patch

Strings of 1 to 17 decimal digits, and nothing else, are read by a short loop. 17 digits always fit into a fixnum on a 64-bit system. Any other string goes on to the full parser. `read` uses the same procedure.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/string-to-number-digits.rkt`: decimal digits against hexadecimal ones, which keep the old way, and results for all lengths up to 24 | fails: 0.99 times as long, limit 0.75 | passes |
| `number.rktl` in Racket's suite, with 318 new cases | all pass: they check results, since the gain in time is too small for a safe limit | all pass |

Racket's own suite on the patched build, Linux x86_64: the core files of `tests/racket` and the other test modules and collections pass, with these exceptions, which fail on plain 9.4 as well: `foreign-test.rktl` (one error message), `old-make-zo.rkt` (outdated, #147) and one file of `tests/net` (it needs a package that is not installed here).

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has the patches of the first batch and these eleven. Median of 5 runs and the range (`fixes/bench-string-to-number-digits.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| "7", ns | 103 (98.1 to 139) | 86.4 (86.1 to 123) | -15.9% |
| "123456", ns | 141 (137 to 221) | 91.0 (89.8 to 124) | -35.6% |
| "12345678901234567", ns | 230 (230 to 232) | 98.3 (98.2 to 146) | -57.3% |
| "123456789012345678", ns | 237 (236 to 239) | 252 (250 to 345) | +6.2% |
| "-123456", ns | 143 (142 to 144) | 176 (146 to 230) | +23.1% |
| "3.25", ns | 139 (138 to 141) | 145 (143 to 173) | +4.0% |
| "hello", ns | 88.1 (87.6 to 89.2) | 86.8 (86.4 to 90.2) | -1.4% |
| read 20,000 numbers, ms | 18.7 (18.5 to 18.9) | 17.6 (17.4 to 19.9) | -5.8% |

16% to 57% faster for what it covers. Other strings pay for the look at their characters: up to 15 ns for 18 digits, and less than that for most. The row for "-123456" has wide ranges, so its 23% is not certain.

## Alternatives and tradeoffs

- **Accept a sign too.** Helps negative numbers, with more code in the quick path.
- **Tradeoff:** the gain for `read` is small (6%), since most of its time goes elsewhere. This is the least important patch of the batch.

## Not tested

macOS, Windows and Racket BC. The patches were built and tested together, not each branch by itself.
