# 60: named pipes, as client and server

Issue #60. Patch: branch `patch/60-named-pipe-library` (`pkgs/named-pipe-*`). It works only together with the patches for 6 and 12.

## Problem

Many Windows programs can be reached only through a named pipe; Node.js is one, whose local sockets on Windows are pipes. Racket could open such a pipe, but hung when it was used in both directions (issue 6), and it couldn't make one, so no other program could connect to a Racket program that way.

## Patch

A new library, `racket/named-pipe`, with functions like those of `racket/unix-socket`: connect, listen, accept, and an event for accepting. Only the user who runs the server can connect unless the program says otherwise, connections from other machines are always refused, and a second program can't take over a name that is in use.

## Tests, before and after

`our-patches/tests/windows/faults.rkt`, "racket/named-pipe serves":

| Windows Server 2022, Racket CS | Result |
|---|---|
| Without the patch | There is no such library. |
| With it | A client connects, and its line arrives. |

`pkgs/named-pipe-test` has 14 tests. `interop.rkt` connects .NET and Node.js to Racket and Racket to them. `other-user.ps1` checks that a second Windows user is refused by default, and can't pose as the server.

## Performance, before and after

There is no "before", so this is compared with TCP on the same machine:

| Two runs, Racket CS | A line there and back | One direction |
|---|---|---|
| Named pipe | 55.8, 54.9 µs | 3892, 3754 MB/s |
| TCP | 57.6, 59.3 µs | 4574, 3682 MB/s |
| Unix domain socket | 54.3, 62.1 µs | 9413, 9622 MB/s |

Each number is the median of three connections between two processes.

## Alternatives and tradeoffs

- **Only Unix domain sockets** (issue 78). Less to maintain, but Node.js and many Windows services can't be reached.
- **Letting `racket/unix-socket` use pipes on Windows.** One library for everything, but it would connect to other programs than its name says. Pipes also can't end one direction and keep the other open, which programs that use sockets rely on.
- **The default for who can connect.** Windows' own default lets every user of the machine read from a pipe. Ours is stricter, and a program that serves other users must ask for `#:access 'everyone`.

What it costs: a public library of our own that Racket doesn't have, so programs that use it run only on our fork.

It needs Racket CS.

## Not tested

Windows 10 and 11, and pipes to other machines.
