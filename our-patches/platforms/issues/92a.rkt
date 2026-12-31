#lang racket/base
(define (mk)
  (make-input-port 'sp
                   (lambda (bstr) (lambda (src line col pos) 'SPECIAL))
                   (lambda (bstr skip evt) (lambda (src line col pos) 'SPECIAL))
                   void))
(read-string 1 (mk))   ; error: non-character in an unsupported context
(peek-string 1 0 (mk)) ; returns #<procedure>
