#lang racket/base
;; Issue 30: gunzip and inflate made up data when the input was cut off.
(require file/gzip file/gunzip racket/port "check.rkt")
(define (gz bs) (define o (open-output-bytes)) (gzip-through-ports (open-input-bytes bs) o #f 0) (get-output-bytes o))
(define (gunz bs) (define o (open-output-bytes)) (gunzip-through-ports (open-input-bytes bs) o) (get-output-bytes o))
(define (raw bs) (define o (open-output-bytes)) (deflate (open-input-bytes bs) o) (get-output-bytes o))
(define text #"hello world, hello world")
(random-seed 30)
(define noise (apply bytes (for/list ([i 5000]) (random 256))))
(define (error? bs) (string? (raised (lambda () (gunz bs)))))
(check-equal "whole text" (gunz (gz text)) text)
(check-equal "whole random data" (gunz (gz noise)) noise)
(check "random data cut to 2,000 bytes is an error" (error? (subbytes (gz noise) 0 2000)))
;; the last 8 bytes are a checksum and a length, which are not needed to decode
(check-equal "lengths at which a cut text is accepted"
             (let ([z (gz text)]) (for/list ([n (- (bytes-length z) 8)] #:unless (error? (subbytes z 0 n))) n))
             '())
(check "data without anything after it is decoded, although decoding looks ahead"
       (for/and ([n 300])
         (define d (subbytes noise 0 n))
         (define in (open-input-bytes (raw d)))
         (define o (open-output-bytes))
         (inflate in o)
         (equal? d (get-output-bytes o))))
(define in (open-input-bytes (bytes-append (raw text) #"more")))
(inflate in (open-output-nowhere))
(check-equal "inflate leaves what follows the data" (port->bytes in) #"more")
(finish)
