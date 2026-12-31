#lang racket/base
;; Issue 211: on Windows a subprocess with no environment variables got whatever memory came after the empty list.
;; It is started 200 times, because that memory is sometimes harmless. The program sees its variables with `set`.
(require racket/port racket/string "check.rkt")
(define cmd (build-path (getenv "SystemRoot") "System32" "cmd.exe"))
(define (set-by-cmd names+values)
  (define env (make-environment-variables))
  (for ([nv names+values]) (environment-variables-set! env (car nv) (cdr nv)))
  ;; other things for the memory that the list gets
  (for ([_ (random 20)]) (string->bytes/utf-8 (make-string (random 40) #\=)) (file-exists? (make-string (add1 (random 6)) #\x)))
  (define-values (p o i e)
    (parameterize ([current-environment-variables env]) (subprocess #f #f #f cmd "/c" "set")))
  (close-output-port i)
  (define out (port->string o))
  (subprocess-wait p)
  (close-input-port o) (close-input-port e)
  (cons (subprocess-status p) (filter non-empty-string? (string-split out #rx"\r?\n"))))
(define ours (set-by-cmd (list (cons #"A" #"1") (cons #"B" #"2"))))
(check "with two variables, the program has them" (and (member "A=1" (cdr ours)) (member "B=2" (cdr ours))))
;; `cmd` sets a few of its own
(define own (filter (lambda (s) (not (member s '("A=1" "B=2")))) (cdr ours)))
(define wrong (for/list ([_ 200] #:do [(define r (set-by-cmd '()))] #:unless (equal? (cdr r) own)) r))
(check (format "with none, it has only those that it sets itself (~a of 200 differ~a)" (length wrong) (if (null? wrong) "" (format ", for example ~s" (car wrong))))
       (null? wrong))
(finish)
