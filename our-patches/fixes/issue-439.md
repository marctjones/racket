# 439: custodian-shutdown-all freezes when a parallel thread opens or closes a port

Issue #439. Branch `patch/439-shutdown-lock-order`, which starts from `patch/2-shutdown-parallel-thread` and needs it. Files: `racket/src/thread/custodian.rkt`, `racket/src/thread/custodian-object.rkt`, `racket/src/io/port/fd-port.rkt`, `racket/src/io/converter/main.rkt`, `racket/src/io/filesystem-change-evt/main.rkt`, and the generated `io.scm` and `thread.scm`.

## Problem

Shutting down a custodian could stop the whole process for good when a thread made with `#:pool` opened or closed a file, a connection or a converter at the same moment. The patch for #2 removed one cause. This is the other.

Two locks were taken in opposite orders. One guards all custodians, the other all input and output.

- A thread that opens or closes a port takes the lock for input and output first, and then the one for custodians.
- A shutdown held the lock for custodians while it closed each port, which takes the lock for input and output.

Each could have what the other was waiting for. Ordinary threads can't get there, because only one of them runs at a time.

It is a security problem too. A custodian is the tool for stopping work that isn't trusted, and that work could hang the program by opening files in a loop.

## Patch

- The shutdown marks the custodian, makes a list of what is in it, and gives up the lock while it closes each thing. A custodian that is marked takes nothing new, so the list stays complete.
- A parallel thread can now close a port after the list was made. The shutdown looks whether the port is closed already, under the port's lock. Without that check it could close the same descriptor twice, and hit a file that was opened in between.
- Converters and file change events are closed under the lock for input and output. For converters, that also closes a gap in 9.4, where both sides could close the same one.
- While the lock is given up, the thread stays uninterruptible.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-439.rkt`, 8 kinds of work, 300 rounds each | 7 of the 7 that were run freeze | all 8 finish, in 3 runs of 3 |
| `racket/parallel.rktl` in Racket's suite, new cases | not run without | pass |

The first test was run without the patch on the released 9.4, before the case with nested parallel threads was added. There, a freeze can come from #2 as well. That this one stays with only the patch for #2 was shown by the independent check, in the issue.

The core tests `parallel`, `thread`, `sync`, `future`, `place`, `port`, `portlib`, `file`, `subprocess`, `udp`, `will` and `async-channel` pass with the patch.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has this patch and the one for #2. Median of 7 runs and the range (`fixes/bench-issue-439.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| make and shut down an empty custodian, ns | 1,910 (1,825 to 2,056) | 2,089 (1,972 to 2,123) | +9.4% |
| with 100 custodian boxes, us | 46.2 (45.2 to 47.2) | 47.7 (46.7 to 48.5) | +3.1% |
| with 100 custodians inside, us | 179 (172 to 188) | 186 (183 to 201) | +4.3% |
| with 10 open files, us | 58.7 (57.2 to 59.8) | 56.9 (55.8 to 62.5) | -3.0% |
| with 10 threads, us | 22.9 (22.5 to 23) | 22.6 (21.7 to 23.6) | -1.1% |
| with a parallel thread, us | 88.9 (82.9 to 91.5) | 92.2 (88.3 to 99) | +3.7% |
| open and close a file, ns | 4,874 (4,752 to 5,125) | 4,836 (4,742 to 4,945) | -0.8% |

A shutdown takes 0.1 to 0.2 us longer, and about 15 ns more for each thing in the custodian. Opening and closing files takes the same time.

## Alternatives and tradeoffs

- **Take the two locks in the same order everywhere.** It would keep the shutdown in one piece, but each place that opens or closes something would change: files, TCP, UDP, converters and subprocesses. A new one that gets it wrong would bring the freeze back.
- **Use one lock for both.** Simple, but each read and write would then wait for the custodians of all threads.
- **Tradeoff:** a parallel thread can run in the middle of a shutdown and see that its custodian is shut down while some of its ports are still open. It gets the usual error if it opens something. Before, it was held up at that point.
- **Tradeoff:** code that uses `ffi/unsafe/custodian` gets its callback without the lock for custodians. It still runs in atomic mode, as documented.

## Not tested

macOS and Windows. Racket BC has no parallel threads.
