;; For all-fixes.rkt, which explains the format
#hash((name . "regexps on strings of 64 characters or more use a slow path")
      (before . plain)
      (tests . (("tests/regexp-long-string.rkt")))
      (timings . (("fixes/bench-regexp-long-string.rkt"))))
