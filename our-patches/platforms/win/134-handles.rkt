#lang racket/base
(require "../p.rkt" racket/port racket/tcp)
(define ping (build-path (getenv "SystemRoot") "System32" "hostname.exe"))
(define (try label n f)
  (f) (f) (gc) (sleep 0.2)
  (for ([round 3])
    (define h (open-handles)) (define m (native-memory))
    (for ([i n]) (f)) (gc) (sleep 0.3)
    (printf "~a: ~a handles and ~a bytes per call\n" label (/ (- (open-handles) h) (exact->inexact n)) (quotient (- (native-memory) m) n))))
(try "subprocess, output read, all closed" 60
  (lambda () (define-values (p o i e) (subprocess #f #f #f ping)) (port->string o) (port->string e) (close-input-port o) (close-input-port e) (close-output-port i) (subprocess-wait p)))
(try "subprocess, output not read, all closed" 60
  (lambda () (define-values (p o i e) (subprocess #f #f #f ping)) (close-input-port o) (close-input-port e) (close-output-port i) (subprocess-wait p)))
(define sort.exe (build-path (getenv "SystemRoot") "System32" "sort.exe"))
(try "subprocess, input written, output read, all closed" 60
  (lambda () (define-values (p o i e) (subprocess #f #f #f sort.exe)) (write-bytes #"a\r\nb\r\n" i) (close-output-port i) (port->string o) (close-input-port o) (close-input-port e) (subprocess-wait p)))
