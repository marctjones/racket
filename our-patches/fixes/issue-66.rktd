;; For all-fixes.rkt, which explains the format
#hash((name . "emptying a mutable hash table one key at a time is quadratic")
      (before . plain)
      (tests . (("tests/hash-empty-out.rkt")))
      (timings . (("fixes/bench-hash-empty-out.rkt"))))
