# 66: taking entries out of a mutable table one by one takes quadratic time

Issue #66. Branch `patch/66-hash-empty-out`. File: `racket/src/cs/rumble/hash.ss`.

## Problem

To step through a mutable table, Racket makes a vector of its entries. Removing a key leaves its place in the vector, since another iteration may be using it. A program that uses a table as a work list
asks for the first key, removes it, and asks again. Each time, the search started at the beginning of the vector and passed all removed keys.

## Patch

The table remembers how many places at the start of the vector belong to removed keys, and starts after them. The number is reset when the vector is.

The number shares a field with a flag that was there already. A field of its own made Racket crash at the start, because compiled `.zo` files contain the code that
makes a table, with the old size.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/hash-empty-out.rkt`: six kinds of table with 20,000 keys, and removal during an iteration | fails: 3 to 4 s for each kind, limit 1 s | passes |
| `hash.rktl` in Racket's suite, with 21 new cases | 6 fail (3.3 to 5 s, limit 1.5 s) | all pass |

Racket's own suite on the patched build, Linux x86_64: the core files of `tests/racket` and the other test modules and collections pass, with these exceptions, which fail on plain 9.4 as well: `foreign-test.rktl` (one error message), `old-make-zo.rkt` (outdated, #147) and one file of `tests/net` (it needs a package that is not installed here).

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has the patches of the first batch and these eleven. Median of 5 runs and the range (`fixes/bench-hash-empty-out.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| take out 1,000 keys, ms | 7.57 (7.50 to 8.92) | 0.15 (0.15 to 0.21) | -98.0% |
| take out 20,000 keys, ms | 3100 (2966 to 3688) | 2.76 (2.71 to 3.83) | -99.9% |
| hash-iterate-first, ns | 21.3 (16.5 to 22.2) | 15.5 (15.4 to 19.7) | -27.3% |
| add and remove a key, ns | 49.5 (38.1 to 55.4) | 38.6 (37.8 to 49.5) | -22.1% |

From quadratic to linear. The other rows show that nothing else pays for it.

## Alternatives and tradeoffs

- **Remove the key from the vector.** Other iterations that use the vector would skip or repeat keys.
- **Throw the vector away after many removals.** Also linear on average, and an iteration in progress could then meet a key twice.
- **Tradeoff:** a field that holds two things is harder to read. A separate field would be cleaner in a version of Racket where all compiled code is made again.
- Removing keys from the middle, in an order of the program's own, was never slow and hasn't changed.

## Not tested

macOS, Windows and Racket BC. The patches were built and tested together, not each branch by itself.
