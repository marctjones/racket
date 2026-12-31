#hash((name . "strip-fasl-file and pbchunk fail on compiled code with outside values")
      (before . main)
      (tests . (("tests/chez-strip-externals.ss" scratch) ("tests/pbchunk.sh" scratch)))
      (timings . (("tests/chez-strip-bench.ss" scratch scheme.boot))))
