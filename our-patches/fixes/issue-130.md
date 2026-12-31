# 130: read never returns for placeholders that point at each other

Issue #130. Branch `patch/130-placeholder-cycle`. Files: `racket/src/cs/rumble/graph.ss`.

## Problem

`#0=` names a value so that `#0#` can refer to it. `#0=#0#` is an error, since it names nothing. `#0=#1=#0#`, 9 characters, made `read` loop forever, because
`make-reader-graph` only noticed a placeholder that holds itself. A program that reads data from outside can be stopped this way.

## Patch

While `make-reader-graph` follows a chain of placeholders, a second pointer follows the same chain at half the speed. In a cycle the first one catches up with it, and that is the
error that existed for the simple case.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-130.rkt` | 12 of 21 checks fail | all 21 pass |
| `read.rktl` in Racket's suite, 15 new cases | never ends; stopped after 170 seconds | pass |

The patch branch was also built by itself, and the first test passes there too.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 14 fixes of this batch. Median of 7 runs and the range (`fixes/bench-issue-130.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| make-reader-graph, 1 placeholder, ns | 37.1 (34.3 to 40.9) | 38.6 (35.6 to 39.9) | +3.9% |
| make-reader-graph, chain of 1,000, us | 6.43 (5.95 to 8.09) | 2.35 (2.20 to 5.63) | -63.5% |
| make-reader-graph, list of 1,000 placeholders, us | 72.2 (63.3 to 76.1) | 80.2 (74.1 to 148) | +11.0% |
| read, 1,000 references, us | 752 (721 to 775) | 764 (729 to 860) | +1.6% |

A long chain is faster, since it is followed in one inner loop. A list of 1,000 separate placeholders comes out 11% slower, with ranges that overlap.
That is about 8 ns per placeholder. Reading a list with 1,000 references shows no measurable difference.

## Alternatives and tradeoffs

- **Remember the placeholders seen** in a table. Simple, but it allocates for every placeholder.
- **Refuse this in the reader.** The reader would need the same search, and direct calls of `make-reader-graph` would still loop.
- **Tradeoff:** a few more instructions per placeholder.

## Not tested

macOS, Windows, and Racket BC.
