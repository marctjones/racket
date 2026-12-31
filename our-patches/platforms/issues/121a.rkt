#lang racket
(contract (non-empty-listof any/c) '() 'p 'n)       ; returns '(), should be an error
(contract (non-empty-listof integer?) '() 'p 'n)    ; error, correct

(contract-stronger? (non-empty-listof number?) (list*of number? string?))    ; #t, should be #f
(contract-stronger? (list/c number?) (list*of number? string?))              ; #t, should be #f
(contract-stronger? (*list/c any/c any/c) (*list/c any/c any/c any/c))       ; #t, should be #f
(contract-stronger? (non-empty-listof (-> any)) (cons/c (-> any) (listof (-> any))))
; internal error: prop:contract-accessor: contract violation
