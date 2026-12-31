# 22: Regexps: (?(0)a|b) is accepted and fails inside the matcher

Issue #22. Branch `patch/22-conditional-group-0`. Files: `racket/src/cs/schemified/regexp.scm`, `racket/src/regexp/parse/main.rkt`.

## Problem

`(?(1)a|b)` matches `a` when group 1 matched and `b` when it didn't. Groups are numbered from 1, but `(?(0)a|b)` was accepted too. Matching it then failed with an internal error, `vector-ref: contract violation`. A program that takes patterns from users checks them when it makes the regexp, and this one passed.

## Patch

The parser refuses group 0 with "cluster number after `(?(` must be at least 1".

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-22.rkt` | 6 of 9 checks fail | all 9 pass |
| `racket/rx.rktl` in Racket's suite, new cases | fail | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 13 fixes of the sixth batch. Median of 7 runs and the range (`fixes/bench-issue-22.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| make (x)?(?(1)a|b), ns | 1,027 (1,017 to 1,084) | 1,064 (998 to 1,109) | +3.6% |
| make a pattern without one, ns | 1,019 (999 to 1,025) | 1,043 (1,003 to 1,130) | +2.4% |

Making a pattern takes the same time within the range of the runs.

## Alternatives and tradeoffs

- **Treat group 0 as never matched.** A pattern with it is a mistake, and an error helps more.
- **Take the change made by Racket's developers.** They fixed this fault after 9.4. Their change could replace this patch, and this patch goes away when we move to a newer Racket.
- **Tradeoff:** none found. No such pattern worked before.

## Not tested

macOS, Windows, and Racket BC.
