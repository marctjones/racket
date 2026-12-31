#lang racket/base
;; Test for `code-download-disabled` in config.rktd. Every address is a closed port of this machine, so
;; with the switch off an attempt fails as a network error, and with it on it is refused before that.
;; Run by run.sh:  racket no-code-download.rkt on|off
(require net/git-checkout net/url pkg/lib pkg/private/network racket/file racket/string)
(define on? (equal? "on" (vector-ref (current-command-line-arguments) 0)))
(define failures 0)
(define (attempt what thunk)
  (define m (with-handlers ([exn:fail? exn-message]) (thunk) #f))
  (define refused? (and m (string-contains? m "cannot be downloaded")))
  (define ok? (if on? refused? (and m (not refused?))))
  (unless ok? (set! failures (add1 failures)))
  (printf "~a ~a, switch ~a (~a)\n" (if ok? "ok  " "FAIL") what (if on? "on" "off") m))

(define catalogs (list (string->url "http://127.0.0.1:1/catalog/")))
(define (failing . args) (apply error 'pkg args))
(define addon (make-temporary-file "no-download~a" 'directory))
(void (putenv "PLTADDONDIR" (path->string addon)))
(attempt "network fetch"
         (lambda () (call/input-url+200 (string->url "http://127.0.0.1:1/pkgs-all") void #:auto-retry? #f)))
(attempt "git-checkout"
         (lambda () (git-checkout "127.0.0.1" "x/y" #:dest-dir #f #:port 1 #:transport 'git)))
(attempt "catalog"
         (lambda ()
           (parameterize ([current-pkg-catalogs catalogs] [current-pkg-error failing])
             (pkg-catalog-show (list "no-such-package-xyz") #:all? #f))))
(attempt "package install"
         (lambda ()
           (parameterize ([current-pkg-catalogs catalogs] [current-pkg-scope 'user] [current-pkg-error failing])
             (with-pkg-lock
              (pkg-install (list (pkg-desc "no-such-package-xyz" 'name #f #f #f)) #:quiet? #t #:use-cache? #f)))))
(delete-directory/files addon)
(exit (if (zero? failures) 0 1))
