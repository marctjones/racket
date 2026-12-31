# 342: an object with an object/c contract has another hash code

Issue #342. Branch `patch/342-object-contract-hash`. Files: `racket/collects/racket/private/class-internal.rkt`.

## Problem

`equal?` says that an object with an `object/c` contract is the same as the object without it, but `equal-hash-code` gave two different numbers. So a hash table or a set didn't find an object that had passed through a contract.

## Patch

The hash code is made from the object inside of the wrapper, as `equal?` does.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-342.rkt` | 15 of 20 checks fail | all 20 pass |
| `contract/object.rkt` in Racket's suite, new cases | fail | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 15 fixes of the fourth batch. Median of 7 runs and the range (`fixes/bench-issue-342.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| hash code, inspectable object, ns | 289 (280 to 343) | 299 (288 to 323) | +3.4% |
| hash code, with a contract, ns | 450 (444 to 620) | 385 (350 to 856) | -14.4% |
| hash code, opaque object, ns | 380 (367 to 487) | 402 (375 to 651) | +5.7% |
| find an object in a table, ns | 325 (300 to 478) | 321 (313 to 381) | -1.2% |
| find an object with a contract, ns | 546 (481 to 1,142) | 390 (376 to 458) | -28.5% |

The hash code of an object with a contract is made 14% faster, and finding it in a table 29%, since it no longer goes through the wrapper. Objects without a contract don't change measurably.

## Alternatives and tradeoffs

- **Make `equal?` tell them apart.** Then the hash codes were right, but programs that compare objects from a module with contracts would break.
- **Tradeoff:** hash codes of wrapped objects change. They are not stable between runs anyway.

## Not tested

macOS, Windows, and Racket BC.
