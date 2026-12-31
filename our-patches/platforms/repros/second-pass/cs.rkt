#lang racket/base
(require ffi/unsafe)
;; heap damage from an undersized packed struct
(define-cstruct _q ([a _int8] [b _int8] [c _int8] [d _int16]) #:alignment 4)
(define-cstruct _w ([a _int32] [b _int16] [c _int8] [d _int64]) #:alignment 4)
(printf "q ~a w ~a offs ~a\n" (ctype-sizeof _q) (ctype-sizeof _w) (compute-offsets (list _int32 _int16 _int8 _int64) 4))
(for* ([al '(1 2 4 8 16)] [ts (list (list _int8 _int64) (list _int8 _int8 _int8 _int16) (list _int8 _int16 _int8 _int32 _int8) (list _int32 _int16 _int8 _int64) (list _int8 _double _int8))])
  (define offs (compute-offsets ts al))
  (define a (apply max (map (lambda (t) (min al (ctype-alignof t))) ts)))
  (define end (+ (car (reverse offs)) (ctype-sizeof (car (reverse ts)))))
  (define want (* a (ceiling (/ end a))))
  (define s (make-cstruct-type ts #f al))
  (unless (= want (ctype-sizeof s))
    (printf "align ~a ~a: offsets ~a C size ~a, Racket size ~a~a\n" al (map ctype-sizeof ts) offs want (ctype-sizeof s) (if (< (ctype-sizeof s) end) " TOO SMALL" ""))))
