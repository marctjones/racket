# 450: on macOS and Windows, the system takes a library from the current directory

Issue #450. Branch `patch/450-system-library-search`, which starts at the branch for 42 and is of no use without it. File: `racket/src/rktio/rktio_dll.c`.

## Problem

The patch for 42 stops Racket from taking a library from the current directory when its name has no directory in it. On macOS and Windows the system does the
same one step earlier. Racket hands the bare name to `dlopen` or `LoadLibraryExW`, and their search includes the current directory. A file that someone put
into a folder can so run in a Racket program that is started there.

## Patch

- **Windows:** before a library is loaded, `SetDllDirectoryW(L"")` takes the current directory out of the search. If the program has set a directory with that
  function, it is left alone, since that takes the place of the current directory already. The libraries that a library needs are covered too. `PATH` is still searched.
- **macOS:** if the current directory has a file of that name, Racket takes the library if it is loaded already, and otherwise looks by full path in the folders of
  `DYLD_LIBRARY_PATH` and `DYLD_FALLBACK_LIBRARY_PATH`, `/usr/local/lib` and `/usr/lib`. Without such a file, nothing changes.
- **Linux:** nothing changes. Its search doesn't include the current directory.

## Tests, before and after

`issue-450.rkt`, with a harmless copy of a library planted.

| Case | Windows Server 2022, released 9.4 | Windows Server 2022, with 42 and 450 |
|---|---|---|
| Bare name, the file is in the current directory | **loads it** | not found |
| The same with `.dll` | **loads it** | not found |
| `./name` | loads it | loads it |
| Bare name, the folder is in `PATH` | loads it | loads it |
| `version`, with another file of that name in the current directory | the system's | the system's |

- `issue-42.rkt` fails on released 9.4 on Windows, and passes with both patches.
- In Racket's own suite, `foreign-test.rktl` has three new cases that start another Racket in the folder of the library. The file passes on Linux x86_64 and on Windows Server 2022.
- On Linux all cases of both scripts pass with the patches.

What the call does was also asked of Windows itself, without Racket ([run](https://github.com/marctjones/racket/actions/runs/52987261551)):

| | Before the call | After it |
|---|---|---|
| A library elsewhere needs one that is in the current directory | loads it | not found |
| A library that is found through `PATH` | | loads it |
| A program that is started by the process looks in its own current directory | loads it | loads it, so the setting is not passed on |

## Performance, before and after

Windows Server 2022, x64, microseconds per call, median of 5 runs and the range. The released build and ours were compiled differently, so small differences say nothing.

| | Released 9.4 | With 42 and 450 |
|---|---|---|
| A library that is missing | 1,309 (1,287 to 1,315) | 1,252 (1,241 to 1,258) |
| A library that is loaded already | 2.14 (2.14 to 2.17) | 2.75 (2.74 to 2.79) |

The second row doesn't reach the changed code: Racket keeps the libraries that it has loaded.

## Alternatives and tradeoffs

- **Set the directory only while a library loads, and put it back.** Windows doesn't tell a directory that was never set from an empty one, so what is put back could be wrong. Racket's places also load libraries at the same time.
- **`LoadLibraryExW` with the flags for safe folders.** It would also leave out `PATH`, where many programs keep their libraries.
- **Full paths only, on both systems.** The search of the system would have to be written again.
- **Tradeoff, Windows:** the setting is for the whole process. A program in C that contains Racket and loads its own libraries from the current directory stops finding them after Racket has loaded one.
- **Tradeoff, macOS:** when a file of that name is in the current directory, folders that are built into the program (`LC_RPATH`) are not searched.
- **What stays:** a folder in `PATH` or in one of the variables above that others can write to. Between the look for the file and `dlopen`, macOS leaves a moment in which it could appear.

## Not tested

macOS: the run is waiting for a machine. Windows 10 and 11, Racket BC (which shares the file), and programs that contain Racket.
