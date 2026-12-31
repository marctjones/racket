#lang racket/base
(eprintf "before\n")
(define r (with-handlers ([exn:fail? exn-message]) (copy-file "/tmp/cf/src" (vector-ref (current-command-line-arguments) 0) #t)))
(eprintf "result ~s\n" r)
(sleep 0.1)
(eprintf "after sleep ~a\n" (file-exists? "/tmp/cf/src"))
