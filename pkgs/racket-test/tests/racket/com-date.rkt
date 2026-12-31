#lang racket/base
(require rackunit
         ffi/com)

;; Dates with a fraction of a second; this object takes its arguments in boxes
(when (eq? 'windows (system-type))
  (define d (com-create-instance "Scripting.Dictionary"))
  (for ([ns '(0 1000 400000000)])
    (com-invoke d "RemoveAll")
    (com-invoke d "Add" (box "k") (box (date* 56 34 12 31 12 2026 4 364 #f 0 ns "UTC")))
    (define r (com-get-property d (list "Item" (box "k"))))
    (check-equal? (list (date-year r) (date-month r) (date-day r) (date-hour r) (date-minute r) (date-second r))
                  '(2026 12 31 12 34 56)))
  (com-release d))
