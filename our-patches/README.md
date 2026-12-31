# Our own patches to Racket

The branch `main` starts at Racket 9.4 (`v9.4`). It holds patches that we keep for ourselves. `master` is a plain copy of Racket's own `master`.

## Patches

They come from work on Racket for iOS and Android.

| Files | What it does | How to turn it on |
|---|---|---|
| `racket/src/ChezScheme/s/{strip,pbchunk}.ss` | `strip-fasl-file` and pbchunk handle compiled code that refers to external values, and record types left out of it (that part is a fix, and always on). pbchunk can convert a range of the code only, to find a fault by halves. | `PBCHUNK_EXTERNALS=<n>`, `PBCHUNK_FROM`, `PBCHUNK_TO` |
| `racket/collects/ffi/unsafe/private/ffi-lib.rkt` | `ffi-lib` loads another file in a library's place, and looks for a missing absolute path by its base name. The lookup by base name in Racket's library folders is always on. | `PLT_FFI_LIB_REDIRECT="name=path;folder"` |
| `racket/collects/net/no-code-download.rkt` and its users | The package manager, git checkouts and PLaneT refuse to download code. | `code-download-disabled` as `#t` in `config.rktd` |

`our-patches/tests/run.sh` tests them after a build.

## Rules

- Nothing here is submitted to Racket's developers unless Marc asks for it, and nobody proposes it to him.
- Describe a fault in words. No links to Racket's issues or pull requests in commit messages: GitHub shows such links on their pages.
- Known faults get an issue in this repository, those with security consequences too (Marc, 2026-12-31). It is public, so nothing from private repositories goes in.
- One patch is one commit, with a test, so that each can be taken alone and carried to the next Racket.

## Building

`make base JOBS=4` builds a minimal Racket in `racket/`. `racket/bin/racket` runs it.

## First: sockets that are not Racket's own

Seen in 9.4 (Windows) and 9.3 (Linux). Two are corrected, each with a test in `pkgs/racket-test-core/tests/racket/portlib.rktl`:

1. `unsafe-socket->port` crashed or hung, since it handed the system's number on as rktio's own structure (issue 3). It now also puts the socket into non-blocking mode; a blocking one stopped all of Racket.
2. `unsafe-poll-ctx-fd-wakeup` took a socket for a file on Windows and polled without sleeping (issue 4). It now takes a `socket?` argument, which `unsafe-fd->evt` passes on. The case of a handle that is not a socket was not run on Windows.

Left:

3. `unsafe-socket->semaphore` gave no answer within 15 seconds on Windows (issue 5). Not looked into.

After changes under `racket/src/io` the generated `racket/src/cs/schemified/io.scm` has to be made again; Racket's build notes say how.

## Then

4. Unix domain sockets on Windows (10 version 1803 and later) for the library `racket/unix-socket`. It lives in a repository of its own, not in this one.
   `windows-sockets-trial/winsock.rkt` is a layer that worked on Windows Server 2025 without any change to Racket, and `windows-results.txt` is what
   the trial printed. With 1 and 2 corrected most of it should no longer be needed.
5. Named pipes on Windows, as server and client. Racket's ports use blocking reads and writes in a system thread, and a pipe that is
   used both ways needs overlapped ones. One attempt with `open-input-output-file` on a pipe hung, and the cause was not found.
6. To find out: a call to the socket of a program that had just been killed was accepted once on Windows (`stale.rkt`, corrected and not run since).

## Other faults, seen in 9.4

- `treelist-drop` gives a wrong result in some cases.
- `set-ivar!` in `ffi/unsafe/objc` with `#f` as a variable's first value: reading it then fails with an invalid memory reference (seen in 9.3 on macOS, not tried in 9.4).
- Parallel threads can hang when their custodian ends.
- A hash code table grows, and gives memory back only at a collection.

They were found while working on Rally, whose issues 680, 294 and 396 (in marctjones/rally) describe the first three.
