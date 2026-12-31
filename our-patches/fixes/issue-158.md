# 158: strip-fasl-file and pbchunk fail on compiled code that refers to outside values

Issue #158. Patch: `racket/src/ChezScheme/s/strip.ss`, commit "Chez Scheme: strip and pbchunk use only as many external values as an entry declares".
Branch: `patch/158-strip-externals`, which starts at `main`, because the fault is in our own patch for `PBCHUNK_EXTERNALS`.

## Problem

Compiled code can refer to outside values: objects that are not in the file and are handed over when it is loaded. Racket does this
with the literals of a module. `PBCHUNK_EXTERNALS=<n>` tells `strip-fasl-file` and `pbchunk-convert-file` how many there are.

A compiled file is a series of entries. Each entry has a table of its shared parts and says how many outside values it uses. They take the
last places in that table. The reader ignored that number and put all outside values into the table of every entry.

`compile-to-port` writes two entries, and the first one uses no outside values. The reader still put them there, on top of places that
the entry fills itself. So it stopped:

    Exception in strip-fasl-file: duplicate definition for graph element 3 in bytevector within fasl entry 2

Our first test did not notice, because it used `fasl-write`, which makes one entry that uses all of them.

## Patch

The reader now copies as many outside values as the entry declares, and none if it declares none. The loader in `c/fasl.c` does the same.
The change is a few lines in one place. What is written does not change.

## Tests, before and after

| Test | Without the fix | With it |
|---|---|---|
| `tests/chez-strip-externals.ss`: compiled code with 1, 2 and 40 outside values is stripped, loaded and run | 3 of 3 fail, with the error above | pass |
| the same file: plain data, `fasl-write` with outside values, records | pass | pass |
| Chez Scheme's own suite, `mats/misc.ms`, with the new test `strip-fasl-file-externals` | only the new test fails, with the same error | all pass |
| `tests/pbchunk.sh`: programs become C code, are linked, run, and compared with the interpreter | stops while converting, with the same error | 11 of 11 pass |

To see the failure, build `main` and run `our-patches/tests/run.sh` from this branch.

## Performance, before and after

Linux x86_64, Xeon 2.1 GHz, 2026-12-31. Both versions were built from the same source except for this change, and run in turn.
Each figure is the middle one of several processes' medians (3 for the first three lines, 12 for the others), each over 15 repeats.
`tests/chez-strip-bench.ss` measures it.

| `strip-fasl-file` on | Before | After |
|---|---|---|
| `scheme.boot`, no outside values | 102 ms | 102 ms |
| one entry with 10 outside values | 4.2 ms | 4.3 ms |
| one entry with 1,000 | 4.3 ms | 4.3 ms |
| one entry with 100,000 | 30 ms | 30 ms |
| compiled code with 40 outside values, 9 KB | fails | 2.3 ms |

There is no measurable difference. Runs differ by a few percent, and now and then one took about 45 ms instead of 30, with either version.

- The stripped `petite.boot` and `scheme.boot` are the same, byte for byte, before and after.
- Programs do not run slower or faster: the code runs only while a file is stripped or converted.
- pbchunk was not timed. It uses the same reader.

## Alternatives and tradeoffs

| Way | For | Against |
|---|---|---|
| **Copy the declared number** (chosen) | Follows the file format and the loader. Smallest change. | A `PBCHUNK_EXTERNALS` that is too high is not noticed while stripping (see below). |
| Give outside values only to entries that declare some, and then all of them | Also small. Enough for `compile-to-port`. | Still wrong for an entry that declares some of them. No such file is known. |
| Skip a place that is already filled, instead of an error | No need to look at the number. | Would hide damaged files, and could leave a wrong value in the stripped file. |
| Let each entry say how many there are, and drop `PBCHUNK_EXTERNALS` | Nothing to set, and nothing to get wrong. | The cleanest in the long run, but a larger change to our patch: the writer uses the number too. |

What stays as it was:

- `PBCHUNK_EXTERNALS` has to be right. If it is too low, the reader stops with "incompatible external vector". If it is too high,
  stripping works, but loading then asks for that many values and stops with "incompatible fasl graph external vector length".
- The writer still declares all outside values for every entry it writes, also those that use none. The loader accepts that.

## Other systems

On 2026-12-31 the test and timing above also ran on GitHub's machines, on `main` and on `all-patches`: Linux x86_64 and arm64, macOS 15 (arm64) and Windows Server 2022.
On all four the test fails before and passes after, and none of the 4 timings changed by more than the noise. pbchunk was tested on all but Windows.

## Not tested

- pbchunk on Windows: its test needs a Unix shell and C compiler.
- The time that pbchunk takes.
- Of Chez Scheme's own suite, only `misc.ms` was run on both builds, on Linux x86_64.
