# 343: a generic for a final method skips a class/c contract

Issue #343. Branch `patch/343-generic-final-method`. Files: `racket/collects/racket/private/class-internal.rkt`.

## Problem

`(generic c% m)` finds the method `m` in advance. If `m` is final in `c%`, it remembered the function itself, since no subclass can change it. But `class/c` can put a contract on a class, which makes a new class with checked versions of the methods. For an object of that class, `send-generic` called the function without the check, while `send` checked it.

## Patch

A final method is looked up in the class of the object, as other methods are.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-343.rkt` | 5 of 11 checks fail | all 11 pass |
| `contract/class.rkt` in Racket's suite, new cases | fail | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 15 fixes of the fourth batch. Median of 7 runs and the range (`fixes/bench-issue-343.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| a final method, ns | 23.6 (21.9 to 23.8) | 30.2 (28.7 to 32.2) | +28.1% |
| a final method, object of a subclass, ns | 23.4 (22.1 to 23.7) | 30.2 (28.3 to 31.1) | +29.1% |
| another method, ns | 39.0 (36.9 to 50.0) | 30.5 (28.4 to 36.3) | -21.9% |
| send, final method, ns | 40.8 (40.7 to 43.5) | 41.5 (40.4 to 54.5) | +1.8% |
| make a generic, ns | 82.1 (77.5 to 88.1) | 63.0 (60.3 to 64.9) | -23.3% |

Calling a final method through a generic takes 7 ns longer (28%), for the lookup in the class of the object. That is still faster than `send`. Another method is 22% faster and making a generic 23%, since there is one kind of generic in place of two.

## Alternatives and tradeoffs

- **Keep the shortcut when the object's class is the one that the generic was made for.** It saves the lookup in a common case, and costs a comparison in the others.
- **Tradeoff:** a program that passed wrong values without noticing now gets a contract error.

## Not tested

macOS, Windows, and Racket BC.
