#lang racket
(for ([c (list (<=/c +inf.0) (>=/c -inf.0) (between/c -inf.0 +inf.0) (<=/c 1) (=/c +nan.0) (between/c 0 +nan.0) (</c +inf.0))])
  (printf "~s pred ~a proj ~a\n" (contract-name c) ((flat-contract-predicate c) +nan.0) (with-handlers ([exn:fail? (lambda (x) 'rejected)]) (contract c +nan.0 'p 'n) 'ok)))
