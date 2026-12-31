#lang racket/base
(define racket (let ([p (find-system-path 'exec-file)]) (if (absolute-path? p) p (find-executable-path p))))
(for ([k 200]) (parameterize ([current-environment-variables (make-environment-variables)])
  (with-handlers ([exn:fail? (lambda (x) (eprintf "~a\n" (exn-message x)))]) (define-values (p o i e) (subprocess #f #f #f racket "-n" "-e" "")) (subprocess-wait p) (when (< k 3) (eprintf "~a\n" (subprocess-status p))) (close-input-port o) (close-output-port i) (close-input-port e))))
(eprintf "200 started\n")
