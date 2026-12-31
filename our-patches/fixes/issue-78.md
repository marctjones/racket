# 78: Unix domain sockets on Windows

Issue #78. Patch: branch `patch/78-unix-socket-windows` (`pkgs/unix-socket*`). It works only together with the patches for 3 and 4.

## Problem

Windows has had Unix domain sockets since version 1803 of Windows 10, and curl, .NET and others use them. Racket's library `racket/unix-socket` said they were not available there. A Racket program had to use TCP on the local machine, which any user of the machine can connect to.

## Patch

The library calls Windows' own socket functions where it called those of Linux and macOS, and makes Racket ports from the sockets. Its functions are the same on all systems. It finds out whether sockets are available by making one, not by the version of Windows.

The library lives outside Racket's main repository, so it was first copied into `pkgs` unchanged, in a commit of its own.

## Tests, before and after

`our-patches/tests/windows/faults.rkt`, "racket/unix-socket works", with the library as published and with ours:

| Windows Server 2022, Racket CS | Result |
|---|---|
| The library as published | `unix-socket-available?` is `#f`. |
| With the patch | A client connects, and its line arrives. |

`pkgs/unix-socket-test` runs on Windows too. `interop.rkt` lets curl connect, and `other-user.ps1` checks that a second Windows user can't connect to a socket in a private folder.

## Performance, before and after

There is no "before" on Windows, so this is compared with TCP on the same machine:

| Two runs, Racket CS | A line there and back | One direction |
|---|---|---|
| Unix domain socket | 54.3, 62.1 µs | 9413, 9622 MB/s |
| TCP | 57.6, 59.3 µs | 4574, 3682 MB/s |

So a Unix domain socket answers as fast as TCP, and carries at least twice as much. Each number is the median of three connections between two processes.

## Alternatives and tradeoffs

- **TCP with a password.** Works everywhere, but every program must check the password, and other users can still connect.
- **Named pipes only** (issue 60). They exist on all versions of Windows, but a program would need different code there than on Linux and macOS.
- **A new library under another name.** No copy to keep in step, but programs would have to change.

What it costs: we carry a copy of a library that has its own repository, and its changes must be merged by hand. Windows also leaves the file of a socket behind when a program ends without deleting it. That is the same on Linux; the error message now says so.

It needs Racket CS. In Racket BC the library still says that sockets are not available on Windows.

## Not tested

Windows 10 and 11.
