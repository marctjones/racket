#lang racket/base
;; an invalid memory reference: an exception, or the end of the process?
(require racket/port)
(define me (let ([p (find-system-path 'exec-file)]) (if (absolute-path? p) p (find-executable-path p))))
(define (run what e) (define-values (p o i er) (subprocess #f #f 'stdout me "-l" "racket/base" "-l" "ffi/unsafe" "-l" "racket/unsafe/ops" "-e" (format "(display \"written before, \") (with-handlers ([void (lambda (x) (printf \"caught: ~~a\" (exn-message x)))]) ~a)" e)))
  (define s (port->string o)) (subprocess-wait p) (printf "~a: exit ~a, printed ~s\n" what (number->string (subprocess-status p) 16) s))
(run "ptr-ref of address 8" "(ptr-ref (cast 8 _intptr _pointer) _int)")
(run "unsafe-car of a number" "(unsafe-car 100000)")
(run "strlen of address 8 (a C function)" "((get-ffi-obj 'strlen (ffi-lib \"ucrtbase\" #:fail (lambda () #f)) (_fun _intptr -> _size)) 8)")
