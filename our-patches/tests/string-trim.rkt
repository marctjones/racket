#lang racket/base
;; Issue 65: `string-trim` looks from the ends, so whitespace inside a string costs nothing. The answers
;; are those of the regexps that it used before.
(require racket/include racket/string racket/list)
(define test-name "string-trim")
(include "check.rktl")

(define spaces (make-string 30000 #\space))
(define inside (string-append "a" spaces "b"))
(check-time "30,000 spaces inside" 100 (check "same" (equal? inside (string-trim inside))))
(define commas (string-append "a" (make-string 30000 #\,) "b"))
(check-time "30,000 commas inside" 100 (check "same" (equal? commas (string-trim commas "," #:repeat? #t))))

;; as in the unpatched `racket/string`
(define (reference str sep l? r? +?)
  (define s0 (cond [(not sep) "\\s+"] [(string? sep) (regexp-quote sep)] [else (object-name sep)]))
  (define s (if (and +? sep) (string-append "(?:(?:" s0 "))+") (string-append "(?:" s0 ")")))
  (define make (if (or (not sep) (pregexp? sep)) pregexp regexp))
  (define len (string-length str))
  (define l (let ([p (and l? (regexp-match-positions (make (string-append "^" s)) str))]) (if p (cdar p) 0)))
  (define r (let ([p (and r? (regexp-match-positions (make (string-append s "$")) str))]) (if p (caar p) len)))
  (substring str l (if (< r len) (max l r) len)))
(random-seed 65)
(define (pick l) (list-ref l (random (length l))))
(for ([i 60000])
  (define str (list->string (for/list ([j (random 9)])
                              (pick '(#\a #\a #\b #\space #\tab #\newline #\return #\page #\vtab #\u00A0 #\é)))))
  (define sep (pick (list #f #f "a" "aa" "ab" "aba" " " "é" "" #rx"a" #rx"a|b" #px"\\s" #rx"")))
  (define-values (l? r?) (values (pick '(#t #t #f)) (pick '(#t #t #f))))
  (define +? (and (not (member sep (list "" #rx""))) (pick '(#t #f)))) ; an error for those
  (define got (if sep
                  (string-trim str sep #:left? l? #:right? r? #:repeat? +?)
                  (string-trim str #:left? l? #:right? r? #:repeat? +?)))
  (check-equal (format "~s" (list 'string-trim str sep l? r? +?)) got (reference str sep l? r? +?)))

(define-syntax-rule (message e) (with-handlers ([exn:fail:contract? exn-message]) e))
(check "bad string" (regexp-match? #rx"string-trim: contract violation.*expected: string[?]" (message (string-trim 1))))
(check "bad separator" (regexp-match? #rx"expected: [(]or/c string[?] regexp[?][)]" (message (string-trim "a" 1))))
(check-equal "split" (string-split ",,a,,b,," ",") '("" "a" "" "b" ""))
(check-equal "split, repeat" (string-split ",,a,,b,," "," #:repeat? #t) '("a" "b"))
(finish)
