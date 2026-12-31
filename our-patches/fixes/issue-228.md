# 228: a UDP server got an error when a client had gone

Issue #228. Patch: branch `patch/228-udp-client-gone` (`racket/src/rktio/rktio_network.c`).

## Problem

A UDP server answers a client that has closed its socket. The client's system reports that nobody is there. Windows passes that on as an error of the server's next receive, "connection was forcibly closed", although a request from someone else may be waiting. A server that doesn't expect it ends, and anyone can cause it.

## Patch

Switch the report off for every UDP socket when it is made, with `SIO_UDP_CONNRESET`.

## Tests, before and after

`our-patches/tests/issue-228.rkt`. Windows Server 2022, plain 9.4 and patched built on the same machine, Racket CS and BC:

| Case | Without the patch | With it |
|---|---|---|
| Receive the next request after three answers to a client that has gone | error 10054 | the request |
| Receive one more | error 10054 | the request |

The branch has a test in Racket's own suite, `udp.rktl`.

## Performance, before and after

Opening and closing a UDP socket, median: 18.2 µs without the patch, 18.5 µs with it.

## Alternatives and tradeoffs

- **Catching the error in `udp-receive!` and trying again.** Same effect, but in more places, and one more call for each error.
- **What changes for programs:** a UDP socket that is connected to one address also gets no error any more when nobody is there, on Windows. On Linux it still does. A program that relied on this must use a timeout.

## Not tested

IPv6, and a connected socket.
