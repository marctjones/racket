# Our own patches to Racket

The branch `main` starts at Racket 9.4 (`v9.4`). It holds patches that we keep for ourselves. `master` is a plain copy of Racket's own `master`.

## Branches

| Branch | What it holds |
|---|---|
| `patch/<issue>-<name>` | One fix by itself. It starts at plain Racket 9.4 (commit 4b7b4b26), or at `main` when it changes a patch that is only ours. The first commit has the fix and its test, in Racket's own test suite where there is a place for it; a second one has generated files. |
| `patch-notes` | This folder: tests that run on any build, write-ups and scripts. |
| `all-patches` | `main`, the notes and the patches listed in `all-patches.txt`, merged. `all-patches.sh` makes it anew after any change, so nobody works on it. This is the one to build and measure against plain 9.4. |
| `main` | Racket 9.4 with the patches that are only ours. |

To review a patch: `git diff 4b7b4b26...origin/patch/<issue>-<name>`. There are no pull requests here. Should Marc want to send
one to Racket's developers, he says so, and that patch is first moved onto Racket's current source: `git rebase --onto <their branch> 4b7b4b26`,
without the commit of generated files, which are made again there.

## Patches

`fixes/issue-<number>.md` explains each fix: the problem, the patch, tests and timings before and after, and the alternatives.

The first three come from work on Racket for iOS and Android.

| Files | What it does | How to turn it on |
|---|---|---|
| `racket/src/ChezScheme/s/{strip,pbchunk}.ss` | `strip-fasl-file` and pbchunk handle compiled code that refers to external values, and record types left out of it (that part is a fix, and always on). pbchunk can convert a range of the code only, to find a fault by halves. | `PBCHUNK_EXTERNALS=<n>`, `PBCHUNK_FROM`, `PBCHUNK_TO` |
| `racket/collects/ffi/unsafe/private/ffi-lib.rkt` | `ffi-lib` loads another file in a library's place, and looks for a missing absolute path by its base name in Racket's library folders and the folders listed. The logic is in `ffi-lib-redirect.rkt` next to it. | `PLT_FFI_LIB_REDIRECT="name=path;folder"`; the lookup by base name needs at least one folder |
| `racket/collects/net/no-code-download.rkt` and its users | The package manager, git checkouts and PLaneT refuse to download code. | `code-download-disabled` as `#t` in `config.rktd`; a `config.rktd` that can't be read refuses too |
| `racket/src/ChezScheme/s/compile.ss` | A fix, always on: a function's flags are written as one byte. Without it a build with checks (`racket/src/configure --enable-check`) stops. | |
| `racket/src/io/port/{bytes,string}-input.rkt` | A fix, always on: `peek-string`, `read-bytes`, `peek-bytes` and their `!` forms raise an error for a special value from a port, and no longer return a procedure. `peek-bytes!` with a start position writes to the right place. | |
| `racket/src/rktio/rktio_{fd,file}.c` | A fix for Windows, always on: a named pipe can be read and written at once (issue 6). | `'overlapped` in `unsafe-file-descriptor->port`, for a handle made elsewhere |
| `racket/src/rktio/rktio_fd.c`, `racket/src/io/unsafe` | A fix for Windows, always on: waiting for a pipe or another handle that isn't Racket's own leaves its input there (issue 12). | |
| `racket/src/rktio/rktio_poll_set.c` | A fix for Windows, always on: waiting for more than 62 sockets, pipes and processes at once no longer keeps a processor busy (issue 62). | |
| `racket/src/rktio/rktio_network.c` | A fix for Windows, always on: no other process can listen on the port of a listener and take its connections (issue 227). | |
| `racket/src/ChezScheme/c/schsig.c` | A fix for Windows x64, always on: a bad memory access in C code raises an exception and no longer ends Racket (issue 209). | |
| `racket/collects/openssl/private/` | A fix for Windows and macOS, always on: loading the system's certificates loses no memory (issue 213). | |
| `racket/src/rktio/` | Fixes for Windows, always on: `date-dst?` (issue 133), handles left open for each pipe (134), `directory-list` of a drive (135, 214), the system timer after a short sleep (136), output to a console that isn't UTF-8 (137), exit code 259 (138), long links (139), an empty environment (211). | |
| `racket/src/rktio/`, `racket/collects/racket/file.rkt` | More fixes for Windows, always on: replacing a file without a gap (issue 48), UDP servers whose client has gone (228), a waiting write that kept a processor busy (229), an error when a program can't be started (230), `tcp-connect` to `localhost` without a wait of 2 seconds (231), killing a whole process group (50), arguments for batch files that can't run commands (210). | |
| `racket/collects/ffi/unsafe/com.rkt`, `private/win32.rkt` | Fixes for COM on Windows, always on: busy servers (issue 221), arrays of undeclared size (222), properties with an index (223), dates with a fraction (224). | |
| `pkgs/unix-socket*` | A copy of the library `racket/unix-socket`, with support for Windows (issue 78). | Install the package from `pkgs` |
| `pkgs/named-pipe*` | `racket/named-pipe`: Windows named pipes, as client and server (issue 60). | Install the package from `pkgs` |

`our-patches/tests/run.sh` tests them after a build, and `our-patches/tests/pbchunk.sh` tests pbchunk from start to finish (it builds a
Chez Scheme for portable bytecode first, about a minute).

## More tests

- `our-patches/tests/random.rkt` compares lists, hash tables, numbers, the compiler, fasl, JSON, UTF-8, regular expressions, sets, ports, files and more
  with simple models, on random values. A failure prints the seed that repeats it.
- `our-patches/suite/run-suite.rkt` runs Racket's own suite, one result for each file. `compare.rkt` shows where two systems differ.
  A push of `all-patches` runs both on Linux, macOS and Windows (`.github/workflows/our-suite.yml`). Run it without `PLTADDONDIR`, which
  file.rktl does not expect.
- `our-patches/suite/coverage.rkt` measures which lines of the libraries the suite runs. On 2026-12-31, on Linux x86_64, it was 77.4% of 73,073 lines.
  It doesn't see macros while they run, or what is compiled into the runtime (expander, io, thread, Chez Scheme).
- `our-patches/tests/windows/faults.rkt` shows the faults that the Windows patches correct, on a Racket without them and with them, and `bench.rkt`
  times both. A push of `all-patches` that touches them builds both on Windows and runs them (`our-windows-compare.yml`). Every push of it tests
  the two libraries there, also with curl, .NET, Node.js and a second user (`our-windows.yml`, issue 61).

## Each fix, before and after

`our-patches/fixes/issue-<number>.rktd` names a fix's tests and timings and the build without it: plain 9.4, or `main` when the fault is in a
patch of ours. `all-fixes.rkt` in the same folder runs them all on that build and on `all-patches`, taking turns, and explains the format. A push of `all-patches`
does this on Linux, macOS and Windows, and `table.rkt` makes one table of the results: the job `fixes-table` prints it. It says which
differences are larger than the noise. To see the noise, the build without the fix is also timed against itself.

A new fix needs its `.rktd` file on `patch-notes`, and nothing in the workflow.

`tests/ffi-redirect-cases.rkt` and `tests/no-code-download-cases.rkt` do what `run.sh` does for those two patches, on Windows too.

## Rules

- Nothing here is submitted to Racket's developers unless Marc asks for it, and nobody proposes it to him.
- Describe a fault in words. No links to Racket's issues or pull requests in commit messages: GitHub shows such links on their pages.
- Known faults get an issue in this repository, those with security consequences too (Marc, 2026-12-31). It is public, so nothing from private repositories goes in.
- No pull requests, here or to Racket, unless Marc asks for one (2026-12-31).
- One patch is one commit, with a test, so that each can be taken alone and carried to the next Racket.

## Building

`make base JOBS=4` builds a minimal Racket in `racket/`. `racket/bin/racket` runs it.

## First: sockets that are not Racket's own

The first two are corrected in `patch/3-socket-ports` and `patch/4-fd-wakeup`, and are described here as they were in 9.4.
Seen in 9.4 (Windows) and 9.3 (Linux). The source of the first two was the same on Racket's `master` on 2026-12-30.

1. `unsafe-socket->port` crashes. `racket/src/io/unsafe/port.rkt` hands the system's number to `open-input-output-tcp`, which wants rktio's own structure.
   `unsafe-file-descriptor->port`, just above it, calls `rktio_system_fd` first. A socket needs that with `RKTIO_OPEN_SOCKET`.
2. `unsafe-poll-ctx-fd-wakeup` (`racket/src/io/unsafe/schedule.rkt`) leaves out `RKTIO_OPEN_SOCKET`. On Windows the socket is then waited for as a file, and a
   program that waits with `unsafe-fd->evt` looks again without sleeping. `unsafe-fd->evt` in `racket/collects/ffi/unsafe/port.rkt` knows
   whether it has a socket, but has no way to say so.
3. `unsafe-socket->semaphore` returns `#f` on Windows, which its documentation allows (issue 5). The trial script prints that as no answer.

After changes under `racket/src/io` the generated `racket/src/cs/schemified/io.scm` has to be made again; Racket's build notes say how.

## Then

4. Unix domain sockets on Windows (issue 78) and named pipes (issues 6 and 60) are done; see `fixes/`. `windows-sockets-trial` is the trial that
   came before them, kept for its measurements in `windows-results.txt`.
5. To find out: a call to the socket of a program that had just been killed was accepted once on Windows (`stale.rkt`, corrected and not run since).

## Other faults, seen in 9.4

- `treelist-drop` gives a wrong result in some cases (corrected in `patch/1-treelist-drop`).
- `set-ivar!` in `ffi/unsafe/objc` with `#f` as a variable's first value: reading it then fails with an invalid memory reference (seen in 9.3 on macOS, not tried in 9.4).
- Parallel threads can hang when their custodian ends.
- A hash code table grows, and gives memory back only at a collection.

They were found while working on Rally, whose issues 680, 294 and 396 (in marctjones/rally) describe the first three.
