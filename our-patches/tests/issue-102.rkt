#lang racket/base
;; Issue 102: #:alignment gave structs the wrong size. Compares with a C compiler if there is one.
(require ffi/unsafe racket/system racket/port racket/file racket/list "check.rkt")
(define all (list (cons _int8 "signed char") (cons _int16 "short") (cons _int32 "int")
                  (cons _int64 "long long") (cons _double "double") (cons _float "float")))
(define table ; from the issue: fields, alignment, size in C
  (list (list '(0 0 0 1) 4 6) (list '(0 0 0 1) 8 6) (list '(0 0 0 1) 16 6)
        (list '(0 1 0 2 0) 16 16) (list '(2 1 0 3) 4 16) (list '(0 3) 2 10)))
(define (struct-of l a) (make-cstruct-type (for/list ([i l]) (car (list-ref all i))) #f a))
(for ([row table])
  (check-equal (format "size of fields ~a with alignment ~a" (car row) (cadr row))
               (ctype-sizeof (struct-of (car row) (cadr row))) (caddr row)))

(define cc (and (memq (system-type) '(unix macosx)) (find-executable-path "cc")))
(cond
  [(not cc) (printf "skip the comparison with C: no compiler\n")]
  [else
   (random-seed 102)
   (define dir (make-temporary-file "issue102~a" 'directory))
   (define cases (for/list ([i 300]) (cons (for/list ([_ (add1 (random 6))]) (random 6)) (list-ref '(1 2 4 8 16) (random 5)))))
   (define c-file (build-path dir "t.c"))
   (define so (build-path dir "t.so"))
   (with-output-to-file c-file
     (lambda ()
       (printf "#include <stdio.h>\n#include <stddef.h>\n")
       (for ([c cases] [n (in-naturals)])
         (printf "#pragma pack(push,~a)\ntypedef struct { ~a } T~a;\n#pragma pack(pop)\n" (cdr c)
                 (apply string-append (for/list ([f (car c)] [i (in-naturals)]) (format "~a f~a; " (cdr (list-ref all f)) i))) n)
         ;; the sum of the fields of a struct that is passed by value, and a struct as result
         (printf "double sum~a(T~a s) { return ~a; }\n" n n
                 (apply string-append "0" (for/list ([f (car c)] [i (in-naturals)]) (format "+~a*(double)s.f~a" (add1 i) i))))
         (printf "T~a make~a(void) { T~a s; ~a return s; }\n" n n n
                 (apply string-append (for/list ([f (car c)] [i (in-naturals)]) (format "s.f~a=~a; " i (+ i 7))))))
       (printf "int info(int n, int *out) { switch (n) {\n")
       (for ([c cases] [n (in-naturals)])
         (printf "case ~a: out[0]=sizeof(T~a); out[1]=_Alignof(T~a); break;\n" n n n))
       (printf "} return 0; }\n")))
   (system* cc "-shared" "-fPIC" "-w" "-o" so c-file)
   (define lib (ffi-lib so))
   (define info (get-ffi-obj "info" lib (_fun _int (o : (_list o _int 2)) -> _int -> o)))
   (check-equal "300 random structs: sizes and alignments that differ from C"
                (for/list ([c cases] [n (in-naturals)]
                           #:unless (let ([t (struct-of (car c) (cdr c))])
                                      (equal? (info n) (list (ctype-sizeof t) (ctype-alignof t)))))
                  c)
                '())
   (define (_list-struct* types a) (apply _list-struct #:alignment a types))
   (define (value f i) (if (>= f 4) (exact->inexact i) i))
   (define by-value-wrong
     (for/list ([c cases] [n (in-naturals)]
                #:unless
                (let ([t (_list-struct* (for/list ([i (car c)]) (car (list-ref all i))) (cdr c))])
                  (and (= ((get-ffi-obj (format "sum~a" n) lib (_fun t -> _double))
                           (for/list ([f (car c)] [i (in-naturals)]) (value f (+ i 3))))
                          (for/sum ([f (car c)] [i (in-naturals)]) (* (add1 i) (+ i 3))))
                       (equal? ((get-ffi-obj (format "make~a" n) lib (_fun -> t)))
                               (for/list ([f (car c)] [i (in-naturals)]) (value f (+ i 7)))))))
       c))
   (check-equal "300 random structs: wrong when passed or returned by value" by-value-wrong '())
   (delete-directory/files dir)])
(finish)
