# 196: call-with-values loses parameterize and exception handlers

Issue #196. Branch `patch/196-call-with-values-marks`. Files: `racket/src/schemify/schemify.rkt`.

## Problem

```racket
(parameterize ([p 'inner])
  (call-with-values (lambda () z)
    (lambda (y) (with-continuation-mark 'k y (p)))))  ; the outer value of p, should be inner
```

`parameterize`, exception handlers and many libraries keep their state in continuation marks, which belong to a stack frame. For a receiver with one argument the compiler makes a `let`, and it said that the body of that `let` starts with a
frame without marks. That is wrong, since the body is in tail position and shares the frame. An inner `with-continuation-mark` then replaced the marks instead of adding to them.

## Patch

The body gets the state of the expression around it, as the body of every other `let` does. Both forms of the receiver, `lambda` and `case-lambda`, change.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-196.rkt` | 3 of 5 checks fail | all 5 pass |
| `contmark.rktl` in Racket's suite, new cases | fail | pass |

The patch branch was also built by itself, and the first test passes there too.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 15 fixes of the second batch. Median of 7 runs and the range (`fixes/bench-issue-196.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| 1,000 plain uses, us | 2.58 (2.56 to 2.67) | 2.53 (2.50 to 2.66) | -2.1% |
| with a continuation mark in the body, ns | 20.9 (20.7 to 21.6) | 20.8 (20.2 to 22.3) | -0.6% |
| within parameterize, ns | 155 (152 to 158) | 154 (151 to 182) | -0.3% |

No measurable cost where the code was right before. 

## Alternatives and tradeoffs

- **Leave `call-with-values` alone** when the body has marks. Slower code, and one more special case.
- **Tradeoff:** none found. Files compiled before the fix keep the wrong code until they are compiled again.

## Not tested

macOS, Windows, and Racket BC.
