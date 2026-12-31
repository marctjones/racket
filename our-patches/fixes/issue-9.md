# 9: the first `eq-hash-code` of many objects is slow

Issue #9. Branch `patch/9-eq-hash-code`. File: `racket/src/cs/rumble/hash-code.ss`.

## Problem

Racket keeps the hash codes that it has given to objects in one weak table. That table changed its size only during a garbage collection. A program that asks for the codes of many
objects between two collections fills a table that is too small, and every lookup then goes through long chains. A million objects took 0.7 to 6 seconds, depending on
when collections happened.

## Patch

A lookup reads the table without a lock. If it finds nothing, it takes the lock, looks again and adds the entry with the operation that lets the table grow. A reader can miss an
entry while another thread enlarges the table, and the second look under the lock catches that.

Memory: the entries of dead objects still go away at a collection, as before, because only a collection finds out that an object is dead. After dropping a million objects and one full collection,
all of the table's memory was back, with and without the patch. So this doesn't change when memory comes back.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/eq-hash-code-many.rkt`: 400,000 codes in 1 s, codes stay the same, also from several threads | fails: 1.1 s | passes |
| `hash.rktl` in Racket's suite, with 3 new cases | all pass: collections during the test hide the slowness | all pass |

Racket's own suite on the patched build, Linux x86_64: the core files of `tests/racket` and the other test modules and collections pass, with these exceptions, which fail on plain 9.4 as well: `foreign-test.rktl` (one error message), `old-make-zo.rkt` (outdated, #147) and one file of `tests/net` (it needs a package that is not installed here).

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has the patches of the first batch and these eleven. Median of 5 runs and the range (`fixes/bench-eq-hash-code-many.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| first code, 1,000 objects, ns | 48.8 (40.3 to 50.5) | 102 (95.0 to 134) | +108.5% |
| first code, 1,000,000 objects, ns | 656 (629 to 842) | 186 (180 to 245) | -71.6% |
| same objects again, ns | 83.7 (59.5 to 87.4) | 15.2 (15.0 to 23.4) | -81.9% |
| one object again, ns | 8.28 (7.68 to 19.2) | 4.03 (3.74 to 7.09) | -51.4% |

The gain grows with the number of objects. The first row is the price: a new table grows in steps, so the first thousand codes of a program take 50 µs more in all. In steady use, a new code
takes 44 to 56 ns, against 31 to 49 ns before in a small table. Looking up a known code takes half as long.

## Alternatives and tradeoffs

- **Keep the lock-free insertion, and take the lock only to grow.** It would keep new codes as cheap as before, but Chez Scheme's operation for that can't tell when the table should grow.
- **Store the code in the object.** No table at all, at the price of memory in every object.
- **Tradeoff:** threads that make new codes at the same time now wait for each other. Lookups of known codes don't.

## Not tested

macOS, Windows and Racket BC. The patches were built and tested together, not each branch by itself.
