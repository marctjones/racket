;; For all-fixes.rkt, which explains the format
#hash((name . "tcp-accept: running out of file descriptors ends the process")
      (before . plain)
      (tests . (("tests/issue-13.rkt")))
      (timings . (("fixes/bench-issue-13.rkt")))
      (not-on . #hash((windows . "the test limits the number of open files with ulimit"))))
