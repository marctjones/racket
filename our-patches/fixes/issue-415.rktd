;; For all-fixes.rkt, which explains the format
#hash((name . "call-with-semaphore and semaphore-wait/enable-break are slow when the semaphore is ready")
      (before . plain)
      (tests . (("tests/semaphore-enable-break.rkt")))
      (timings . (("fixes/bench-semaphore-enable-break.rkt"))))
