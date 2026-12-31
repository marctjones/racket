# 195: a function that assigns to its parameter goes wrong when inlined

Issue #195. Branch `patch/195-inline-set-argument`. Files: `racket/src/schemify/inline.rkt`.

## Problem

Racket copies small functions into the places that call them, also from other modules. When such a function assigned to one of its parameters, the assignment was dropped without an error.

```racket
(define (step x by) (set! x (+ x by)) x)  ; in one module
(step 1 2)                                ; in another: 1, should be 3
```

The compiler gives the parameters of the copy new names, and looks up in a table whether a variable is ever assigned. That table belongs to the module being compiled, so it knows nothing about a parameter from another module. The
assignment then looks like one to a variable that nobody uses. For a rest argument the lookup was missing, so that case also failed within one module.

## Patch

When the copy contains an assignment to a renamed variable, that variable is now recorded as assigned. This does not depend on where the function came from. The rest argument is handled by the same code as the other parameters.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-195.rkt` | 5 of 8 checks fail | all 8 pass |
| `optimize.rktl` in Racket's suite, new cases | fail | pass |

The patch branch was also built by itself, and the first test passes there too.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 15 fixes of the second batch. Median of 7 runs and the range (`fixes/bench-issue-195.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| 1,000 calls of a small imported function, us | 2.96 (2.92 to 3.03) | 2.98 (2.94 to 3.06) | +0.8% |
| 1,000 calls, assigns to a parameter, us | 1.93 (1.92 to 1.98) | 3.90 (3.16 to 4.24) | +101.7% |
| 1,000 calls, rest argument, us | 2.99 (2.78 to 3.26) | 2.83 (2.58 to 3.25) | -5.3% |
| compile a module with 200 functions, ms | 71.7 (69.4 to 79.8) | 73.4 (71.0 to 75.2) | +2.3% |

Calls of functions without assignments and the time to compile do not change measurably. The assignments that were dropped now happen, which takes time.

## Alternatives and tradeoffs

- **Don't inline functions that assign to a parameter.** Simple and safe, and such functions are rare. It would also cover any other state that is lost between modules, but the function is recorded for inlining in several places, and existing `.zo` files would still hold such functions.
- **Save the state with the function in the `.zo` file.** Complete, but it changes the format of compiled files.
- **Tradeoff:** none found. Files compiled before the fix keep the wrong code until they are compiled again.

## Not tested

macOS, Windows, and Racket BC.
