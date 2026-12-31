#lang racket/base
;; Loading another file in a library's place, for systems where libraries can't stay where a
;; program looks for them (iOS and Android). Off unless the environment variable is set:
;;
;;   PLT_FFI_LIB_REDIRECT="name=path;name=path;folder;..."
;;
;; `name=path` loads `path` for `name`: the name as given to `ffi-lib`, its last part, or that part
;; without the suffix ("libGL"). A `folder` turns on the search for a missing absolute path by its
;; last part, in Racket's library folders and then in the folders listed.
(provide redirect-lib-name
         moved-lib-paths)

(define (entries)
  (define v (getenv "PLT_FFI_LIB_REDIRECT"))
  (if v (regexp-split #rx";" v) '()))

(define (last-part name)
  (define-values (dir last must-be-dir?) (split-path name))
  (if (path? last) (path->string last) name))

;; The path to load for `name`, or `name` itself
(define (redirect-lib-name name suffix-rx)
  (or (for*/or ([e (in-list (entries))]
                [m (in-value (regexp-match #rx"^([^=]+)=(.+)$" e))]
                #:when m)
        (define last (last-part name))
        (and (member (cadr m) (list name last (regexp-replace suffix-rx last "")))
             (caddr m)))
      name))

;; Where to look for the absolute path `name`, which doesn't exist; `names` are its variants with a
;; suffix and version. Empty unless PLT_FFI_LIB_REDIRECT lists a folder.
(define (moved-lib-paths name names get-lib-dirs)
  (define folders
    (for/list ([e (in-list (entries))] #:when (regexp-match? #rx"^[^=]+$" e)) e))
  (if (null? folders)
      '()
      (for*/list ([dir (in-list (append (get-lib-dirs) folders))]
                  [n (in-list (append names (list name)))])
        (build-path dir (last-part n)))))
