#lang racket/base
;; Test for special (non-character) values from a port: functions that return characters or bytes
;; raise an error, and only the ones documented to return the special's procedure do so.
;; Run by run.sh:  racket port-specials.rkt
(define failures 0)
(define (check what ok?)
  (unless ok? (set! failures (add1 failures)))
  (printf "~a ~a\n" (if ok? "ok  " "FAIL") what))

;; a port with the bytes of `prefix`, then specials without end
(define (specials [prefix #""])
  (define src (open-input-bytes prefix))
  (define (or-special n) (if (eof-object? n) (lambda (src line col pos) 'special) n))
  (make-input-port 'specials
                   (lambda (bstr) (or-special (read-bytes-avail! bstr src)))
                   (lambda (bstr skip evt) (or-special (peek-bytes-avail! bstr skip #f src)))
                   void))

(define (refused? thunk)
  (with-handlers ([exn:fail:contract? (lambda (e) (regexp-match? #rx"non-character" (exn-message e)))])
    (thunk)
    #f))

(for ([prefix '(#"" #"ab")])
  (for ([(what read) (in-hash
                      (hash "read-string" (lambda (in) (read-string 3 in))
                            "read-string!" (lambda (in) (read-string! (make-string 3) in))
                            "peek-string" (lambda (in) (peek-string 3 0 in))
                            "peek-string!" (lambda (in) (peek-string! (make-string 3) 0 in))
                            "read-bytes" (lambda (in) (read-bytes 3 in))
                            "read-bytes!" (lambda (in) (read-bytes! (make-bytes 3) in))
                            "peek-bytes" (lambda (in) (peek-bytes 3 0 in))
                            "peek-bytes!" (lambda (in) (peek-bytes! (make-bytes 3) 0 in))))])
    (check (format "~a refuses a special after ~s" what prefix)
           (refused? (lambda () (read (specials prefix)))))))

(check "characters before a special are read"
       (equal? '("ab" #"ab" "ab" #"ab")
               (list (read-string 2 (specials #"ab")) (read-bytes 2 (specials #"ab"))
                     (peek-string 2 0 (specials #"ab")) (peek-bytes 2 0 (specials #"ab")))))
(check "read-bytes-avail! returns a procedure" (procedure? (read-bytes-avail! (make-bytes 3) (specials))))
(check "peek-bytes-avail! returns a procedure" (procedure? (peek-bytes-avail! (make-bytes 3) 0 #f (specials))))
(check "read-char-or-special" (eq? 'special (read-char-or-special (specials))))
(check "peek-char-or-special" (eq? 'special (peek-char-or-special (specials))))
(check "peek-byte-or-special" (eq? 'special (peek-byte-or-special (specials))))
(exit (if (zero? failures) 0 1))
