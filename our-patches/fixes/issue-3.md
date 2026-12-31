# 3: `unsafe-socket->port` crashes, and a blocking socket stops all of Racket

Issue #3. Branch `patch/3-socket-ports`: `racket/src/io/unsafe/port.rkt`, and `racket/src/bc/src/network.c` for Racket BC.

## Problem

`unsafe-socket->port` makes Racket ports for a socket that a C library opened. It had two faults:

1. **Crash or hang (Racket CS).** rktio, Racket's layer for the operating system, describes a socket with a structure of its own. The function handed the system's number for the socket on as if it were a pointer to that structure. Any use of the ports then read memory at a small address.
2. **Freeze (CS and BC).** rktio requires a socket in non-blocking mode. C libraries usually make blocking ones. A read or write that had to wait then waited in the system, where Racket's scheduler can't step in, so every Racket thread stopped. This one appeared only once the first was corrected.

```racket
(define-values (i o) (unsafe-socket->port s #"name" '()))
(read-byte i) ; before: invalid memory reference
```

## Patch

It calls `rktio_system_fd` to wrap the number, as Racket BC always did, and passes `RKTIO_OPEN_INIT`, which puts the socket into non-blocking mode. BC gets the same flag. The manual now says that the mode changes.

## Tests, before and after

`portlib.rktl` in Racket's core tests has a test for each fault. The second runs on Linux and macOS. `issue-3.rkt` covers both on every system.

| `issue-3.rkt` | Released 9.4, Windows | 9.4 without the patch, Linux | With the patch, Linux and Windows |
|---|---|---|---|
| Read and write | access violation | invalid memory reference | passes |
| Other threads run while a blocking socket waits | access violation | invalid memory reference | passes |

With the wrapping alone, without `RKTIO_OPEN_INIT`, a read from a blocking socket froze Racket on Linux so that it no longer reacted to `SIGTERM` and had to be killed.

`portlib.rktl` without the patch fails and then hangs. With it, `portlib.rktl` passes.

macOS 15 (ARM64): both cases crash on plain 9.4 and pass with the patches. The first run there failed the second case, which wanted more than 5 turns of another thread in half a second; the next run had 6 on that slow machine. The limit is lower now.

## Performance, before and after

There is no "before": the ports crashed. The comparison is with the ports that `tcp-connect` makes, for the same connection.

| | Racket's own ports | `unsafe-socket->port` |
|---|---|---|
| Linux, round trips of one byte per second (median of 5 runs) | 81,622 | 81,050 |
| Linux, MB/s (5 runs) | 2,950 to 6,102 | 3,075 to 6,160 |
| Windows, round trips per second (1 run) | 34,197 | 34,264 |
| Windows, MB/s (1 run) | 2,686 | 2,630 |

Making and closing the two ports takes 3.8 µs on Linux and 9.4 µs on Windows. The transfer rate on Linux differs much between runs, but in each run the two kinds were within 5% of each other. Nothing else in Racket uses the changed code.

## Alternatives and tradeoffs

- **Wrap only, and ask callers for a non-blocking socket.** That is the smallest change, and what BC did. But a mistake then freezes the whole program, with no error to show why.
- **Check that the socket is ready before each read and write, and leave its mode alone.** That works for reading. A write can still block when it is larger than the free space in the system's buffer.
- **Raise an error for a blocking socket.** Windows has no way to ask a socket for its mode.

The cost of the choice made: non-blocking mode belongs to the socket and not to the port. Code in C that goes on using the same socket finds it non-blocking, also after the ports are closed with `'no-close`. rktio also replaces the socket's other status flags, such as `O_ASYNC`, and allows broadcasts on a UDP socket.

## Not tested

- The freeze in Racket BC: BC was built and passed the core tests on Windows, but these don't try a blocking socket there.
- This branch built alone. The build that was tested also has the patches for 4 and 91.
