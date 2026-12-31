;; For all-fixes.rkt, which explains the format
#hash((name . "long strings that differ in the middle get the same hash code")
      (before . plain)
      (tests . (("tests/hash-long-string.rkt")))
      (timings . (("fixes/bench-hash-long-string.rkt"))))
