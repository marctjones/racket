#lang racket/base
(require racket/tcp)
(define mode (vector-ref (current-command-line-arguments) 0))
(define l (tcp-listen 0 5 #t "127.0.0.1")) (define-values (h1 p1 h2 p2) (tcp-addresses l #t))
(define (go) (with-handlers ([exn:fail? (λ (e) (eprintf "~a: ~a\n" (object-name e) (exn-message e)))]) (if (equal? mode "bind") (tcp-connect "127.0.0.1" p1 "8.8.8.8" 5555) (tcp-connect "127.0.0.1" p1))))
(when (equal? mode "emfile") (let loop ([a '()]) (define f (with-handlers ([exn:fail? (λ (e) #f)]) (open-input-file "/dev/null"))) (when f (loop (cons f a)))))
(go) (eprintf "after\n") (sleep 0.05) (eprintf "slept\n")
