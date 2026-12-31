#lang racket/base
(require file/untar)
(define (go f . strip)
 (printf "~a ~a\n" f strip)
 (with-handlers ([exn:fail? (lambda (e) (printf "  EXN ~a\n" (exn-message e)))])
  (untar f #:strip-count (if (pair? strip) (car strip) 0)
   #:handle-entry (lambda (k p c s a) (printf "  ~s ~s ~s ~s ~s\n" k p s (and (input-port? c) (read-bytes s c)) a) null))))
(go "long-gnu.tar")(go "long-gnu.tar" 1)(go "long-gnu.tar" 2)(go "long-pax.tar")(go "long-pax.tar" 1)(go "long-pax.tar" 2)(go "uid.tar")(go "neg.tar")(go "size256.tar")(go "noend.tar")
