# 387: a method bound with rename-inner cannot be called

Issue #387. Branch `patch/387-rename-inner-call`. Files: `racket/collects/racket/private/classidmap.rkt`.

## Problem

`rename-inner` gives a name to the version of a method in a subclass, as `inner` does. Every call of such a name failed.

```racket
(define b% (class a% (super-new)
             (rename-inner [in-m m])
             (define/augment (m x) (list 'b (in-m (λ () 'none) x)))))
(send (new b%) m 1)
; arity mismatch, expected: 1, given: 2
```

The library keeps a function that takes the object and returns the method of the subclass, or `#f` if there is none. The code for `rename-inner` passed it the default as a second argument.

## Patch

The call now expands to the same code as `inner`: get the method, call it if there is one, and run the default if not. The default runs only when it is needed.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-387.rkt` | 5 of 5 checks fail | all 5 pass |
| `racket/object.rktl` in Racket's suite, new cases | fail | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all nine fixes of the fifth batch. Median of 7 runs and the range (`fixes/bench-issue-387.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| inner, the default, ns | 83.4 (81.1 to 102) | 81.9 (80.2 to 84.0) | -1.7% |
| inner, a method, ns | 84.9 (83.5 to 86.4) | 85.5 (82.6 to 90.0) | +0.8% |

The code for `inner` is not touched, and the timings show that. A call through `rename-inner` did not work, so it has no time before.

## Alternatives and tradeoffs

- **Let the function take the default as a second argument.** Then `inner` would have to change too, and the default would be computed for every call.
- **Remove `rename-inner`.** Nobody can be using it, as it never worked. But it is documented.
- **Tradeoff:** none found.

## Not tested

macOS, Windows, and Racket BC.
