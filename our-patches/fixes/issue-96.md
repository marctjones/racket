# 96: ffi-lib loads another library than the one named

Issue #96. Branch `patch/96-ffi-lib-opt-in`, which starts at `main` since it changes a patch of ours. Files: `racket/collects/ffi/unsafe/private/ffi-lib.rkt`
and `ffi-lib-redirect.rkt`. This also explains the patch that it changes.

## Problem

On iOS and Android a program can't keep its libraries where Racket's code looks for them. Our first patch solved that in two ways: `PLT_FFI_LIB_REDIRECT`
names another file for a library, and a missing absolute path was looked for by its last part in Racket's library folders. The second way was always on, on every
system. So `(ffi-lib "/opt/vendor/libfoo.so")`, when that file is missing, could load some other `libfoo.so`, and nothing said so. Plain Racket raises an error.

The patch also rewrote the middle of `get-ffi-lib*`. It was the only one of ours that conflicted when tried on Racket 9.1 and 8.18.

## Patch

- The search needs a folder in `PLT_FFI_LIB_REDIRECT`. Without the variable `ffi-lib` does what plain Racket does.
- The logic is in a new file. Racket's own file differs from 9.4 in a `require`, two changed lines and two new ones.

## Tests, before and after

`our-patches/tests/run.sh` puts a library in one of Racket's library folders and asks for `/nonexistent/Zz.framework/Zz`.

| Case | Plain 9.4 | First patch | With this patch |
|---|---|---|---|
| No variable, the file is in a library folder | error, as it should | **loads the other file** | error, as it should |
| Variable with a folder, the file is in a library folder | not found | loads it | loads it |
| Variable with a folder that has the file | not found | loads it | loads it |
| Variable with `name=path` | not found | loads it | loads it |

## Performance, before and after

Linux x86_64, 4 shared cores. Microseconds per call, median of 9 runs and the range (`fixes/bench-ffi-lib.rkt`). Each table is a set of runs of its own.

| | First patch | With this patch | Change of the median |
|---|---|---|---|
| A library that is there | 35.7 (30.8 to 54.2) | 30.7 (27.7 to 50.0) | -14.0% |
| A missing library | 69.9 (63.3 to 97.3) | 61.5 (56.5 to 106) | -11.9% |
| A missing absolute path | 52.7 (49.8 to 84.0) | 22.6 (21.4 to 36.1) | -57.1% |

| | Without either patch | With this patch | Change of the median |
|---|---|---|---|
| A library that is there | 32.2 (25.2 to 61.5) | 32.4 (27.3 to 47.6) | +0.7% |
| A missing library | 60.7 (55.6 to 136) | 63.9 (58.3 to 113) | +5.2% |
| A missing absolute path | 16.4 (13.4 to 59.8) | 23.5 (19.0 to 37.6) | +43.4% |

A missing absolute path costs about 7 microseconds more than in plain Racket, for one more look whether the file exists. The other differences are
within the spread of the runs. A program loads a library once, so none of this is noticeable.

## Alternatives and tradeoffs

- **Keep the search on, and log it.** Programs would still run with the wrong library.
- **Turn it on for iOS and Android only.** No variable to set there, but a difference between systems that is hard to test on a computer.
- **No patch; give each program the right paths.** The least to carry, but the paths are in libraries that others wrote.
- **Tradeoff:** an app that relied on the search without the variable no longer finds its libraries. racket-mobile may be one: before it takes this
  patch, it has to set the variable with at least one folder.

## Not tested

macOS, Windows, iOS and Android, and racket-mobile itself.
