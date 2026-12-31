#lang racket/base
;; Issue 108: a subprocess that couldn't start left its pipes open.
(require racket/system "check.rkt")
(define fd-dir (for/first ([d '("/proc/self/fd" "/dev/fd")] #:when (directory-exists? d)) d))
(define (inner n)
  ;; run in a process of its own with a low limit: take all but `n` descriptors, then fail
  (define (open-one) (with-handlers ([exn:fail? (lambda (e) #f)]) (open-input-file "/dev/null")))
  (define held (let loop ([l '()]) (define p (open-one)) (if p (loop (cons p l)) l)))
  (for ([p (in-list held)] [_ (in-range n)]) (close-input-port p))
  (define rest (list-tail held n))
  (define (free) (let* ([l (let loop ([l '()]) (define p (open-one)) (if p (loop (cons p l)) l))]) (for-each close-input-port l) (length l)))
  (define before (free))
  (define failed (with-handlers ([exn:fail? (lambda (e) #t)])
                   (define-values (s o i e) (subprocess #f #f #f "/bin/true"))
                   (subprocess-wait s) (close-input-port o) (close-output-port i) (close-input-port e) #f))
  (define after (free))
  (printf "~s\n" (list failed (- before after)))
  (for-each close-input-port rest))
(define args (current-command-line-arguments))
(cond
  [(= 1 (vector-length args)) (inner (string->number (vector-ref args 0)))]
  [(not fd-dir) (check "needs Unix" #t) (finish)]
  [else
   (define racket (find-system-path 'exec-file))
   (define self (path->string (resolved-module-path-name (variable-reference->resolved-module-path (#%variable-reference)))))
   (for ([n '(1 2 3 4 5)])
     (define o (open-output-string))
     (parameterize ([current-output-port o])
       (system* "/bin/sh" "-c" "ulimit -n 100; exec \"$0\" \"$@\"" (if (absolute-path? racket) racket (find-executable-path racket)) self (number->string n)))
     (define r (let ([s (get-output-string o)]) (if (equal? s "") s (read (open-input-string s)))))
     (check-equal (format "~a free descriptors: failed, and descriptors lost" n) r '(#t 0)))
   (finish)])
