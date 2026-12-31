#lang racket/base
;; Issue 105: format reported a later wrong argument, or the wrong arguments, instead of the first.
(require "check.rkt")
(define (msg . args) (raised (lambda () (apply format args))))
(define-syntax-rule (is what e rx) (check (format "~a: ~a" what (short e)) (let ([m e]) (and (string? m) (regexp-match? rx m)))))
(is "~x then ~c" (msg "~x ~c" "no" 'nc) #rx"exact integer.*\"no\"|\"no\".*exact")
(is "~c then ~x" (msg "~c ~x" 'nc "no") #rx"character")
(is "~b then ~b" (msg "~b ~b" 'one 'two) #rx"one")
(is "one wrong ~x" (msg "~x" 1.5) #rx"exact")
(is "~a, then ~x: all arguments are listed" (msg "~a ~x" 1 (quote bad)) #rx"were: 1 .bad")
(is "too few" (msg "~a ~a" 1) #rx"requires 2 arguments, given 1")
(is "too many" (msg "~a" 1 2) #rx"requires 1 arguments?, given 2")
(check-equal "right" (format "~x ~o ~b ~c ~a" 255 8 5 #\z 'k) "ff 10 101 z k")
(finish)
