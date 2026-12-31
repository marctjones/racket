# 229: a write that waited kept a processor busy

Issue #229. Patch: branch `patch/229-busy-write` (`racket/src/rktio/rktio_poll_set.c`). It starts at `patch/62-many-handles`, which rewrote the same function.

## Problem

When the other side of a TCP connection doesn't read, a write has to wait. On Windows that took a whole processor. One slow client was enough, and a client can be slow on purpose.

To wait, Racket asks Windows to signal "can write", "connected" and "closed". For a socket that is connected already, Windows signals "connected" at once, every time it is asked. So Racket woke, found that it couldn't write, and asked again.

## Patch

Don't ask for "connected" if the socket has a peer, which means that it is connected.

## Tests, before and after

`our-patches/tests/issue-229.rkt` measures processor time for 2 seconds while a write waits. Windows Server 2022, plain 9.4 and patched built on the same machine:

| Size of the blocks | Without, CS | Without, BC | With, both |
|---|---|---|---|
| 1 byte | 2,000 ms | 2,250 ms | 0 ms |
| 4,096 bytes | 2,000 ms | 2,063 ms | 0 ms |
| 1,000,000 bytes | 2,000 ms | 2,187 ms | 0 ms |

The write goes on when the other side reads, before and after. A script without Racket (Python) confirmed the cause: a wait that includes "connected" was signalled at once each time, and one without it stayed quiet until the other side read.

The branch has a test in Racket's own suite, `sync.rktl`.

## Performance, before and after

Sending 1 MB to a reader that keeps up, median: 145 µs without the patch, 143 µs with it. The patch asks for the peer once for each wait to write.

## Alternatives and tradeoffs

- **Remembering in the socket that it is connected.** Saves the question, but needs a new field that must be right for every way to make a socket.

## Not tested

UDP sockets that wait to write.
