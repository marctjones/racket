#lang racket/base
;; Every case of ffi-redirect.rkt, for the ffi-lib patch and issue 96. Needs a C compiler.
;;   racket ffi-redirect-cases.rkt
(require racket/file "with-programs.rkt")
(with-scratch
 (lambda (dir)
   (define addon (build-path dir "addon"))
   (define lib-dir (build-path dir "lib"))
   (make-directory lib-dir)
   (define stub (path->string (make-stub-library lib-dir)))
   (define (try mode [redirect #f])
     (define variables (hash "PLTADDONDIR" addon))
     (run-case "ffi-redirect.rkt" (list mode) (if redirect (hash-set variables "PLT_FFI_LIB_REDIRECT" redirect) variables)))
   (try "none")
   (try "dirs" (path->string lib-dir))
   (try "map" (format "libnothere=~a;/nonexistent/Zz.framework/Zz=~a" stub stub))
   (try "existing" (format "libm=~a" stub))
   ;; the same file in one of Racket's library folders: found only when a folder is listed
   (define library-folder (user-library-folder addon))
   (make-directory* library-folder)
   (define-values (_dir name _dir?) (split-path stub))
   (copy-file stub (build-path library-folder name))
   (try "library-folder")
   (try "library-folder-on" (path->string dir))))
(finish)
