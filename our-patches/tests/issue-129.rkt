#lang racket/base
;; Issue 129: a few characters could make `read` use up all memory, which ends the process.
;; 100 million elements are 800 MB, so that this can run in an unpatched build.
(require "check.rkt")
(define (rd s) (raised (lambda () (read (open-input-string s)))))
(define (refused? s) (with-handlers ([exn:fail:read? (lambda (x) #t)]) (read (open-input-string s)) #f))
(check "#100000000(1) is a read error" (refused? "#100000000(1)"))
(collect-garbage)
(check "#fl100000000(1.0) is a read error" (refused? "#fl100000000(1.0)"))
(collect-garbage)
(check "#fx100000000(1) is a read error" (refused? "#fx100000000(1)"))
(collect-garbage)
(check "many smaller ones add up" (refused? "(#10000000(1) #10000000(1))"))
(check-equal "short vectors" (rd "(#3(a b) #fl2(1.0) #0())") (list (list (vector 'a 'b 'b) (car (rd "#fl(1.0 1.0)")) (vector))))
(check-equal "a million elements" (vector-length (car (rd "#1000000(0)"))) 1000000)
(check-equal "print-vector-length and back"
             (let ([o (open-output-string)] [v (make-vector 1000 'a)])
               (parameterize ([print-vector-length #t]) (write v o))
               (equal? v (car (rd (get-output-string o))))) #t)
(finish)
