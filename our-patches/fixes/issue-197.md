# 197: except-in can replace a definition with the import

Issue #197. Branch `patch/197-except-in-shadow`. Files: `racket/src/expander/expand/require+provide.rkt`.

## Problem

A definition in a module wins over an import of the same name. When a `require` with `except-in` came after the definition, the import won in 6 of 12 cases that I tried, without an error. Which cases depends on the order of a hash table.

```racket
(define y 'mine)
(require (except-in "lib.rkt" x))  ; lib.rkt also exports y
y                                  ; the value from lib.rkt
```

A loop over the exports remembers whether it has met a name that is already defined. At an excepted name it forgot that.

## Patch

The loop passes on what it knows at an excepted name. One word changes.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-197.rkt` | 6 of 24 checks fail | all 24 pass |
| `module.rktl` in Racket's suite, new cases, all 12 combinations | fail | pass |

The patch branch was also built by itself, and the first test passes there too.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 15 fixes of the second batch. Median of 7 runs and the range (`fixes/bench-issue-197.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| racket/list, except-in, after a definition, ms | 4.82 (4.70 to 5.11) | 4.73 (4.47 to 4.95) | -1.8% |
| racket, except-in, ms | 37.6 (36.9 to 38.4) | 37.8 (36.6 to 39.5) | +0.4% |
| racket, all, ms | 21.6 (20.8 to 22.6) | 21.7 (21.2 to 23.1) | +0.4% |

No measurable cost.

## Alternatives and tradeoffs

- **Collect the defined names first,** then add the imports. Clearer, but it goes over the exports twice.
- **Tradeoff:** a module that got the import by accident now gets its own definition, as documented.

## Not tested

macOS, Windows, and Racket BC.
