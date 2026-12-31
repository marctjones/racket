# 141: printing long data takes four times the time and a lot of memory

Issue #141. Branch `patch/141-print-long-data`. File: `racket/src/io/print/graph.rkt`.

## Problem

Before it prints a value, Racket has to know whether there is a cycle in it. A quick check does that for small values, and gave up after 100. After that every
pair, vector and box went into a table. For a list of a million numbers that took 207 MB, and four fifths of the time.

## Patch

The quick check goes on for 2,000,000 values. A cycle has to go through an element, so the check gives up at 1000 levels of nesting, which
finds a cycle at once. When it gives up, the table is made as before.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/print-long-data.rkt` | fails: 1.27 to 1.86 times the memory of short lists | passes |
| `print.rktl` in Racket's suite, with 4 new cases | 1 fails | all pass |

Racket's own suite on the patched build, Linux x86_64: all pass but two, which fail in the same way without the patches: `old-make-zo.rkt` is outdated (#147), and `tests/net` needs a name server and a package that weren't there.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all nine patches of this batch. Median of 5 runs and the range (`fixes/bench-print-long-data.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| a small list, ns | 1436 (1384 to 1471) | 1439 (1405 to 1497) | +0.2% |
| 10,000 lists of 95, ms | 111 (110 to 115) | 112 (112 to 114) | +0.7% |
| a list of 1,000,000, ms | 581 (543 to 607) | 112 (111 to 113) | -80.7% |
| a list of 1,000,000, extra memory, MB | 207 (207 to 207) | 7.92 (7.92 to 7.98) | -96.2% |
| 100,000 structs in a list, ms | 141 (138 to 146) | 148 (140 to 151) | +5.0% |
| 2^60 values by sharing, first 100 characters, ms | 0.05 (0.05 to 0.06) | 19.9 (19.8 to 20.1) | +38713.3% |

Long lists print almost five times faster, in 8 MB. The last row is the price: for data that contains the same parts over and over, the quick check tries
2,000,000 values in vain, which takes 20 ms. It was found by measuring; with a limit of 10,000,000 it took 99 ms.

## Alternatives and tradeoffs

- **Find cycles while printing.** No separate pass at all, but the output would have to be held back until the first cycle can no longer come.
- **A lower limit.** Less of the cost in the last row, and lists longer than the limit are slow again.
- **Tradeoff:** up to 20 ms more for each print of heavily shared data, also in an error message that shows only its start. Values with structs still need the table.

## Not tested

macOS, Windows and Racket BC. The patches were built and tested together, not each branch by itself.
