# 6: a named pipe opened for both directions hung

Issue #6. Patch: branch `patch/6-two-way-pipes` (`racket/src/rktio/rktio_fd.c` and `rktio_file.c`).

## Problem

Many Windows programs talk through a named pipe, which is one connection for both directions. Racket opens one with

```racket
(define-values (in out) (open-input-output-file "\\\\.\\pipe\\name" #:exists 'update))
```

If a thread waits for input while another one writes, neither gets anywhere. Racket opened the pipe without `FILE_FLAG_OVERLAPPED`. Windows then performs one operation at a time on it, so the write waits until the pending read ends, and that read waits for the answer to what was to be written.

## Patch

A pipe opened by its name for both directions now uses overlapped operations: one read and one write can be under way at the same time, each with a buffer and an event of its own. Racket sleeps on the events. When a pipe is closed, a pending operation is cancelled, and its memory is freed only after Windows has let go of it. Windows also cancels an operation when the OS thread that started it ends; such an operation is started again.

Library authors get the same for a handle of their own, with `'overlapped` in the mode of `unsafe-file-descriptor->port`.

The pipe is also opened so that the server can see who the client is, but can't act with the client's identity.

## Tests, before and after

`our-patches/tests/windows/faults.rkt`, "pipe: write while the same side waits for input":

| Windows Server 2022, Racket CS and BC, both built on the same machine | Result |
|---|---|
| Without the patch | All of Racket hung, not only the two threads. The process was killed after 40 s. |
| With it | The line arrived, and so did the answer. |

The branch has a test in Racket's own suite, `portlib.rktl`: a line each way while both ends wait, and 1 MB each way at once.

`pkgs/named-pipe-test` (issue 60) also covers 3 MB each way at once, a peer that doesn't read, and closing in the middle of an operation.

## Performance, before and after

The case above can't be timed without the patch, since it hangs. With it, a line there and back between two processes takes 55 µs, and one direction carries 3.8 GB/s (Racket CS). TCP on the same machine takes 45 to 59 µs and carries 3.3 to 4.6 GB/s.

The changed code also handles files and the pipes of subprocesses. Two runs each, without → with, Racket CS:

| | Without | With |
|---|---|---|
| Subprocess, a line there and back | 110.1, 111.7 µs | 111.8, 109.0 µs |
| Open a file for both directions, and close it | 37.5, 34.6 µs | 35.8, 35.4 µs |
| Write a file | 1942, 1957 MB/s | 1918, 1967 MB/s |

No difference there. In Racket BC the first run seemed to show slower opening of files, so that was timed again with ten times as many files, eight times by turns: the median is 18.8 µs without the patch and 18.8 µs with it (Racket CS: 21.1 and 21.1 µs, on another machine than the table).

## Alternatives and tradeoffs

- **A system thread for each direction**, as Racket does for the pipes of subprocesses. It doesn't help: Windows serializes the operations of the handle, whichever thread asks.
- **Asking for input with `PeekNamedPipe` at intervals**, and reading only when there is some. Less code, but either slow to answer or busy.
- **An I/O completion port.** The usual design for servers with thousands of connections. It would mean another way for Racket to sleep, and more distance from its own source.
- **Leaving Racket alone, and making pipe ports in Racket code** by the system's calls. It would be slower and still need a way to wake Racket up.

What the patch costs: about 300 lines of C in a file that all files, consoles and subprocesses use, and 64 KB of buffers for each such pipe. A handle opened elsewhere without the flag can't use it.

Racket BC opens such pipes correctly too, but has no `'overlapped` mode in `unsafe-file-descriptor->port`.

## Not tested

Windows 10 and 11, pipes to other machines, and pipes in message mode.
