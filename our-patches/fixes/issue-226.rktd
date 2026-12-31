#hash((name . "Parallel threads that use the same input port can freeze Racket")
      (before . plain)
      (tests . (("tests/port-lock-freeze.rkt")))
      (timings . (("fixes/bench-port-lock.rkt"))))
