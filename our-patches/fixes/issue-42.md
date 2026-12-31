# 42: ffi-lib runs a library from the current directory

Issue #42. Branch `patch/42-current-directory`. Files: `racket/collects/ffi/unsafe/private/ffi-lib.rkt`, `racket/collects/ffi/unsafe/objc.rkt`.

## Problem

`(ffi-lib "libfoo")` looks in Racket's library folders, then lets the system search, and at last takes a file of that name from the current
directory. Whoever can put a file into a folder can so run code in a Racket program that is started there. Two cases in Racket itself:

- `ffi/unsafe/objc` asked for `libobj`. The Mac's library is `libobjc`, so the search always came to the current directory. `racket/gui` uses it on a Mac.
- `openssl/libcrypto` and `openssl/libssl`, where the system has no OpenSSL. Where it has one, its own is found first: `ffi-lib` tries every
  version in the system before it looks in the current directory, also when only `libcrypto.so.3` is there and `libcrypto.so.1.1` is planted.

## Patch

- A name without a directory is no longer looked for in the current directory. `"./libfoo"` and `"lib/libfoo"` still are.
- `ffi/unsafe/objc` loads `/usr/lib/libobjc` on macOS, and nothing on other systems.
- The documentation of `ffi-lib` says so.

## Tests, before and after

Linux x86_64. The library planted is a harmless copy.

| Case | Released 9.4 | With this patch |
|---|---|---|
| `(ffi-lib "planted42")`, the file is in the current directory | **loads it** | not found |
| `(ffi-lib "./planted42")` | loads it | loads it |
| `ffi/unsafe/objc`, `libobj` is in the current directory | **loads it** | doesn't |
| `openssl/libcrypto`, no OpenSSL in the system, 1.1 planted | **loads it** | not found |
| `openssl/libcrypto`, only OpenSSL 3 in the system, 1.1 planted | loads the system's | loads the system's |

The first three are in `issue-42.rkt`. The last two were run by hand, with the system's library folder replaced for the test.
In Racket's own suite, `foreign-test.rktl` has two new tests that fail without the patch. With it the whole file passes.

## Performance, before and after

Linux x86_64, 4 shared cores, microseconds per call, median of 9 runs and the range (`issue-42.rkt speed`).

| | Before | After |
|---|---|---|
| A library that is there | 7.7 (7.6 to 14.5) | 8.1 (8.0 to 11.2) |
| A missing library | 65.6 (61.4 to 106.5) | 55.4 (54.1 to 64.1) |

A missing library is reported a little sooner, since there are fewer places to look. A program loads a library once, so neither is noticeable.

## Alternatives and tradeoffs

- **An option of `ffi-lib` that leaves out the current directory.** No program would break, but every library that calls `ffi-lib` would have to use it.
- **Correct only `ffi/unsafe/objc` and `openssl`.** The least change, but other packages load libraries by name in the same way.
- **Tradeoff:** a program that keeps a library beside it and loads it by its bare name from the current directory no longer finds it. It has to
  write `"./libfoo"`, or better `define-runtime-path`. This changes documented behavior.
- **What stays:** the system's own search, which comes before the step that was removed, still includes the current directory for a bare name on
  macOS (`dlopen`) and on Windows (`LoadLibrary`). There, only the change to `ffi/unsafe/objc` closes its case. `openssl/libcrypto` and
  `openssl/libssl` stay open where Racket's own library folder doesn't have them. This is from the independent check, not from a run there.

## Not tested

macOS, where the change to `ffi/unsafe/objc` matters most, Windows, and Racket BC. Current macOS has no file `/usr/lib/libobjc.dylib`; the system keeps
it in a cache. If `dlopen` doesn't find it by that name, functions are looked for among the libraries that are loaded already, as before the patch.

An independent check on Linux tried 14 ways of naming a library, and found no code in the repository that loads one by its bare name from the
current directory.
