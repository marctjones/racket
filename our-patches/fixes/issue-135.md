# 135 and 214: `directory-list` on Windows missed an entry and lost memory

Issues #135 and #214. Patch: branch `patch/135-directory-list` (`racket/src/rktio/rktio_fs.c`).

## Problem

- **A missing entry.** Windows returns the first entry together with the search. Racket had a flag for "this one hasn't been used yet", which was never set. It held whatever the memory held before, often 0, and then the entry was skipped. In most folders the first entry is `.`, which is left out anyway. The root of a drive has no `.`, so a real file or folder was missing.
- **An empty drive** raised an error, because Windows reports "file not found" when there is nothing at all.
- **Memory.** The search pattern was never freed, about 150 bytes for each call, or more for a long path.

## Patch

Set the flag, take "file not found" for an empty list if the folder exists, and free the pattern, and the path of a link that was followed.

## Tests, before and after

`our-patches/tests/issue-135.rkt`. Windows Server 2022, plain 9.4 and patched built on the same machine. Calls of 500 that gave a wrong list:

| Folder | Without, CS | Without, BC | With, both |
|---|---|---|---|
| `C:\`, first run | 0 | 484 | 0 |
| `C:\`, second run | 481 | 0 | 0 |
| `D:\`, first run | 0 | 500 | 0 |
| `D:\`, second run | 500 | 0 | 0 |
| a new drive with one file, first run | 0 | 500 | 0 |
| a new drive with one file, second run | 500 | 0 | 0 |
| an empty drive | error | error | empty list |
| bytes lost for each call | 150 | 149 | 0 |
| bytes lost for a call that fails | 151 | 151 | 0 |

It is chance whether the first fault shows, because it depends on what the memory held before. It showed with Racket BC in the first run and with Racket CS in the second.

The branch has a test in Racket's own suite, `file.rktl`.

## Performance, before and after

`directory-list` of 100 files, median: 87.7 µs without the patch, 87.6 µs with it.

## Alternatives and tradeoffs

None worth naming. A folder that doesn't exist is still an error.

## Not tested

Network drives.
