# 34: read-json turns -0.0 into 0.0

Issue #34. Branch `patch/34-json-minus-zero`. Files: `racket/collects/json/main.rkt`.

## Problem

`(string->jsexpr "-0.0")` gave `0.0`. `write-json` writes the sign, so `-0.0` didn't survive being written and read back. The digits are collected as an exact integer, and an exact 0 has no sign.

## Patch

When the result is `0.0` and the text started with `-`, the result is `-0.0`. `-0` without a fraction or an exponent is still an exact 0, since exact numbers have no `-0`.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-34.rkt` | 7 of 18 checks fail | all 18 pass |
| `json/json.rkt` in Racket's suite, new cases | fail | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 13 fixes of the sixth batch. Median of 7 runs and the range (`fixes/bench-issue-34.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| 1,000 numbers with a fraction, us | 510 (502 to 539) | 535 (506 to 590) | +5.0% |
| 1,000 numbers with an exponent, us | 594 (563 to 623) | 603 (584 to 692) | +1.6% |
| 1,000 integers, us | 266 (241 to 314) | 275 (262 to 294) | +3.6% |

The medians are 2 to 5% higher, and the ranges overlap. For integers, which the patch doesn't touch, it is 4%, so most of that is chance.

## Alternatives and tradeoffs

- **Collect the digits as a flonum.** It loses digits.
- **Tradeoff:** `equal?` tells `0.0` and `-0.0` apart, so a program that compares with `equal?` can notice. `=` doesn't.

## Not tested

macOS, Windows, and Racket BC.
