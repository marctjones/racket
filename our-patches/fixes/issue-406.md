# 406: interface: a local member name cannot have a contract or a default

Issue #406. Branch `patch/406-interface-local-names`. Files: `racket/collects/racket/private/class-internal.rkt`, `racket/collects/racket/private/classidmap.rkt`.

## Problem

`define-local-member-name` makes a method name that only the code around it can use. Such a name worked in a plain interface, but not with a contract or a default.

```racket
(define-local-member-name hidden)
(define i<%> (interface () [hidden (->m integer? integer?)]))
(class* object% (i<%>) (super-new) (define/public (hidden x) x))
; hash-ref: no value found for key 'hidden
```

With a default, the module did not compile.

## Patch

Behind a local name is a different, unique name. The interface kept its list of methods under the unique names, and its contracts and defaults under the plain ones. All three now have the unique names.

In a default, a call such as `(other x)` or `(send this other x)` also finds the unique name of `other`. For that, the macro for method names in an interface is made in the same way as the one in a class.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-406.rkt` | 6 of 7 checks fail | all 7 pass |
| `racket/object.rktl` in Racket's suite, new cases | fail | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all nine fixes of the fifth batch. Median of 7 runs and the range (`fixes/bench-issue-406.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| make an interface with a contract, us | 3.53 (3.41 to 5.21) | 3.50 (3.35 to 3.70) | -1.0% |
| make an interface with a default, us | 2.30 (2.24 to 4.22) | 2.25 (2.17 to 2.35) | -2.0% |
| call a default that calls a method, ns | 83.5 (80.8 to 110) | 80.9 (80.3 to 107) | -3.1% |

No measurable change.

## Alternatives and tradeoffs

- **Refuse local names here with a clear message.** Smaller, but a local name works everywhere else in the class system.
- **Tradeoff:** none found.

## Not tested

macOS, Windows, and Racket BC.
