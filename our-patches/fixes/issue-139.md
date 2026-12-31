# 139: long links and small leaks on Windows

Issue #139. Patch: branch `patch/139-small-windows-faults` (`racket/src/rktio/rktio_fs.c`).

## Problem

- **`resolve-path` ignored long links.** For a link with a target of more than about 250 characters it returned the link itself, without an error. Windows reports a buffer that is too small in two ways, and Racket knew only one.
- **Leaks.** Asking about a link lost a copy of its path, and a rename that failed because the target exists lost the path too.

## Patch

Enlarge the buffer for both errors, and free the copies.

Two other points in the issue have no patch:

- **`#:replace-permissions?`** can't make a read-only file writable. Opening such a file fails first, as it does on Unix, so the line that looked wrong is never reached.
- **Two programs that append to one file** overwrite each other. The reference describes `'append` on Windows as a move to the end when the file is opened. Changing that would be a new behaviour, and needs a decision.

## Tests, before and after

`our-patches/tests/issue-139.rkt`. Windows Server 2022, plain 9.4 and patched built on the same machine. Racket CS and BC agree on the links:

| Case | Without the patch | With it |
|---|---|---|
| `resolve-path`, target of 100 characters | right | right |
| `resolve-path`, target of 300, 700 or 2,000 characters | the link itself | right |
| Memory lost by `link-exists?` of a link | 137 bytes a call | 0 |
| Memory lost by `file-exists?` of a link | 147 bytes a call | 0 |
| Memory lost by a rename onto a file that exists | 274 bytes a call | 0 |

The branch has a test in Racket's own suite, `file.rktl`.

## Performance, before and after

| Medians, Racket CS | Without | With |
|---|---|---|
| `file-exists?` of a link | 63.5 µs | 62.9 µs |
| `resolve-path` of a short link | 26.6 µs | 26.5 µs |

## Alternatives and tradeoffs

- **A buffer of 16 KB from the start**, the most that Windows allows for a link. No loop, but much more memory for the usual short link.

## What stays

A small leak: when a check of a folder follows a link and then fails, the path that it found is lost.

## Not tested

Links to network folders.
