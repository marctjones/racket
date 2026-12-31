# 77: each `dynamic-require` of a function with a contract keeps 2 KB

Issue #77. Branch `patch/77-require-leak`. Files: `racket/collects/racket/contract/private/base.rkt`, `module-boundary-ctc.rkt`, `racket/src/expander/syntax/binding-table.rkt`, `bulk-binding.rkt`.

## Problem

Two separate leaks:

- For an export with `contract-out`, each `dynamic-require` expands a macro. The contract library remembers what it has made for each expansion in weak tables. But the values refer to the key, so no entry ever went away: 2 KB per call.
- `namespace-require` adds a record of the import to the namespace, also if the same import is there already: 207 bytes per call.

## Patch

The tables are ephemeron tables, which exist for this case. An import that is already there is taken out before it is added again, so it still shadows what came between.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/require-leak.rkt`: memory kept by repeated calls, and which import wins | fails: 2,054, 1,415 and 207 bytes per call | passes |
| `namespac.rktl` in Racket's suite, with 6 new cases | 2 fail | all pass |

Racket's own suite on the patched build, Linux x86_64: the core files of `tests/racket` and the other test modules and collections pass, with these exceptions, which fail on plain 9.4 as well: `foreign-test.rktl` (one error message), `old-make-zo.rkt` (outdated, #147) and one file of `tests/net` (it needs a package that is not installed here).

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has the patches of the first batch and these eleven. Median of 5 runs and the range (`fixes/bench-require-leak.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| dynamic-require of a function with a contract, ms | 1.12 (1.10 to 1.54) | 1.20 (1.12 to 1.62) | +7.0% |
| memory kept per dynamic-require, bytes | 1977 (1928 to 1987) | 7.00 (0.00 to 39.0) | -99.6% |
| namespace-require of racket/list, ms | 0.00 (0.00 to 0.00) | 0.00 (0.00 to 0.00) | +23.7% |
| memory kept per namespace-require, bytes | 207 (207 to 207) | 0.00 (0.00 to 30.0) | -100.0% |

Nothing is kept any more. The times are within the noise.

## Alternatives and tradeoffs

- **Remember the result of `dynamic-require`.** Faster too, but it would have to notice when the module is declared again.
- **Tradeoff:** `namespace-require` now looks through the existing imports of a module's scope for the same one, which is quick as long as a namespace has few imports.

## Not tested

macOS, Windows and Racket BC. The patches were built and tested together, not each branch by itself.
