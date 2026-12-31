# 379: reading a parameter outside of `parameterize` is slow

Issue #379. Branch `patch/379-parameter-read`. File: `racket/src/cs/rumble/control.ss`.

## Problem

The values that `parameterize` sets are kept in a mark on the continuation. To read a parameter, Racket looks for the nearest such mark. It remembers the answer for the current piece of the
continuation, but each prompt starts a new piece, and there the search went through all older pieces every time. A program that never uses `parameterize` has no mark near, so nearly every
read, such as `(current-output-port)` for each `printf`, paid for the full search.

## Patch

Each saved piece of the continuation ("metacontinuation frame") gets one more field, which remembers the parameterization that a search from there found. It is cleared in the same places as
the field that remembers other marks, so a continuation that is captured and called elsewhere finds the values of its new context.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/parameter-read.rkt`: a read with no `parameterize` takes less than 1.6 times as long as one inside `parameterize`; values are right with prompts, threads, captured and composed continuations | fails: 2.5 times as long | passes |
| New cases in `param.rktl` in Racket's suite: a continuation captured under one value and called under another | all pass: these check results, not speed | all pass |

Racket's own suite on the patched build, Linux x86_64: the core files of `tests/racket` and the other test modules and collections pass, with these exceptions, which fail on plain 9.4 as well: `foreign-test.rktl` (one error message), `old-make-zo.rkt` (outdated, #147) and one file of `tests/net` (it needs a package that is not installed here).

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has the patches of the first three batches. Median of 5 runs and the range (`fixes/bench-parameter-read.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| read, no parameterize, ns | 38.5 (38.0 to 40.4) | 12.9 (12.5 to 13.8) | -66.6% |
| current-output-port, no parameterize, ns | 41.6 (37.9 to 45.4) | 13.2 (12.6 to 13.7) | -68.3% |
| read in a new thread, ns | 26.8 (26.2 to 29.0) | 13.7 (13.4 to 13.8) | -48.7% |
| read in parameterize, ns | 15.4 (15.2 to 15.7) | 15.4 (15.3 to 15.7) | +0.1% |
| read in parameterize, 30 marks between, ns | 42.4 (42.3 to 43.5) | 42.6 (41.5 to 43.4) | +0.6% |
| read in parameterize, 1 prompt between, ns | 29.8 (29.4 to 32.9) | 17.7 (17.4 to 18.2) | -40.7% |
| read in parameterize, 20 prompts between, ns | 54.5 (53.9 to 58.8) | 17.7 (17.4 to 18.2) | -67.4% |
| parameterize and read, ns | 97.9 (95.8 to 106) | 67.9 (66.3 to 69.8) | -30.6% |
| new prompt and read, ns | 81.2 (79.9 to 83.0) | 82.9 (81.0 to 87.0) | +2.1% |
| new prompt, ns | 31.3 (31.2 to 35.3) | 33.3 (33.0 to 36.3) | +6.2% |

The common reads take a third of the time. A new prompt costs about 2 ns more, for the extra field.

## Alternatives and tradeoffs

- **Keep the parameterization in a register of the virtual machine.** Reads would be faster still, but all 16 registers are in use, and every switch of threads or continuations would have to save it.
- **Tradeoff:** 8 bytes more for each piece of a continuation, and one more field that has to be cleared with the others. A mistake there would show as a parameter with an old value, so the tests look for that.

## Not tested

macOS, Windows and Racket BC. The patches were built and tested together, not each branch by itself.
