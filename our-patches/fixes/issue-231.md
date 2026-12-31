# 231: connecting to `localhost` could take 2 seconds

Issue #231. Patch: branch `patch/231-localhost-connect` (`racket/src/rktio/rktio_network.c`).

## Problem

Windows gives two addresses for `localhost`: first `::1`, then `127.0.0.1`. Racket tries them in turn. When a server listens on `127.0.0.1` only, the first attempt fails, but Windows repeats it for 2 seconds before it says so. So `(tcp-connect "localhost" port)` took 2 seconds each time, and finding out that nobody listens at all took 4.

## Patch

For an address on the same machine, tell Windows not to repeat the attempt (`SIO_TCP_INITIAL_RTO` with no repeats). Nothing gets lost inside one machine, so a repeat can't help. The setting needs Windows 10 version 1709 or later, and older versions keep the delay. Node.js's library, libuv, does the same.

## Tests, before and after

`our-patches/tests/issue-231.rkt`. Windows Server 2022, plain 9.4 and patched built on the same machine, Racket CS and BC:

| | Without the patch | With it |
|---|---|---|
| Connect to `localhost`, server on 127.0.0.1 only | 2.0 s | 3 to 16 ms |
| Nobody listens at 127.0.0.1 or at ::1 | 2.0 s | 0 to 16 ms |
| Nobody listens at `localhost` | 4.1 s | 31 ms |
| 100 connections at once | all arrive | all arrive |

The branch has a test in Racket's own suite, `file.rktl`.

## Performance, before and after

Median, Racket CS: connecting to `localhost` as above, 2,027 ms without the patch and 15.5 ms with it. Connecting to 127.0.0.1 takes 0.29 ms in both.

## Alternatives and tradeoffs

- **Starting the next address after 250 ms, and keeping the one that connects first** (RFC 8305, "Happy Eyeballs"). It also helps with other machines whose IPv6 address doesn't answer, on every system. It is a larger change to how Racket connects, and would still cost 250 ms here. It remains worth doing, and issue #231 keeps the idea.
- **Asking for IPv4 first.** It breaks servers that listen on `::1` only.
- **What stays:** a server on the same machine that accepts too slowly, so that its queue is full, can now be reported as refused at once instead of after 2 seconds.

## Not tested

Windows 10 and 11, and versions without the setting.
