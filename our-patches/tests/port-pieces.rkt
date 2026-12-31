#lang racket/base
;; Test for reading and peeking into part of a byte string or string, from a port that delivers its
;; bytes in pieces: only the part asked for changes.
;; Run by run.sh:  racket port-pieces.rkt
(define failures 0)
(define (check what got expected)
  (define ok? (equal? got expected))
  (unless ok? (set! failures (add1 failures)))
  (printf "~a ~a~a\n" (if ok? "ok  " "FAIL") what (if ok? "" (format ": ~s, not ~s" got expected))))

;; a port that gives at most `n` bytes at a time
(define (pieces n str)
  (define src (open-input-bytes str))
  (define (upto bstr) (min n (bytes-length bstr)))
  (make-input-port 'pieces
                   (lambda (bstr) (read-bytes-avail! bstr src 0 (upto bstr)))
                   (lambda (bstr skip evt) (peek-bytes-avail! bstr skip #f src 0 (upto bstr)))
                   void))

(for ([n '(1 2 9)])
  (define (try what fill! buffer expected-result expected)
    (define r (fill! buffer (pieces n #"abcdef")))
    (check (format "~a, ~a at a time" what n) (list r buffer) (list expected-result expected)))
  (try "read-bytes! into 2-5" (lambda (b in) (read-bytes! b in 2 5)) (make-bytes 6 46) 3 #"..abc.")
  (try "peek-bytes! into 2-5" (lambda (b in) (peek-bytes! b 0 in 2 5)) (make-bytes 6 46) 3 #"..abc.")
  (try "peek-bytes! into 2-5, skipping 1" (lambda (b in) (peek-bytes! b 1 in 2 5)) (make-bytes 6 46) 3 #"..bcd.")
  (try "peek-bytes! into 2-10, to the end" (lambda (b in) (peek-bytes! b 0 in 2 10)) (make-bytes 10 46) 6 #"..abcdef..")
  (try "peek-bytes! into the whole" (lambda (b in) (peek-bytes! b 0 in)) (make-bytes 4 46) 4 #"abcd")
  (try "read-string! into 2-5" (lambda (s in) (read-string! s in 2 5)) (make-string 6 #\.) 3 "..abc.")
  (try "peek-string! into 2-5" (lambda (s in) (peek-string! s 0 in 2 5)) (make-string 6 #\.) 3 "..abc."))
(exit (if (zero? failures) 0 1))
