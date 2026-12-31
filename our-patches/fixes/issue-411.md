# 411: `equal?` fills a hash table for any list of more than 32 elements

Issue #411. Branch `patch/411-equal-long-lists`. File: `racket/src/cs/rumble/equal.ss`.

## Problem

`equal?` must also end on cyclic data, and must not take exponential time on data that shares parts. For that it records pairs that it has compared in a hash table. It started to do so after 32 steps, and
from then on recorded every pair. Recording costs much more than comparing, so any ordinary list of more than about 32 elements paid for it.

## Patch

The first 256 steps record nothing. After that, 40 steps with recording and a random number of steps without, 400 on average, take turns. When a pair is found in the table, recording goes on, since that is a sign of a
cycle or sharing. This is the published method of Adams and Dybvig (ICFP 2008), which Chez Scheme uses for its own `equal?`. The random number keeps a cycle from always passing by while nothing is recorded.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/equal-long-lists.rkt`: less than 30 bytes for each element; cycles of many lengths, shared data and 400 random values are compared right | fails: 54 to 69 bytes | passes |
| New cases in `basic.rktl` in Racket's suite: long lists, cycles, shared data | all pass: these check results, not speed | all pass |

Racket's own suite on the patched build, Linux x86_64: the core files of `tests/racket` and the other test modules and collections pass, with these exceptions, which fail on plain 9.4 as well: `foreign-test.rktl` (one error message), `old-make-zo.rkt` (outdated, #147) and one file of `tests/net` (it needs a package that is not installed here).

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has the patches of the first three batches. Median of 5 runs and the range (`fixes/bench-equal-long-lists.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| lists of 10, ns | 106 (105 to 107) | 78.6 (78.4 to 79.7) | -26.1% |
| lists of 100, ns | 2834 (2820 to 2887) | 666 (657 to 686) | -76.5% |
| lists of 1000, ns | 32485 (30992 to 33024) | 10292 (10069 to 10389) | -68.3% |
| lists of 100000, ns | 6633057 (6410425 to 7053597) | 1149609 (1134961 to 1176123) | -82.7% |
| lists of 100000, memory, bytes | 6903504 (6903466 to 6903504) | 697587 (697523 to 697600) | -89.9% |
| vectors of 1000 lists of 1, ns | 33807 (32989 to 35232) | 13524 (13401 to 13607) | -60.0% |
| tree of 16,384 leaves, ms | 0.74 (0.73 to 0.79) | 0.24 (0.23 to 0.25) | -67.6% |
| 10,000 levels that each use the next one twice, ms | 0.92 (0.91 to 0.94) | 1.26 (1.23 to 1.28) | +36.2% |
| hash-ref with a list of 100 as the key, ns | 4702 (4538 to 4736) | 2151 (2132 to 2268) | -54.2% |
| cycles of 1000, ns | 34020 (33106 to 36429) | 26824 (25322 to 27223) | -21.2% |

Lists are compared 3 to 6 times faster. Data where each level uses the next one twice, which needs the table all the time, takes 36% longer.

## Alternatives and tradeoffs

- **Only start later**, after 10,000 steps for example. It is simpler, but larger values would still pay the full price for each step after that.
- **Count steps along a list separately.** It helps lists but not trees or vectors.
- **Tradeoff:** the time for cyclic data is now a little random. It ended in all of 1,000 tries for lists, boxes and structures.

## Not tested

macOS, Windows and Racket BC. The patches were built and tested together, not each branch by itself.
