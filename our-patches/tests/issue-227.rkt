#lang racket/base
;; Another process must not be able to listen on a port that this one listens on, and so take its
;; connections. The other process asks for `reuse?`. A server must also be able to listen again
;; right after it has closed its listener.
(require racket/tcp racket/list racket/port compiler/find-exe)

(define (port-of l) (let-values ([(a p b q) (tcp-addresses l #t)]) p))
(define ok? #t)
(define (check good? fmt . args)
  (unless good? (set! ok? #f))
  (printf "~a  ~a\n" (if good? "ok   " "FAULT") (apply format fmt args))
  (flush-output))

;; Says whether it could listen, and then answers each connection with "thief"
(define thief
  '(lambda (p host)
     (define l (with-handlers ([exn:fail? (lambda (x) #f)]) (tcp-listen p 5 #t host)))
     (write (and l #t)) (newline) (flush-output)
     (when l
       (let loop ()
         (define-values (i o) (tcp-accept l))
         (write-string "thief" o)
         (close-output-port o)
         (loop)))))

(define windows? (eq? 'windows (system-type)))

(for* ([reuse? '(#f #t)] [host '("127.0.0.1" #f)] [thief-host '("127.0.0.1" #f)]
       ;; Windows lets another process listen on all addresses beside a listener for one of them,
       ;; and gives it only the connections to the others
       #:unless (and host (not thief-host)))
  (define l (tcp-listen 0 5 reuse? host))
  (define p (port-of l))
  (define-values (sp out in err)
    (subprocess #f #f (current-error-port) (find-exe) "-l" "racket/base" "-l" "racket/tcp"
                "-e" (format "(~s ~s ~s)" thief p thief-host)))
  (define listening? (sync/timeout 60 (wrap-evt (read-line-evt out (quote any)) (lambda (s) (equal? s "#t")))))
  (define owner
    (thread (lambda ()
              (let loop ()
                (define-values (i o) (tcp-accept l))
                (write-string "owner" o)
                (close-output-port o)
                (close-input-port i)
                (loop)))))
  (define answers
    (for/list ([_ 10])
      (define-values (i o) (tcp-connect "127.0.0.1" p))
      (define who (sync/timeout 5 (read-string-evt 5 i)))
      (close-input-port i)
      (close-output-port o)
      who))
  (define taken (count (lambda (a) (not (equal? a "owner"))) answers))
  (check (and (not listening?) (= 0 taken))
         "listener on ~a, reuse? ~a; other process on ~a: ~a, and took ~a of 10 connections"
         (or host "all addresses") reuse? (or thief-host "all addresses")
         (if listening? "could listen" "refused") taken)
  (kill-thread owner)
  (subprocess-kill sp #t)
  (close-input-port out)
  (close-output-port in)
  (tcp-close l))

;; A new listener in place of a closed one, by what became of a connection that the old one accepted
(for* ([reuse? '(#t #f)] #:when (or reuse? windows?) ; elsewhere this is what `reuse?` is for
       [state '(open server-closed-first client-closed-first)])
  (define worked
    (for/sum ([_ 10])
      (define l (tcp-listen 0 5 reuse? "127.0.0.1"))
      (define p (port-of l))
      (define-values (ci co) (tcp-connect "127.0.0.1" p))
      (define-values (si so) (tcp-accept l))
      (define (close-server) (close-output-port so) (close-input-port si))
      (define (close-client) (close-output-port co) (close-input-port ci))
      (case state
        [(server-closed-first) (close-server) (read-byte ci) (close-client)]
        [(client-closed-first) (close-client) (read-byte si) (close-server)]
        [else (void)])
      (tcp-close l)
      (begin0
        (with-handlers ([exn:fail? (lambda (x) 0)])
          (tcp-close (tcp-listen p 5 reuse? "127.0.0.1"))
          1)
        (close-server)
        (close-client))))
  (check (= worked 10) "listening again, reuse? ~a, connection ~a: ~a of 10" reuse? state worked))

(exit (if ok? 0 1))
