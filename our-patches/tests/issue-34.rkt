#lang racket/base
;; Issue 34: read-json turned -0.0 into 0.0.
(require json "check.rkt")
(for ([s '("-0.0" "-0.000" "-0e0" "-0.0e5" "-0E-3" "-1e-400")])
  (check-equal s (string->jsexpr s) -0.0))
(for ([s '("0.0" "0e0" "0.0e5")]) (check-equal s (string->jsexpr s) 0.0))
(check-equal "-0" (string->jsexpr "-0") 0)
(for ([x '(-0.0 0.0 -1.5 1.5 -1e-300 5e-324 -5e-324)])
  (check-equal (format "~a written and read" x) (string->jsexpr (jsexpr->string x)) x))
(check-equal "in a list" (string->jsexpr "[-0.0,0.0,-2.5,-3]") '(-0.0 0.0 -2.5 -3))
(finish)
