#lang racket/base
;; makes random expressions, compiles them as a module, and compares with interpreting them
(require racket/system racket/file racket/port)
(define seed (vector-ref (current-command-line-arguments) 0))
(define py (or (find-executable-path (if (eq? (system-type) 'windows) "python.exe" "python3")) (find-executable-path "python")))
(define d (make-temporary-directory)) (define m (build-path d "m.rkt"))
(call-with-output-file m (lambda (o) (parameterize ([current-output-port o]) (system* py "repros/second-pass/sch.py" seed))))
(parameterize ([current-command-line-arguments (vector (path->string m))]) (dynamic-require (path->complete-path "repros/second-pass/schr.rkt") #f))
(delete-directory/files d)
