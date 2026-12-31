# 419: syntax-parse: a nullable pattern before ...+ loops forever

Issue #419. Branch `patch/419-nullable-plus`. Files: `racket/collects/syntax/parse/private/rep-patterns.rkt`.

## Problem

In `syntax-parse`, a pattern that can match nothing makes no sense before `...`, because it could repeat forever. For `...` there is a warning and an error. For `...+` there was neither, and the match went round forever. Such a mistake in a macro hangs the compiler or the editor.

```racket
(syntax-parse #'(1 2) [((~optional x:expr) ...+) 'ok])   ; never returns
```

To see if the number of repetitions has no limit, the code compared the maximum to `+inf.0` with `eq?`. That asks if two values are the same object in memory, and for numbers with a decimal point the answer depends on how the program was compiled.

## Patch

`eqv?` in place of `eq?`, which compares the numbers. `...+` now gets the same warning and the same error as `...`.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-419.rkt` | 5 of 9 checks fail | all 9 pass |
| `stxparse/test.rkt` in Racket's suite, new cases | pass in our build, see the end | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all nine fixes of the fifth batch. Median of 7 runs and the range (`fixes/bench-issue-419.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| match (x:nat ...+), 10 terms, ns | 904 (829 to 963) | 892 (866 to 963) | -1.4% |
| match (x:nat ...), 10 terms, ns | 855 (797 to 921) | 844 (820 to 908) | -1.3% |
| match ((~seq #:a x) ...+), 3 times, us | 1.45 (1.39 to 1.54) | 1.50 (1.40 to 1.63) | +3.5% |
| compile a pattern with ...+, ms | 1.37 (1.28 to 1.40) | 1.35 (1.30 to 1.47) | -1.0% |

No measurable change. A pattern with `...+` now gets the same check in each round as one with `...`, but only if it can match nothing.

## Alternatives and tradeoffs

- **`=`** works too. `eqv?` also accepts other values without an error.
- **Tradeoff:** a macro with such a pattern that happened to end now gives a warning when it is compiled, and an error when the pattern matches nothing. The pattern was a mistake in each case.

## Not tested

macOS, Windows, and Racket BC. The test was compared with the installed Racket 9.4, where 5 of the 9 checks fail. In our own build of plain 9.4 only one fails (the syntax class), and the new cases in Racket's suite pass there without the patch, because the library happens to be compiled differently. The timings compare our two builds.
