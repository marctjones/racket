;; Test for the code flags that compile.ss writes: a `__disable_interrupts` callable sets a flag that
;; doesn't fit in the byte that a function's flags get. Without the patch, `compile-to-port` raises
;; an error in a build with checks (configure --enable-check). A normal build passes either way.
;; Run by run.sh:  scheme --script chez-code-flags.ss
(define ok?
  (guard (c [#t (display-condition c) (newline) #f])
    (let-values ([(o get) (open-bytevector-output-port)])
      (compile-to-port
       (list '(lambda (f) (foreign-callable __disable_interrupts f (int) int)))
       o)
      (let* ([make (load-compiled-from-port (open-bytevector-input-port (get)))]
             [code (make (lambda (x) (+ x 1)))])
        (lock-object code)
        (let ([r ((foreign-procedure (foreign-callable-entry-point code) (int) int) 41)])
          (unlock-object code)
          (= r 42))))))
(printf "~a a callable that disables interrupts is written and read back\n" (if ok? "ok  " "FAIL"))
(exit (if ok? 0 1))
