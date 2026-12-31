# 12: waiting for a Windows handle took its input away

Issue #12. Patch: branch `patch/12-borrowed-handles` (`racket/src/rktio/rktio_fd.c`, `racket/src/io/unsafe/`, and for Racket BC `racket/src/bc/src/thread.c`). It starts at the branch for issue 4, because both change the same lines.

## Problem

`(unsafe-fd->evt handle 'read #f)` should wait until a handle has input and leave the input there. On Windows it lost it. To find out whether a pipe has input, Racket started a system thread that reads from it, and then forgot about that thread and what it had read. The event was never ready, the owner of the pipe never got the data, and in the test below all of Racket stopped.

The clean-up after such a check, `rktio_forget`, never ran either: it was compiled only if `RKTIO_WINDOWS_SYSTEM` was defined, and the macro is called `RKTIO_SYSTEM_WINDOWS`. Correcting only the spelling would have been worse, since the code would then have closed the caller's handle.

## Patch

- A new mode for a borrowed handle, `RKTIO_OPEN_POLL_ONLY`, never reads. It asks Windows how much a pipe holds (`PeekNamedPipe`), and waits for other handles directly.
- Windows has no way to be told when a pipe has data without reading from it. While something waits for a borrowed pipe, Racket therefore looks again every 10 ms.
- `rktio_forget` has the right macro and leaves the handle open.

## Tests, before and after

`our-patches/tests/windows/faults.rkt`, the two cases that begin with "waiting for a pipe":

| Windows Server 2022, Racket CS and BC, both built on the same machine | Without the patch | With it |
|---|---|---|
| The input is still there | All of Racket hung, killed after 40 s | Ready, and all ten bytes read |
| 200 waits leave no handles behind | Hung in the same way, so the leak itself was not seen | 0 handles more |

The branch has a test in Racket's own suite, `portlib.rktl`, which runs on all systems. In Racket BC for Windows it hung until the patch reached BC too.

## Performance, before and after

There is nothing to compare for the wait itself, since it didn't work. By design, waiting for a borrowed pipe wakes Racket up 100 times a second, and adds up to 10 ms before input is noticed. Only `unsafe-fd->evt` with a pipe pays this. Racket's own ports, `racket/named-pipe` and `racket/unix-socket` don't use it.

## Alternatives and tradeoffs

- **A pending read of zero bytes**, which ends when data arrives. It needs a handle that was opened for overlapped operations, and a borrowed one may not be.
- **Keeping the data that the thread has read.** The owner reads the handle by its own calls, so it would never see that data.
- **Refusing pipes with an exception.** Simplest, but the function is documented to work for file descriptors.

## Not tested

Consoles and other handles that are neither files, pipes nor sockets.
