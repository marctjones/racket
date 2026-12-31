# 405: class*: an interface default is refused when the superclass has the method

Issue #405. Branch `patch/405-interface-default-superclass`. Files: `racket/collects/racket/private/class-internal.rkt`.

## Problem

A class got an error when an interface has a default for a method that the superclass already has, also when nothing is unclear:

- The superclass got the method from the same interface, and the class names a sub-interface of it. Mixins do that.
- The class overrides the method itself.

```racket
(define greet<%> (interface () [hello #:public (λ () 'hello)]))
(define own% (class object% (super-new) (define/public (hello) 'own)))
(class* own% (greet<%>) (super-new) (define/override (hello) 'sub))
; class*: superclass already contains method
```

So giving a default to a method of an existing interface could break classes that worked.

## Patch

- When the class overrides the method and the superclass has it, the override is an ordinary one, and `super` calls the superclass's method.
- When the superclass has the method, and it or one of its superclasses implements an interface with this very default, the class is accepted. It inherits the superclass's method, also if the superclass changed the default.
- In all other cases it is still an error, and the message says "implementation" and not "implmentation".

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-405.rkt` | 8 of 12 checks fail | all 12 pass |
| `racket/object.rktl` in Racket's suite, new cases | fail | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all nine fixes of the fifth batch. Median of 7 runs and the range (`fixes/bench-issue-405.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| the superclass has the default, us | 13.8 (13.6 to 14.1) | 14.0 (13.6 to 14.7) | +1.3% |
| an interface without a default, us | 13.1 (12.6 to 13.6) | 12.9 (12.7 to 13.6) | -1.4% |
| override a default, us | 16.7 (16.1 to 17.1) | 16.6 (16.1 to 20.4) | -0.2% |

No measurable change.

## Alternatives and tradeoffs

The manual doesn't say what should happen here, so this is partly a choice.

- **Let the superclass's method win every time.** Then a default never breaks a class that already has the method. It is what Java does. But Racket has a test that wants the error when the superclass has its own method and the class doesn't override it, so the authors chose that. The patch keeps it.
- **Tradeoff:** when a sub-interface changes the default, a class whose superclass has the old default must still override the method.
- `super` in a class that names the same interface again called the interface, which is an error. It now calls the superclass's method.

## Not tested

macOS, Windows, and Racket BC.
