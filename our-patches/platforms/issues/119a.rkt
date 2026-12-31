#lang racket/base
(define src (open-input-bytes #"abcdef"))
(define in ; gives one byte at a time
  (make-input-port 's
                   (lambda (b) (read-bytes-avail! b src 0 1))
                   (lambda (b skip evt) (peek-bytes-avail! b skip #f src 0 1))
                   void))
(define b (make-bytes 6 46))
(peek-bytes! b 0 in 2 5)
b ; is #".bc...", should be #"..abc."
