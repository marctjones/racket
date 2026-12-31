;; An ordinary build can't show this fault, so the test runs a compiler with checks, made from each source
#hash((name . "the build with internal checks stops")
      (before . plain)
      (tests . (("tests/chez-code-flags-checked.ss" checked-compiler)))
      (timings . (("fixes/bench-compile.rkt"))))
