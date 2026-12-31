(module key '#%kernel (void '#:errortrace-dont-annotate)
  ;; What coverage.rkt puts into the measured modules calls `hit!`. The marks are bytes of the file that
  ;; COVERAGE_MARKS names, shared by all processes, places and namespaces of a test run, so that a test that
  ;; ends its own process still counts. Without that variable nothing is recorded.
  (#%require '#%foreign)
  (define-values (marks)
    (let-values ([(name) (environment-variables-ref (current-environment-variables) #"COVERAGE_MARKS")])
      (if name
          (let-values ([(call) (lambda (f ins out) (ffi-call (ffi-obj f (ffi-lib #f)) ins out))])
            (let-values ([(fd) ((call #"open" (list _bytes _int32) _int32) (bytes-append name #"\0") 2)])
              (let-values ([(p) ((call #"mmap" (list _pointer _int64 _int32 _int32 _int32 _int64) _pointer)
                                 #f (file-size (bytes->path name)) 3 1 fd 0)])
                ((call #"close" (list _int32) _int32) fd)
                p)))
          #f)))
  (define-values (hit!) (lambda (i) (if marks (ptr-set! marks _uint8 i 1) (void))))
  (#%provide hit!))
