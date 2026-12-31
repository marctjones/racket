#lang racket/base
;; Issue 63: a string of 64 characters or more without the text that a pattern needs is refused at
;; once, as a byte string is. The answers stay those of the pattern on bytes.
(require racket/include racket/list)
(define test-name "regexp-needed-text")
(include "check.rktl")

(define (as n) (make-string n #\a))
(check-time "a*b in 30,000 characters" 200 (check "no match" (not (regexp-match? #rx"a*b" (as 30000)))))
(check-time "a*b, any case" 200 (check "no match" (not (regexp-match? #rx"(?i:a*b)" (as 30000)))))
(check-time "a*b after an accent" 200
            (check "no match" (not (regexp-match? #rx"a*b" (string-append "é" (as 30000))))))
(check-time "a*é" 200 (check "no match" (not (regexp-match? #rx"a*é" (string-append "ü" (as 30000))))))
(check-time "nothing after the last match" 200
            (check-equal "one match" (length (regexp-match* #rx"a*b" (string-append "b" (as 30000)))) 1))

;; what is skipped is still written to `out`, and a prefix still counts
(let ([o (open-output-string)])
  (check-equal "no match, with out" (regexp-match #rx"a*b" (as 100) 0 #f o) #f)
  (check-equal "out has everything" (get-output-string o) (as 100)))
(check "lookbehind into the prefix"
       (regexp-match? #rx"(?<=b)a*$" (as 100) 0 #f #f #"b"))
(check "a start offset and an end offset"
       (and (not (regexp-match? #rx"a*b" (string-append "b" (as 100) "b") 1 101))
            (regexp-match? #rx"a*b" (string-append "b" (as 100) "b") 1 102)))

;; random patterns on random strings, against the same pattern on the encoded bytes
(define seed 63)
(random-seed seed)
(define pieces '("a" "b" "é" "ab" "bé" "[ab]" "[^a]" "[é-ü]" "." "a*" "b+" "é*?" "(?:ab)+" "(a|é)*" "(?i:B)"
                     "(?<=b)" "(?<=ab)" "(?=b)" "(?!é)" "(?i:É)" "日" "[日b]" "^" "$"))
(define letters (list #\a #\a #\a #\b #\é #\ü #\日 #\😀 #\É #\B))
(define (pick l) (list-ref l (random (length l))))
(for ([i 20000])
  (define pattern (apply string-append (for/list ([j (add1 (random 5))]) (pick pieces))))
  (define chars (list->string (for/list ([j (+ 64 (random 12))]) (pick (take letters (add1 (random 10)))))))
  (define rx (regexp pattern))
  (define start (random 5))
  (define expected ; positions in bytes, from a regexp over characters on bytes
    (regexp-match-positions* rx (string->bytes/utf-8 (substring chars start))))
  (define got
    (for/list ([p (regexp-match-positions* rx (substring chars start))])
      (cons (bytes-length (string->bytes/utf-8 (substring chars start (+ start (car p)))))
            (bytes-length (string->bytes/utf-8 (substring chars start (+ start (cdr p))))))))
  (check-equal (format "~s on ~s from ~a" pattern chars start) got expected)
  (check-equal (format "offset: ~s on ~s from ~a" pattern chars start)
               (regexp-match rx chars start) (regexp-match rx (substring chars start))))
(finish)
