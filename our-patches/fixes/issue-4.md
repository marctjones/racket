# 4: waiting for a system-level socket uses the whole processor on Windows

Issue #4. Branch `patch/4-fd-wakeup`: `racket/src/io/unsafe/schedule.rkt`, `racket/collects/ffi/unsafe/port.rkt`, and the number of arguments in `racket/src/cs/primitive/unsafe.ss` and `racket/src/bc/src/thread.c`.

## Problem

`unsafe-fd->evt` lets a Racket thread wait for a socket that a C library opened. When nothing is ready, Racket registers the socket with `unsafe-poll-ctx-fd-wakeup` and sleeps until the system reports it.

On Windows, sockets and file handles are different things. The function registered every descriptor as a file, so the system could not wait for it as a socket. Racket never slept and looked at the socket again and again. The program still worked, but used one processor core all the time.

Linux and macOS have one kind of descriptor, so the fault doesn't show there.

## Patch

`unsafe-poll-ctx-fd-wakeup` takes a new optional argument `socket?`, which is `#t` by default, and `unsafe-fd->evt` passes its own `socket?` on. Racket BC on Windows always took the descriptor for a socket. There the new argument is accepted and ignored.

## Tests, before and after

`portlib.rktl` counts how often Racket looks at an idle socket. It can fail on Windows only. `issue-4.rkt` does too, and with the argument `speed` it measures the time.

| `issue-4.rkt`, one idle socket | Released 9.4, Windows | With the patch, Windows | Linux, both |
|---|---|---|---|
| Times Racket looked at it in 900 ms (at most 100 allowed) | 10,195 and 9,733 (2 runs) | 5 and 5 | 5 |

`portlib.rktl` passes with the patch on Linux, macOS and Windows.

## Performance, before and after

| | Before | After |
|---|---|---|
| Windows, processor time to wait 1 s (2 runs) | 1,047 and 1,234 ms | 0 and 0 ms |
| Windows, round trips per second with `unsafe-fd->evt` at both ends (2 runs) | 30,239 and 31,725 | 32,103 and 31,685 |
| Linux, the same (median of 5 runs, taking turns) | 95,216 (92,997 to 96,888) | 94,571 (93,099 to 95,452) |

On Windows an idle wait now costs nothing. The rate of round trips shows no measurable effect on either system.

## Alternatives and tradeoffs

- **Always register a socket, without a new argument.** The first version of this patch did. It is smaller, but wrong for `unsafe-fd->evt` with `#f` for `socket?`.
- **Find out which kind it is.** The numbers of sockets and file handles look alike on Windows, and asking the system about the wrong kind is not dependable.
- **A second function for files.** It avoids an optional argument, but gives two names for one thing, and `unsafe-poll-fd` already has a `socket?` argument.

The cost: a program on Windows that passes a file handle to `unsafe-poll-ctx-fd-wakeup` with three arguments was served as a file before, and now has to add `#f`. The manual always said that the function takes only sockets on Windows.

## Not tested, and still wrong

- **Pipes on Windows are still broken.** `unsafe-fd->evt` with `#f` for a pipe never reported the byte that another process wrote, lost it, and used 11 s of processor time in 11 s. That was the same before and after this patch. The patch for issue 12 corrects it: with it, `issue-4.rkt` reads the byte and uses 90 ms (Racket CS under Wine, run by the thread that made that patch).
- macOS, with `issue-4.rkt`.
- This branch built alone. The build that was tested also has the patches for 3 and 91.
