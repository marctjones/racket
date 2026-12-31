# 2: custodian-shutdown-all can hang on a parallel thread

Issue #2. Branch `patch/2-shutdown-parallel-thread`. Files: `racket/src/thread/custodian-object.rkt`, `custodian.rkt`, `future.rkt`.

## Problem

Shutting down a custodian that holds a thread made with `#:pool` could stop the whole process for good. Only SIGKILL ended it. A custodian is the tool for stopping work that has run away, so that work could hang the program that tries to stop it.

One lock guards all custodians. The shutdown took it, told the thread to stop, and waited. The thread stops only at certain points. If it needed the same lock before the next one, for example to make a large string or open a file, both
waited forever.

This patch removes one of two causes. The other is #439: threads that open or close files or connections can still freeze the process with this patch alone. Its patch, `patch/439-shutdown-lock-order`, builds on this one.

## Patch

While the shutdown waits for a thread, it gives up the lock, and takes it back afterwards. A custodian is marked as shut down before its contents are looked at, so other threads can't add to it or remove from it in the meantime. The
same goes for the wait that ends a thread pool or the futures of a custodian.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-2.rkt` | 3 of 3 checks fail | all 3 pass |
| `parallel.rktl` in Racket's suite, new cases, 100 shutdowns | never ends | pass |

The patch branch was also built by itself, and the first test passes there too.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 15 fixes of the second batch. Median of 7 runs and the range (`fixes/bench-issue-2.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| custodian with nothing in it, us | 1.78 (1.75 to 3.37) | 1.86 (1.80 to 1.98) | +5.0% |
| custodian with 10 threads, us | 22.3 (21.5 to 26.7) | 22.6 (21.8 to 23.1) | +1.5% |
| custodian with 5 custodians in it, us | 10.5 (9.79 to 10.7) | 10.9 (10.5 to 11.2) | +4.4% |
| custodian with a parallel thread that computes, us | 167 (141 to 182) | 162 (147 to 177) | -2.8% |

A shutdown takes up to 0.4 microseconds longer, because it keeps count of the lock now. That is 5% for an empty custodian, and close to the noise.

## Alternatives and tradeoffs

- **Stop all threads before taking the lock.** Easier to follow, but it has to find the threads that no other custodian keeps alive, and the wait for a pool's own threads would still hold the lock.
- **Let a thread that waits for the lock notice the request to stop.** The wait happens deep inside operations that can't be left halfway.
- **Tradeoff:** another thread can now run code that uses other custodians in the middle of a shutdown. Before, it was held up at the lock. I found nothing that depends on that, but this is the patch in the batch that most deserves a review by someone who knows the code.

## Not tested

macOS, Windows, and Racket BC.
