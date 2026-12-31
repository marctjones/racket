;; Test for issue 116 in every build: chez-code-flags.ss fails only when the compiler checks its own work, so this
;; loads a compiler that does, made from the same source, and lets it write the same function.
;;   scheme --script chez-code-flags-checked.ss <that compiler, a file named xpatch>
(load (car (command-line-arguments)))
(define ok?
  (guard (c [#t (display-condition c) (newline) #f])
    (let-values ([(o get) (open-bytevector-output-port)])
      (compile-to-port (list '(lambda (f) (foreign-callable __disable_interrupts f (int) int))) o)
      (< 0 (bytevector-length (get))))))
(printf "~a a callable that disables interrupts is written by a compiler with checks\n" (if ok? "ok  " "FAIL"))
(exit (if ok? 0 1))
