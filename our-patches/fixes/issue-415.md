# 415: `call-with-semaphore` is slow when the semaphore is ready

Issue #415. Branch `patch/415-semaphore-enable-break`. Files: `racket/src/thread/semaphore.rkt`, `racket/src/thread/sync.rkt`.

## Problem

`call-with-semaphore` waits with `semaphore-wait/enable-break`, which turns on breaks only while it waits. That always went through the general code for `sync`, with a new cell for the state of breaks, a list of events and
a `dynamic-wind`, also when there is nothing to wait for.

## Patch

First check: no break is pending, and the semaphore can be taken at once. Then it is taken, and that is all. Otherwise the general code runs. The rule "either the break or the semaphore, never both" holds, since a break
that arrives after the check stays pending, just like one that arrives after the wait.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/semaphore-enable-break.rkt`: `semaphore-wait/enable-break` takes less than 4 times as long as `semaphore-wait`; a pending break wins; 3,000 races between a break and a post give exactly one of the two | fails: 11 times as long | passes |
| New cases in `sync.rktl` in Racket's suite: a pending break | all pass: these check results, not speed | all pass |

Racket's own suite on the patched build, Linux x86_64: the core files of `tests/racket` and the other test modules and collections pass, with these exceptions, which fail on plain 9.4 as well: `foreign-test.rktl` (one error message), `old-make-zo.rkt` (outdated, #147) and one file of `tests/net` (it needs a package that is not installed here).

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has the patches of the first three batches. Median of 5 runs and the range (`fixes/bench-semaphore-enable-break.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| call-with-semaphore, ns | 372 (367 to 377) | 167 (165 to 186) | -55.1% |
| semaphore-wait/enable-break and post, ns | 205 (204 to 221) | 29.8 (29.5 to 29.8) | -85.5% |
| sync/enable-break and post, ns | 208 (200 to 215) | 28.4 (28.1 to 28.8) | -86.4% |
| semaphore-wait and post, ns | 18.7 (18.4 to 19.5) | 18.4 (18.3 to 19.2) | -1.8% |
| sync/enable-break, two events, ns | 406 (402 to 434) | 359 (357 to 386) | -11.6% |
| call-with-semaphore, memory, bytes | 2271 (2271 to 2271) | 907 (907 to 920) | -60.1% |
| to another thread and back, ns | 1863 (1845 to 1952) | 1880 (1847 to 1910) | +0.9% |

The rest of the time in `call-with-semaphore` is its `dynamic-wind` and the barrier that stops a jump back in.

## Alternatives and tradeoffs

- **Leave out the continuation barrier** when the procedure doesn't capture a continuation. Racket can't know that in advance.
- **Tradeoff:** one more path through code that must be right for breaks. It only applies to a single semaphore.

## Not tested

macOS, Windows and Racket BC. The patches were built and tested together, not each branch by itself.
