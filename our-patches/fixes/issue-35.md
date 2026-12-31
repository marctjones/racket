# 35: build-path on Unix drops the first character of some paths

Issue #35. Branch `patch/35-build-path-backslash`. Files: `racket/src/cs/schemified/io.scm`, `racket/src/io/path/build.rkt`.

## Problem

On Linux and macOS a backslash is an ordinary character in a file name. When a path started with two characters that are each `/` or `\`, `build-path` dropped the first:

| Call | Result | What changed |
|---|---|---|
| `(build-path (string->path "\\/etc") "passwd")` | `/etc/passwd` | a relative path became absolute |
| `(build-path (string->path "/\\a") "x")` | `\a/x` | an absolute path became relative |

`simplify-path` and `find-files` use the same code. In a folder that holds a folder named `\` with `etc/hostname` in it, `find-files` listed the real `/etc/hostname`. So whoever can put such a folder there, with an archive for example, decides which file outside is read.

## Patch

Dropping the character is for Windows, where two of them at the start mean a network path. It is now done only for Windows paths.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-35.rkt` | 8 of 15 checks fail | all 15 pass |
| `racket/path.rktl` in Racket's suite, new cases | fail | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 13 fixes of the sixth batch. Median of 7 runs and the range (`fixes/bench-issue-35.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| build-path, two paths, ns | 136 (131 to 202) | 127 (124 to 246) | -6.5% |
| build-path, four parts, ns | 2,923 (2,886 to 3,766) | 2,918 (2,725 to 3,854) | -0.2% |
| simplify-path with .., ns | 2,671 (2,596 to 4,979) | 2,645 (2,531 to 2,949) | -1.0% |

No measurable change.

## Alternatives and tradeoffs

- **Check inside `combine-build-elements`.** It is also called from the Windows part only, so the check would run for nothing there.
- **Tradeoff:** `(build-path "//a" "b")` on Unix gives `//a/b` and not `/a/b`. Both name the same file on Linux and macOS, and `simplify-path` still gives `/a/b`.

## Not tested

macOS, Windows, and Racket BC.
