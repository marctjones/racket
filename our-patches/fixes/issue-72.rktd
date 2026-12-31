;; For all-fixes.rkt, which explains the format
#hash((name . "write-json is slow for strings that need escapes")
      (before . plain)
      (tests . (("tests/json-strings.rkt")))
      (timings . (("fixes/bench-json-strings.rkt"))))
