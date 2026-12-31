# 420: syntax-parse: failures inside a prefab struct are reported wrongly

Issue #420. Branch `patch/420-prefab-pattern-errors`. Files: `racket/collects/syntax/parse/private/residual-interp.rkt`.

## Problem

When a term inside a prefab struct doesn't match a `syntax-parse` pattern, the error was an internal one or named the wrong term.

```racket
(syntax-parse #'#s(k a 1) [#s(k x:id y:str) 'ok])
; cdr: contract violation, expected: pair?
```

Expected: `expected string, at: 1`. Someone who uses a macro with such a pattern saw an error from inside the library, and a handler for syntax errors did not catch it.

## Patch

While it matches, `syntax-parse` notes each step it takes into the term, and an error report follows the notes to find the place. The step into the fields of a struct was not noted. It is now, with the function that the older version of the matcher uses for the same step.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-420.rkt` | 6 of 7 checks fail | all 7 pass |
| `stxparse/test.rkt` in Racket's suite, new cases | fail | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all nine fixes of the fifth batch. Median of 7 runs and the range (`fixes/bench-issue-420.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| match, ns | 993 (914 to 1,437) | 927 (900 to 1,050) | -6.6% |
| fail, then match another clause, us | 1.09 (0.99 to 1.56) | 1.05 (0.95 to 1.12) | -3.5% |

No measurable change.

## Alternatives and tradeoffs

- **Make the report cope with a missing step.** It could avoid the internal error, but it couldn't find the right term.
- **Tradeoff:** none found. A match that succeeds is not affected.

## Not tested

macOS, Windows, and Racket BC.
