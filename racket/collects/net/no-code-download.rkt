#lang racket/base
;; racket-mobile patch 0003: the iOS build must not fetch code from the network (App Review 2.5.2,
;; license agreement 3.3.1(B)). The installation's etc/config.rktd carries `code-download-disabled`
;; (set by the iOS tree builder, ios-apps/make-tree.rkt); when it is true, every code-download path
;; of the package manager, the git checkout client and the planet resolver raises the exception below
;; before any network access. The switch lives in the installation config (the app bundle, read-only
;; on iOS), not in a parameter or an environment variable, so a program cannot turn it off.
(require racket/private/config)
(provide code-download-disabled?
         check-code-download-allowed!
         code-download-disabled-message)

(define code-download-disabled-message
  "Packages cannot be downloaded on iOS; packages are bundled at build time.")

(define cached 'unknown)
(define (code-download-disabled?)
  (when (eq? cached 'unknown)
    (set! cached
          (with-handlers ([(lambda (e) #t) (lambda (e) #f)])
            (define d (find-main-config))
            (define p (and d (build-path d "config.rktd")))
            (and p (file-exists? p)
                 (let ([t (call-with-input-file* p
                            (lambda (in) (call-with-default-reading-parameterization (lambda () (read in)))))])
                   (and (hash? t) (eq? #t (hash-ref t 'code-download-disabled #f))))))))
  cached)

;; who: symbol naming the refused operation
(define (check-code-download-allowed! who)
  (when (code-download-disabled?)
    (raise (exn:fail (string-append (symbol->string who) ": " code-download-disabled-message)
                     (current-continuation-marks)))))
