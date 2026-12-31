# Racket 9.4 for Android, to link into an app

Experimental. Built from marctjones/racket, not by the Racket project: Racket CS 9.4 with this fork's patches.
Tried in Android emulators only (x86_64, Android 11 and 15). The arm64 build has not been run on a phone.

| Folder | What it is |
|---|---|
| `lib/` | `libracketcs.a`, the runtime. Link it with `-llog -lz -lm -ldl` and `-Wl,-z,max-page-size=16384`; into a shared library, which an app needs, also with `-Wl,-Bsymbolic`. Needs Android 11 (API 30) or later. `system.rktd` is for the cross compiler |
| `include/` | `racketcs.h`, `racketcsboot.h`, `chezscheme.h` |
| `boot/` | `petite.boot`, `scheme.boot`, `racket.boot`, uncompressed for a fast start. Give them to `racket_boot` as files or from memory, in this order |
| `collects/`, `etc/` | Racket's base libraries, compiled for this processor |
| `cross/` | arm64 only: what Racket 9.4 on x86_64 Linux needs to compile for arm64 Android |
| `licenses/` | Keep these with what you ship |

An example is `our-patches/mobile-trial/embed.c` in the repository.

## Compile your modules on x86_64 Linux

Use Racket CS 9.4. For x86_64 Android, `raco make` makes the right files, since Android uses the same machine code as Linux.
For arm64, the host's Racket needs its own compiled copy of these libraries, in a folder that you choose (`HOSTZO`). Make it once, then compile.
All paths are full paths, `RACKET` is where Racket 9.4 is installed in place (minimal Racket is enough) and `KIT` is this folder:

    sh KIT/cross/cross-setup.sh RACKET KIT HOSTZO
    RACKET/bin/racket -MCR HOSTZO: --cross-compiler tarm64le KIT/cross -X KIT/collects -G KIT/etc \
      -l racket/base -l compiler/cm -e '(managed-compile-zo "program.rkt")'

## Know before you start

- Start Racket once per process, on a thread with a big stack (64 MB was tried), and set `HOME` and `TMPDIR` first.
- Catch all errors in your main module: one that escapes from the call into Racket ends the process.
- It is built without iconv, so `string-locale-upcase` and its relatives, and `normal-case-path`, fail (issue 399).
- `(system-type 'os*)` answers `linux` (issue 402).
