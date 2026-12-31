# 404: class*: two interfaces fail together when one has a default

Issue #404. Branch `patch/404-interface-defaults-together`. Files: `racket/collects/racket/private/class-internal.rkt`.

## Problem

An interface can give a default for a method since Racket 8.17.0.4. A class that names such an interface together with a second one often could not be made.

```racket
(define greet<%> (interface () [hello #:public (λ () 'hello)]))
(define other<%> (interface () other))
(class* object% (greet<%> other<%>) (super-new) (define/public (other) 1))
; for-each: all lists must have same size
```

It failed when the interface with the default came first, when both had a default, and when both got the same default from a shared superinterface.

## Patch

The code goes through the interfaces and collects the names and the methods.

- For each interface it started again with an empty list of methods, but kept the names. One word changes: `[methods null]` is now `[methods methods]`.
- A default that was already collected from an earlier interface is not added again.
- An arity error for a default method now says `hello method in greet<%>`. It said `in name` for every interface.
- Two messages said "in among".

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-404.rkt` | 8 of 10 checks fail | all 10 pass |
| `racket/object.rktl` in Racket's suite, new cases | fail | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all nine fixes of the fifth batch. Median of 7 runs and the range (`fixes/bench-issue-404.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| no interface, us | 12.6 (12.6 to 13.1) | 12.6 (12.3 to 12.9) | +0.1% |
| an interface without a default, us | 13.7 (13.4 to 13.9) | 13.7 (13.5 to 16.6) | -0.2% |
| two interfaces, one default, us | 14.4 (14.1 to 14.7) | 14.3 (14.0 to 17.3) | -0.2% |
| make an interface with a default, us | 2.17 (2.11 to 2.25) | 2.22 (2.12 to 3.09) | +2.3% |

No measurable change.

## Alternatives and tradeoffs

- **Only the first change.** It fixes two of the three cases. Two interfaces with a shared superinterface would still fail, and mixins lead to that easily.
- **Tradeoff:** none found. The cases that work now were errors.

## Not tested

macOS, Windows, and Racket BC.
