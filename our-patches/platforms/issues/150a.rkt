#lang racket
(struct few (l)
  #:methods gen:set
  [(define (set-member? s x) (and (member x (few-l s)) #t))
   (define (set-add s x) (if (member x (few-l s)) s (few (cons x (few-l s)))))
   (define (set-remove s x) (few (remove x (few-l s))))
   (define (set-first s) (car (few-l s)))
   (define (set-empty? s) (null? (few-l s)))
   (define (set-clear s) (few '()))
   (define (set-copy-clear s) (few '()))])

(set->list (set-symmetric-difference (few '(1 2)) (few '(2 3))))
