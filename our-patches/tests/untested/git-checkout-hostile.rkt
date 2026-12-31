#lang racket/base
;; What a hostile repository or server can do to `git-checkout`
(require net/git-checkout
         net/base64
         racket/file
         racket/string
         "../check.rkt"
         "git-server.rkt")

(define top (make-temporary-file "gch~a" 'directory))
(define srv (build-path top "srv"))
(define victim (build-path top "victim"))
(make-directory* srv)
(make-directory* victim)
(define (path->bytes* p) (path->bytes p))

(define precious (build-path victim "precious.txt"))
(call-with-output-file precious (lambda (o) (write-string "original\n" o)))

(write-tree-repo (build-path srv "link-file")
                 (list (list "120000" #"a" (path->bytes precious))
                       (list "100644" #"a" #"overwritten\n")))
(write-tree-repo (build-path srv "link-dir")
                 (list (list "120000" #"d" (path->bytes victim))
                       (list "40000" #"d" (list (list "100644" #"planted.txt" #"planted\n")))))
(write-tree-repo (build-path srv "dotgit")
                 (list (list "40000" #".git"
                             (list (list "40000" #"hooks"
                                         (list (list "100755" #"post-checkout" #"#!/bin/sh\n")))))))

(define-values (port stop) (start-git-daemon srv))

(define (checkout repo #:strict? [strict? #f])
  (define dest (build-path top (format "out-~a-~a" repo strict?)))
  (with-handlers ([exn:fail? void])
    (void (git-checkout "127.0.0.1" repo #:port port #:dest-dir dest
                  #:strict-links? strict? #:status-printf void)))
  dest)

(unless (eq? 'windows (system-type))
  (checkout "link-file")
  (check-equal "a link then a file of the same name leaves a file outside alone"
               (file->string precious) "original\n")
  (checkout "link-dir")
  (check "a link then a folder of the same name writes nothing outside"
         (not (file-exists? (build-path victim "planted.txt")))))

(for ([strict? '(#f #t)])
  (define dest (checkout "dotgit" #:strict? strict?))
  (check (format "no .git folder from the repository (strict-links? ~a)" strict?)
         (not (file-exists? (build-path dest ".git" "hooks" "post-checkout")))))
(stop)

;; A server that redirects to another one must not get to pass the password on
(define seen '())
(define-values (other-port stop-other)
  (start-http-server srv #:smart? #f
                     #:on-request (lambda (line headers)
                                    (set! seen headers)
                                    #"HTTP/1.0 404 Not Found\r\nContent-Length: 0\r\n\r\n")))
(define-values (first-port stop-first)
  (start-http-server srv #:smart? #f
                     #:on-request (lambda (line headers)
                                    (string->bytes/utf-8
                                     (format "HTTP/1.0 302 Found\r\nLocation: http://localhost:~a/x\r\nContent-Length: 0\r\n\r\n"
                                             other-port)))))
(with-handlers ([exn:fail? void])
  (void (git-checkout "127.0.0.1" "r" #:transport 'http #:port first-port #:dest-dir #f
                #:username "user" #:password "secret" #:status-printf void)))
(check "the redirect was followed" (pair? seen))
(check "the password is not sent to the host redirected to"
       (not (for/or ([h (in-list seen)]) (string-prefix? h "Authorization:"))))
(stop-first)
(stop-other)

(delete-directory/files top)
(finish)
