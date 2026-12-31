# 126: installing a package can delete files outside of its folder

Issue #126. Branch `patch/126-package-path-escape`. Files: `racket/collects/pkg/name.rkt`, `pkg/private/path.rkt`.

## Problem

A package source can name a folder in a repository: `https://host/repo.git?path=lib`. `raco pkg` then makes that folder the whole package: it deletes everything else in the download. For some kinds of URL nothing checked for `..`, so
`git+https://host/repo.git?path=../x` made it delete and move files in the folder that holds the download, usually the system's folder for temporary files. A dependency of a package can be such a URL. A symbolic link in the repository had the same effect.

## Patch

The check for `.` and `..` in `?path=` now covers all git URLs, and `github://` URLs with encoded dots. Before anything is deleted, the path is checked again on disk with links followed; it must stay within the download.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-126.rkt` | 12 of 17 checks fail | all 17 pass |
| `tests-name.rkt` in Racket's suite (`racket-test/tests/pkg`), 5 new URLs | 3 fail | pass |
| `path.rkt` there, `lift-directory-content` with 4 bad paths and a good one | files outside are deleted | pass |

The patch branch was also built by itself, and the first test passes there too.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 14 fixes of this batch. Median of 7 runs and the range (`fixes/bench-issue-126.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| parse a git URL with a path, us | 19.1 (17.8 to 19.4) | 21.1 (19.7 to 35.2) | +10.3% |
| parse a github URL, us | 22.0 (21.6 to 23.5) | 22.4 (21.9 to 37.9) | +1.9% |
| parse a package name, ns | 544 (518 to 866) | 566 (518 to 1,064) | +4.1% |
| make, lift and delete a folder with 10 files, us | 905 (841 to 999) | 986 (800 to 1,158) | +9.0% |

Parsing a git URL with a path comes out 10% slower (2 microseconds), and lifting a folder 9% (80 microseconds, ranges overlap). Both happen once per package, next to a download.

## Alternatives and tradeoffs

- **Check the URL only.** Smaller, but links in the repository get past it.
- **Copy the folder out instead of deleting around it.** Nothing outside is ever deleted. A larger change, with more disk use for big repositories.
- **Tradeoff:** a package whose folder is a link that leads out of its repository is now refused.

## Not tested

macOS, Windows, and Racket BC. The whole `raco pkg install` from a git server was tried on the unpatched build, when the fault was found, and not on the patched one.
