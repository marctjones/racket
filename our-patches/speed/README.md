# How fast this copy is, compared with Racket itself

`compare.rkt` times several builds of Racket with the same programs, in turns, and `report.rkt` makes a table that tells real
differences from noise. Both say at the top how they work. `programs.rkt` and `library.rkt` hold the measurements, in groups:

| Group | What is measured |
|---|---|
| `start` | Starting Racket, loading `racket/base`, `racket`, `racket/contract`, `syntax/parse` and `racket/gui/base`, and the memory each takes |
| `compile` | Expanding and compiling five programs: plain functions, contracts, classes, `match`, `syntax-parse` macros |
| `library` | What programs do with Racket's core and libraries, and the collector |
| `classic`, `shootout` | Benchmark programs that come with Racket's source (`pkgs/racket-benchmarks`) |
| `changed` | The timings of our own fixes (`../fixes`), which show what the patches changed |

To compare a new `all-patches`, build it and plain 9.4 with `make base` on the same machine, let nothing else run, and then:

    racket our-patches/speed/compare.rkt -o results.rktd --rounds 11 \
      --build 9.4=plain/racket/bin/racket --build fork=fork/racket/bin/racket
    racket our-patches/speed/report.rkt --all results.rktd

On GitHub, a change to `speed-run.txt` starts `.github/workflows/our-speed.yml`, which does this on Linux, macOS and Windows with
the newest `all-patches`, plain 9.4 and Racket's own development version, and compares earlier releases with 9.4. The table is in
the log of each job, and so are the results themselves, after the line `=== results`, as text made by `gzip` and `base64`.

A build from source and a released one can differ in speed, so the releases are only compared with each other.
