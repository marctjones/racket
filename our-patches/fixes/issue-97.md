# 97: a mistake in config.rktd lets code be downloaded

Issue #97. Branch `patch/97-config-mistakes`, which starts at `main` since it changes a patch of ours. File: `racket/collects/net/no-code-download.rkt`.
This also explains the patch that it changes.

## Problem

Apple doesn't let an iOS app download code. Our patch adds a switch, `code-download-disabled` in the installation's `config.rktd`, that makes the package
manager, the git client and PLaneT refuse. It failed open: only the exact value `#t` turned it on.

- With `(code-download-disabled . true)`, an easy slip in that format, downloads were allowed, and nothing said so.
- A `config.rktd` that can't be read also counted as "allowed". Issue #97 said that `git-checkout` then downloads. That was wrong: with such a
  file `net/git-checkout` doesn't load at all, because other parts of Racket read the file too. It only matters for code that asks the switch directly.

The message said "on iOS" on every system.

## Patch

Anything but `#t` or `#f` refuses, and so does a file that can't be read. The message says which of the two it is. A failure to read isn't remembered, so that a
passing one, such as in a sandbox, doesn't block downloads for the rest of the run.

## Tests, before and after

`our-patches/tests/run.sh`, against a closed port of the same machine:

| Case | Plain 9.4 | First patch | With this patch |
|---|---|---|---|
| `#t`: four ways to download | all four try | all refused | all refused |
| No switch: the same four | all try | all try | all try |
| `true` in place of `#t`: `git-checkout` | tries | **tries** | refused |
| A file with a missing parenthesis, asking the switch | no such switch | **allowed** | refused |

## Performance, before and after

Linux x86_64, 4 shared cores. Median of 9 runs and the range (`fixes/bench-no-download.rkt`). Each table is a set of runs of its own.

| | First patch | With this patch | Change of the median |
|---|---|---|---|
| Load `net/git-checkout`, ms | 187 (164 to 301) | 179 (165 to 254) | -4.3% |
| `git-checkout` from a closed port, us | 175 (162 to 207) | 166 (156 to 187) | -5.1% |

| | Without either patch | With this patch | Change of the median |
|---|---|---|---|
| Load `net/git-checkout`, ms | 169 (162 to 247) | 179 (170 to 239) | +6.1% |
| `git-checkout` from a closed port, us | 184 (165 to 199) | 184 (162 to 207) | -0.4% |

No measurable cost. The file is read once, at the first download.

## Alternatives and tradeoffs

- **Leave the code for downloading out of the iOS build.** The strongest guarantee, but the package manager is spread over many files, and each new Racket would need the work again.
- **A parameter or an environment variable.** Easier to set, but a program could turn it off.
- **Check the value when Racket is installed or built.** Finds the slip earlier, but not in a file that is edited afterwards.
- **Tradeoff:** the switch stops Racket's own ways to download code. A program that fetches a file by itself and runs it is not stopped.

## Not tested

macOS, Windows, iOS, and a PLaneT download, which is checked in the code but has no test.
