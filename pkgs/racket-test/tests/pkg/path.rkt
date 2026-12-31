#lang racket/base
(require pkg/path
         setup/dirs)

(module+ test
  (require rackunit)
  
  (check-equal? (path->pkg (collection-file-path "path.rkt" "tests" "pkg"))
                "racket-test")
  (check-equal? (call-with-values
                    (lambda () (path->pkg+subpath (collection-file-path "path.rkt" "tests" "pkg")))
                  list)
                (list "racket-test" (build-path "tests" "pkg" "path.rkt")))

  ;; We don't know the scope where these tests are installed, but we want to
  ;; at least call the `...+scope` variants:
  (define-values (racket-test-pkg racket-test-subpath scope)
    (path->pkg+subpath+scope (collection-file-path "path.rkt" "tests" "pkg")))

  (check-equal? (call-with-values
                    (lambda () (path->pkg+subpath+scope (collection-file-path "path.rkt" "tests" "pkg")))
                  list)
                (list "racket-test" (build-path "tests" "pkg" "path.rkt") scope))
  (check-equal? (call-with-values
                    (lambda () (path->pkg+subpath+collect (collection-file-path "path.rkt" "tests" "pkg")))
                  list)
                (list "racket-test" (build-path "tests" "pkg" "path.rkt") #f))
  (check-equal? (call-with-values
                    (lambda () (path->pkg+subpath+collect+scope (collection-file-path "path.rkt" "tests" "pkg")))
                  list)
                (list "racket-test" (build-path "tests" "pkg" "path.rkt") #f scope))

  (check-equal? (path->pkg (find-system-path 'temp-dir))
                #f)

  (check-equal? (path->pkg (build-path (find-pkgs-dir) "pkgs.rktd"))
                #f)
  (check-equal? (path->pkg (find-pkgs-dir))
                #f)

  (check-equal? (call-with-values
                    (lambda () (path->pkg+subpath+collect (collection-file-path "info.rkt" "icons")))
                  list)
                (list "icons" (build-path "info.rkt") "icons")))

;; A path within a package source must not lead out of the source
(module+ test
  (require racket/file
           (only-in pkg/private/path lift-directory-content))
  (define dir (make-temporary-file "lift~a" 'directory))
  (define pkg-dir (build-path dir "pkg"))
  (make-directory* (build-path dir "outside"))
  (make-directory* (build-path pkg-dir "sub" "deep"))
  (define kept (list (build-path dir "outside" "file") (build-path pkg-dir "other")))
  (define lifted (build-path pkg-dir "sub" "deep" "main.rkt"))
  (for ([f (in-list (cons lifted kept))]) (call-with-output-file f void))
  (define (check-refused path)
    (check-exn #rx"leads out of the source" (lambda () (lift-directory-content pkg-dir path)))
    (for ([f (in-list kept)]) (check-true (file-exists? f))))
  (check-refused '(".." "outside"))
  (check-refused '("sub" ".." ".." "outside"))
  (check-refused (list (path->string (build-path dir "outside"))))
  (unless (eq? 'windows (system-type))
    (make-file-or-directory-link (build-path dir "outside") (build-path pkg-dir "link"))
    (check-refused '("link")))
  (lift-directory-content pkg-dir '("sub" "deep"))
  (check-equal? (directory-list pkg-dir) (list (string->path "main.rkt")))
  (delete-directory/files dir))
