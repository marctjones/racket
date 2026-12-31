# 62: more than 62 connections kept a processor busy

Issue #62. Patch: branch `patch/62-many-handles` (`racket/src/rktio/rktio_poll_set.c`).

## Problem

When all its threads wait, Racket on Windows sleeps in `MsgWaitForMultipleObjects`. That call takes 63 handles at most, and Racket gave it one for each socket, pipe and process, and one of its own. With more it failed at once. Racket didn't notice, looked at everything again, and called it again, without a pause.

A server with 63 idle connections therefore used a whole processor for nothing. This holds for ordinary `tcp-listen` and `tcp-accept`.

The array for the handles could also be too small, when there were many pipes or processes and few sockets. That was found by reading the code, and no crash was seen.

## Patch

Racket doesn't need to know which handle ended the sleep, because it looks at all of them afterwards. So all sockets now share one event object. Pipes and processes have handles of their own; those beyond the first 61 are given to the system's thread pool, which sets the same event. A semaphore that the pool has taken is given back, so that no notice is lost.

## Tests, before and after

`our-patches/tests/windows/faults.rkt`, "100 idle connections use no processor":

| Windows Server 2022, Racket CS and BC, both built on the same machine | Processor time |
|---|---|
| Without the patch | 1000 ms per second, which is one processor in full |
| With it | 0 ms per second |

The branch has a test in Racket's own suite, `sync.rktl`: 80 idle connections, each of which must wake its reader.

`waiting.rkt`, in the same folder, tries 20 to 300 connections and 20 to 150 pipes, most of the numbers around the limit. For each number it checks that every single one wakes its reader, and that another process gets its answers.

## Performance, before and after

Two runs each, Racket CS. "Idle" is processor time per second while nothing happens. The other numbers are for one more connection, to another process, beside the idle ones.

| Idle connections | Idle, without | Idle, with | Line there and back, without | With |
|---|---|---|---|---|
| 0 | 0, 0 ms | 0, 0 ms | 45.5, 48.2 µs | 57.6, 59.3 µs |
| 20 | 0, 0 ms | 0, 0 ms | 87.3, 86.1 µs | 91.9, 89.4 µs |
| 60 | 0, 0 ms | 0, 0 ms | 207, 215 µs | 212, 203 µs |
| 100 | 992, 1000 ms | 0, 0 ms | 319, 314 µs | 321, 321 µs |
| 300 | 1000, 1000 ms | 0, 0 ms | 893, 889 µs | 905, 892 µs |

Without idle connections the patched build looked about 12 µs slower. That was chance: timed again with ten times as many lines, eight times by turns, on another machine, the medians are 19.0 µs without the patch and 17.5 µs with it. In Racket BC they are 77.8 and 76.3 µs, and an idle Racket BC uses 1000 ms per second without the patch from 100 connections on, and 0 ms with it.

## Alternatives and tradeoffs

- **Sleeping a few milliseconds when there are too many.** One line. But every answer would be late by that much, and a server would still wake up all the time.
- **Waiting in groups of 63, one thread each.** More threads to start and stop at each sleep. The thread pool does the same with less code.
- **`WSAPoll` for sockets.** It can't wait for pipes, processes or Racket's own wake-up signal at the same time.
- **An I/O completion port.** It wouldn't have to set up every socket again at each sleep, and is the right design for thousands of connections. It would replace how Racket for Windows waits altogether.

What stays: an answer takes longer the more idle connections there are, as the table shows. The work at each sleep still grows with the number of connections, as it did before. Some of it compares each socket with every other, which starts to matter with thousands.

## Not tested

More than 300 connections.
