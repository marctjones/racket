# Our own patches to Racket

This branch starts at Racket 9.4 (`v9.4`). It holds patches that we keep for ourselves.

## Rules

- Nothing here is submitted to Racket's developers unless Marc asks for it, and nobody proposes it to him.
- Describe a fault in words. No links to Racket's issues or pull requests in commit messages: GitHub shows such links on their pages.
- This repository is public. A fault with security consequences does not go into its branches, commit messages or issues. Tell Marc instead.
- One patch is one commit, with a test, so that each can be taken alone and carried to the next Racket.

## Building

`make base JOBS=4` builds a minimal Racket in `racket/`, in about 6 minutes on a cloud machine with 4 processors. `racket/bin/racket` runs it.

What is under `racket/src/io` (and `thread`, `expander`, `regexp`, `schemify`) reaches Racket through generated files in `racket/src/cs/schemified`, which are
committed with the change. Once per checkout, for the compiler and the tests:

    racket/bin/raco pkg config --set catalogs https://download.racket-lang.org/releases/9.4/catalog/
    racket/bin/raco pkg install --auto --no-docs -j 4 --link pkgs/base pkgs/racket-lib pkgs/compiler-lib pkgs/zo-lib \
      pkgs/racket-test-core pkgs/at-exp-lib pkgs/ffi2-lib pkgs/net-lib pkgs/sandbox-lib pkgs/racket-index

After each change, with `racket/bin` first in `PATH`: `../build/bin/zuo . schemified` in `racket/src/cs` (4 minutes the first time, then 1), and
`make base JOBS=4` again (1 minute). Without a change the generated files come out exactly as they are in 9.4.

A test: `racket -f portlib.rktl` in `pkgs/racket-test-core/tests/racket`. Racket that crashed inside may ignore `timeout`; use `timeout -s KILL`.

## Patches made

| Patch | Tried |
| --- | --- |
| `unsafe-socket->port` crashed or hung, since it handed the system's number on as rktio's own structure | Linux: the new test hangs without the patch and passes with it. Not on Windows |
| `unsafe-poll-ctx-fd-wakeup`, and so `unsafe-fd->evt`, took a socket for a file on Windows and polled without sleeping | Linux, where it changes nothing: the tests of ports pass. Not on Windows, the system it is for |

`unsafe-fd->evt` with `#f` for its argument `socket?` is still wrong on Windows: it hands a file's handle to the same function.

## First

- Try both patches on Windows. The fork needs a workflow for that, started by hand and never on a push.
- `unsafe-socket->semaphore` gave no answer within 15 seconds on Windows. Not looked into.

## Then

1. Unix domain sockets on Windows (10 version 1803 and later) for the library `racket/unix-socket`. It lives in a repository of its own, not in this one.
   `windows-sockets-trial/winsock.rkt` is a layer that worked on Windows Server 2025 without any change to Racket, and `windows-results.txt` is what
   the trial printed. With the two patches above most of it should no longer be needed.
2. Named pipes on Windows, as server and client. Racket's ports use blocking reads and writes in a system thread, and a pipe that is
   used both ways needs overlapped ones. One attempt with `open-input-output-file` on a pipe hung, and the cause was not found.
3. To find out: a call to the socket of a program that had just been killed was accepted once on Windows (`stale.rkt`, corrected and not run since).

## Other faults, seen in 9.4

- `treelist-drop` gives a wrong result in some cases.
- Parallel threads can hang when their custodian ends.
- A hash code table grows, and gives memory back only at a collection.

They were found while working on Rally, whose issues 680 and 396 (in marctjones/rally) describe the first two.
