#lang racket/base
;; Issue 19: regexps stepped back by the wrong width.
(require "check.rkt")
(define pos regexp-match-positions)
(check-equal "conditional, bytes" (pos #px#"^(?:(?(?=a)ab|c))*([^abc])" #"cab") #f)
(check-equal "conditional, string" (pos #px"(?:(?(?=a)ab|c))*cab" "ccabab") '((0 . 4)))
(check-equal "cut around a character of several bytes" (pos #px"(?>.)*a" "baλλλλ") '((0 . 2)))
(check-equal "group in a lookahead is that of the last step kept"
             (pos #px"(?:(?=(.))a)*ab" "aab") '((0 . 3) (0 . 1)))
(check-equal "group in a lookbehind" (pos #px"(?:a(?<=(a)))*ab" "aab") '((0 . 3) (0 . 1)))
;; Pairs of patterns that mean the same, on random strings
(random-seed 19)
(define pairs
  '(("(?:(?(?=a)ab|c))*" "(?:ab|c)*") ("(?:(?(?=a)ab|c)){1,3}" "(?:ab|c){1,3}")
    ("((?(?=a)ab|c))*" "(ab|c)*") ("(?:(?(?=a)aλ|[^a]))*" "(?:aλ|[^a])*")
    ("(?>.)*" ".*") ("(?>[^a])*" "[^a]*") ("(?>.){2,4}" ".{2,4}") ("((?>.))*" "(.)*")))
(define ends '("a" "cab" "ab" "λ" "([^ab])" "$" "c$"))
(check-equal "patterns that differ from an equal one"
             (for*/list ([p pairs] [e ends] [start '("" "^")]
                         #:unless (let ([r1 (pregexp (string-append start (car p) e))]
                                        [r2 (pregexp (string-append start (cadr p) e))])
                                    (for/and ([i 300])
                                      (define s (build-string (random 9) (lambda (i) (string-ref "abcλ" (random 4)))))
                                      (equal? (pos r1 s) (pos r2 s)))))
               (string-append start (car p) e))
             '())
(finish)
